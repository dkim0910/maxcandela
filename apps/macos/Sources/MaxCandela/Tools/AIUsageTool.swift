import AppKit

/// AI Usage (free): what your AI API accounts have spent, or have left, in
/// one menu — OpenAI, the Claude API, Gemini, Ollama, OpenRouter, DeepSeek
/// and Kimi — plus the tokens Claude Code used on this Mac, with any of them
/// pinned next to the status icon.
///
/// Each account is linked by the user: a pasted key (kept in the Keychain,
/// `KeychainStore`) or, for Gemini, a Google sign-in. Requests go straight
/// from this Mac to the provider (AIUsageClient); MaxCandela has no server,
/// so nothing passes through us. Uses the existing network-client
/// entitlement; no new one.
///
/// Only documented usage APIs are used. Subscription plans (ChatGPT Plus,
/// Claude Pro/Max, the Gemini app) publish none, and the menu says so rather
/// than scraping a private endpoint. Claude Code is the one local source:
/// its own logs, in a folder the user picks (security-scoped bookmark under
/// the existing user-selected-files entitlement).
final class AIUsageTool: MenuTool {
    let menuItem = NSMenuItem(title: "AI Usage", action: nil, keyEquivalent: "")
    var onStatusChange: (() -> Void)?
    private(set) var statusText: String?

    private let submenu = NSMenu()
    private let client = AIUsageClient()
    let google = GoogleUsage()

    /// Keys read from the Keychain once, on first use — not on every menu open.
    private var keys: [AIProvider: String] = [:]
    private var lastGood: [AIProvider: AIUsageReport] = [:]
    private var lastError: [AIProvider: AIUsageError] = [:]
    private var updatedAt: [AIProvider: Date] = [:]
    private var inFlight: Set<AIProvider> = []
    private var refreshTimer: Timer?

    private static let linkedKey = "com.maxcandela.aiusage.linked"
    private static let pinnedKey = "com.maxcandela.aiusage.pinned"

    /// Linked providers, in the order they were linked — the menu's order.
    private var linked: [AIProvider] {
        get { (UserDefaults.standard.stringArray(forKey: Self.linkedKey) ?? []).compactMap(AIProvider.init) }
        set { UserDefaults.standard.set(newValue.map(\.rawValue), forKey: Self.linkedKey) }
    }

    private var pinned: [AIProvider] {
        get {
            let stored = Set(UserDefaults.standard.stringArray(forKey: Self.pinnedKey) ?? [])
            return linked.filter { stored.contains($0.rawValue) }
        }
        set { UserDefaults.standard.set(newValue.map(\.rawValue), forKey: Self.pinnedKey) }
    }

    /// The providers offered under "Link an Account": Gemini only when this
    /// build carries a Google OAuth client ID.
    private var linkable: [AIProvider] {
        AIProvider.allCases.filter { $0 != .google || GoogleAuth.isConfigured }
    }

    init() {
        menuItem.submenu = submenu
        menuItem.symbol("gauge.with.needle")
        client.googleFetcher = { [google] now in try await google.fetch(now: now) }
        rebuild()
        restartTimer()
    }

    func menuWillOpen() {
        refresh(force: false)
        rebuild()
    }

    func shutdown() {
        refreshTimer?.invalidate()
    }

    // MARK: Refreshing

    /// How old a figure may get before opening the menu fetches it again.
    /// Local Ollama is a loopback call; the rest are rate-limited web APIs
    /// whose figures move slowly anyway.
    private static func staleAfter(_ provider: AIProvider) -> TimeInterval {
        switch provider {
        case .ollamaLocal: return 20
        case .claudeCode: return 30 // local files, read incrementally
        default: return 5 * 60
        }
    }

    /// How often a pinned figure is re-read without the menu open: "last
    /// hour" from local logs goes stale fast; web figures move slowly and
    /// their APIs are rate-limited.
    private static func pinnedEvery(_ provider: AIProvider) -> TimeInterval {
        provider == .claudeCode ? 60 : 15 * 60
    }

    private func refresh(force: Bool, only: [AIProvider]? = nil) {
        let now = Date()
        for provider in only ?? linked where !inFlight.contains(provider) {
            if !force, let at = updatedAt[provider], now.timeIntervalSince(at) < Self.staleAfter(provider),
               lastError[provider] == nil {
                continue
            }
            let secret: String?
            if provider.takesKey {
                switch storedKey(for: provider) {
                case .found(let stored):
                    secret = stored
                case .locked:
                    lastError[provider] = .keyUnavailable
                    lastGood[provider] = nil
                    continue
                case .missing:
                    lastError[provider] = .keyRejected
                    continue
                }
            } else {
                secret = nil
            }
            inFlight.insert(provider)
            let client = client
            let deliver: (Result<AIUsageReport, AIUsageError>) -> Void = { [weak self] result in
                self?.finish(provider, with: result)
            }
            Task.detached {
                let result = await Self.load { try await client.fetch(provider, key: secret) }
                Self.onMainRunLoop { deliver(result) }
            }
        }
    }

    /// Hands a result to the main thread in a way that runs *while a menu is
    /// open*. An open menu keeps the main run loop in event-tracking mode,
    /// and main-actor / main-queue work waits until the menu closes —
    /// measured: a 20 ms local fetch showed "checking…" for the menu's whole
    /// life. A block in the common modes runs during tracking too.
    private static func onMainRunLoop(_ block: @escaping () -> Void) {
        RunLoop.main.perform(inModes: [.common], block: block)
        CFRunLoopWakeUp(CFRunLoopGetMain())
    }

    /// Runs one fetch and folds any error into the few the menu explains.
    private static func load(_ fetch: () async throws -> AIUsageReport) async -> Result<AIUsageReport, AIUsageError> {
        do {
            return .success(try await fetch())
        } catch let error as AIUsageError {
            return .failure(error)
        } catch {
            return .failure(.unreadable)
        }
    }

    private func finish(_ provider: AIProvider, with result: Result<AIUsageReport, AIUsageError>) {
        inFlight.remove(provider)
        guard linked.contains(provider) else { return } // unlinked meanwhile
        switch result {
        case .success(let report):
            lastGood[provider] = report
            lastError[provider] = nil
            updatedAt[provider] = Date()
        case .failure(let error):
            lastError[provider] = error
            // A rejected key's old figures are no longer the account's;
            // a network hiccup's are, so those stay on screen.
            if error.clearsFigures { lastGood[provider] = nil }
        }
        rebuild()
        updateStatus()
    }

    /// While something is pinned, re-reads it on its own clock
    /// (`pinnedEvery`), so the menu-bar figure stays current without the menu
    /// being opened.
    private func restartTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        guard !pinned.isEmpty else {
            updateStatus()
            return
        }
        let every = pinned.map(Self.pinnedEvery).min() ?? 15 * 60
        let timer = Timer(timeInterval: every, repeats: true) { [weak self] _ in
            self?.refreshPinned()
        }
        timer.tolerance = every / 6
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
        refresh(force: false, only: pinned)
        updateStatus()
    }

    private func refreshPinned() {
        let now = Date()
        let due = pinned.filter { provider in
            guard let at = updatedAt[provider] else { return true }
            return now.timeIntervalSince(at) >= Self.pinnedEvery(provider) - 30
        }
        refresh(force: true, only: due)
    }

    private func updateStatus() {
        let text = AIUsageStatus.text(pinned: pinned, reports: lastGood)
        guard text != statusText else { return }
        statusText = text
        onStatusChange?()
    }

    /// The saved key — from memory after the first read. The Keychain read
    /// never prompts (KeychainStore), so a locked item is just reported.
    private func storedKey(for provider: AIProvider) -> KeychainStore.Lookup {
        if let cached = keys[provider] { return .found(cached) }
        let lookup = KeychainStore.lookup(provider.keychainAccount)
        if case .found(let value) = lookup { keys[provider] = value }
        return lookup
    }

    // MARK: Menu

    private func rebuild() {
        submenu.removeAllItems()
        let current = linked
        if current.isEmpty {
            submenu.addItem(disabled("No accounts linked yet"))
            submenu.addItem(disabled("Link one below to see its spending here"))
        }
        for provider in current {
            let item = NSMenuItem(title: rowTitle(provider), action: nil, keyEquivalent: "")
            item.submenu = detailMenu(provider)
            submenu.addItem(item)
        }

        submenu.addItem(.separator())
        let linkMenu = NSMenu()
        for provider in linkable where !current.contains(provider) {
            let item = NSMenuItem(title: provider.linkTitle, action: #selector(link(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = provider.rawValue
            linkMenu.addItem(item)
        }
        let linkItem = NSMenuItem(title: "Link an Account", action: nil, keyEquivalent: "")
        linkItem.submenu = linkMenu
        linkItem.isHidden = linkMenu.items.isEmpty
        submenu.addItem(linkItem.symbol("link"))

        if !current.isEmpty {
            let refreshItem = NSMenuItem(title: "Refresh Now", action: #selector(refreshNow), keyEquivalent: "")
            refreshItem.target = self
            submenu.addItem(refreshItem.symbol("arrow.clockwise"))

            let pinMenu = NSMenu()
            let pinnedNow = Set(pinned)
            for provider in current {
                let item = NSMenuItem(title: provider.title, action: #selector(togglePin(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = provider.rawValue
                item.state = pinnedNow.contains(provider) ? .on : .off
                pinMenu.addItem(item)
            }
            let pinItem = NSMenuItem(title: "Show in Menu Bar", action: nil, keyEquivalent: "")
            pinItem.submenu = pinMenu
            submenu.addItem(pinItem.symbol("pin"))
        }

        let about = NSMenuItem(title: "About These Figures…", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        submenu.addItem(about.symbol("info.circle"))
    }

    private func rowTitle(_ provider: AIProvider) -> String {
        if let report = lastGood[provider] { return "\(provider.title) — \(report.headline)" }
        if let error = lastError[provider] { return "\(provider.title) — \(error.headline)" }
        return "\(provider.title) — checking…"
    }

    private func detailMenu(_ provider: AIProvider) -> NSMenu {
        let menu = NSMenu()
        if let report = lastGood[provider] {
            for row in report.rows {
                // Real rows, not disabled ones (a disabled row draws grey, as if
                // unavailable) — and each copies its figure, like System.
                let item = NSMenuItem(title: row, action: #selector(copyRow(_:)), keyEquivalent: "")
                item.target = self
                item.toolTip = "Click to copy"
                menu.addItem(item)
            }
            if let note = report.note { menu.addItem(disabled(note)) }
        }
        if let error = lastError[provider] {
            menu.addItem(disabled(error.message(for: provider)))
        }
        if provider == .google, let project = google.projectID {
            menu.addItem(disabled("Project — \(project)"))
            let change = NSMenuItem(title: "Change Project…", action: #selector(changeGoogleProject), keyEquivalent: "")
            change.target = self
            menu.addItem(change)
        }

        menu.addItem(.separator())
        if inFlight.contains(provider) {
            menu.addItem(disabled("Checking…"))
        } else if let at = updatedAt[provider] {
            menu.addItem(disabled("Updated \(AIFormat.ago(at, from: Date()))"))
        }
        if provider.usagePage != nil {
            let open = NSMenuItem(title: "Open Usage Page", action: #selector(openUsagePage(_:)), keyEquivalent: "")
            open.target = self
            open.representedObject = provider.rawValue
            menu.addItem(open.symbol("arrow.up.forward.app"))
        }
        let unlink = NSMenuItem(title: "Unlink \(provider.title)…", action: #selector(unlink(_:)), keyEquivalent: "")
        unlink.target = self
        unlink.representedObject = provider.rawValue
        menu.addItem(unlink.symbol("xmark.circle"))
        return menu
    }

    private func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private func provider(of sender: NSMenuItem) -> AIProvider? {
        (sender.representedObject as? String).flatMap(AIProvider.init)
    }

    // MARK: Actions

    @objc private func refreshNow() { refresh(force: true) }

    @objc private func togglePin(_ sender: NSMenuItem) {
        guard let provider = provider(of: sender) else { return }
        var current = pinned
        if let index = current.firstIndex(of: provider) { current.remove(at: index) } else { current.append(provider) }
        pinned = current
        restartTimer()
    }

    @objc private func copyRow(_ sender: NSMenuItem) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(SystemTool.value(ofRow: sender.title), forType: .string)
    }

    @objc private func openUsagePage(_ sender: NSMenuItem) {
        guard let url = provider(of: sender)?.usagePage else { return }
        NSWorkspace.shared.open(url)
    }

    /// Asks first, says what goes and what can't (a key keeps working at its
    /// provider until deleted there), then removes everything stored here.
    @objc private func unlink(_ sender: NSMenuItem) {
        guard let provider = provider(of: sender) else { return }
        let alert = NSAlert()
        alert.messageText = "Unlink \(provider.title)?"
        alert.informativeText = provider.unlinkExplanation
        alert.addButton(withTitle: "Unlink")
        alert.addButton(withTitle: "Cancel")
        if provider.revokePage != nil { alert.addButton(withTitle: "Unlink and Open Key Page") }
        NSApp.activate(ignoringOtherApps: true)
        let answer = alert.runModal()
        guard answer == .alertFirstButtonReturn || answer == .alertThirdButtonReturn else { return }

        let keyRemoved = forget(provider)
        if answer == .alertThirdButtonReturn, let page = provider.revokePage { NSWorkspace.shared.open(page) }
        guard !keyRemoved else { return }
        let account = provider == .google ? GoogleUsage.keychainAccount : provider.keychainAccount
        let leftover = NSAlert()
        leftover.messageText = "The old key is still in your Keychain"
        leftover.informativeText = "\(provider.title) is unlinked and MaxCandela no longer uses it, but macOS didn't let this copy of the app delete the saved item (another copy of MaxCandela saved it). To remove it, open Keychain Access, search for “MaxCandela” and delete “\(KeychainStore.label(account))”."
        leftover.addButton(withTitle: "Open Keychain Access")
        leftover.addButton(withTitle: "OK")
        if leftover.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Library/CoreServices/Applications/Keychain Access.app"),
                                               configuration: NSWorkspace.OpenConfiguration())
        }
    }

    /// Removes everything stored for `provider`. False when its Keychain item
    /// couldn't be deleted (KeychainStore); the link is gone either way.
    @discardableResult
    private func forget(_ provider: AIProvider) -> Bool {
        var keyRemoved = true
        if provider.takesKey { keyRemoved = KeychainStore.delete(provider.keychainAccount) }
        if provider == .google { keyRemoved = google.signOut() }
        if provider == .claudeCode { client.claudeCode.forget() }
        keys[provider] = nil
        lastGood[provider] = nil
        lastError[provider] = nil
        updatedAt[provider] = nil
        linked.removeAll { $0 == provider }
        pinned = pinned.filter { $0 != provider }
        rebuild()
        restartTimer()
        return keyRemoved
    }

    @objc private func link(_ sender: NSMenuItem) {
        guard let provider = provider(of: sender) else { return }
        switch provider {
        case .ollamaLocal:
            // Nothing to paste: Ollama's local API needs no key. Linked even if
            // it isn't running yet — the row then says so.
            completeLink(provider)
        case .google:
            linkGoogle()
        case .claudeCode:
            linkClaudeCode()
        default:
            askForKey(provider)
        }
    }

    private func askForKey(_ provider: AIProvider, prefill: String = "") {
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        field.placeholderString = provider.keyPlaceholder
        field.stringValue = prefill

        let privacy = NSTextField(wrappingLabelWithString:
            "Kept in your Mac's Keychain and sent only to \(provider.apiHost). MaxCandela never sees it.")
        privacy.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        privacy.textColor = .secondaryLabelColor
        privacy.preferredMaxLayoutWidth = 320

        var views: [NSView] = [field, privacy]
        if provider.keyPage != nil {
            let getKey = NSButton(title: provider.keyPageTitle, target: self,
                                  action: #selector(openKeyPage(_:)))
            getKey.bezelStyle = .inline
            getKey.identifier = NSUserInterfaceItemIdentifier(provider.rawValue)
            views.insert(getKey, at: 1)
        }
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.frame = NSRect(x: 0, y: 0, width: 320, height: stack.fittingSize.height)

        let alert = NSAlert()
        alert.messageText = "Link \(provider.title)"
        alert.informativeText = provider.linkGuide
        alert.accessoryView = stack
        alert.addButton(withTitle: "Link")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let key = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        verify(provider, key: key)
    }

    @objc private func openKeyPage(_ sender: NSButton) {
        guard let raw = sender.identifier?.rawValue, let url = AIProvider(rawValue: raw)?.keyPage else { return }
        NSWorkspace.shared.open(url)
    }

    /// Saves nothing until the key has worked once: a wrong key is explained
    /// and offered back for editing, never stored.
    private func verify(_ provider: AIProvider, key: String) {
        inFlight.insert(provider)
        let client = client
        Task { @MainActor [weak self] in
            let result = await Self.load { try await client.fetch(provider, key: key) }
            guard let self else { return }
            self.inFlight.remove(provider)
            switch result {
            case .success(let report):
                guard KeychainStore.write(key, for: provider.keychainAccount) else {
                    self.explain("Couldn't save the key", "The Keychain refused to store it, so nothing was linked.")
                    return
                }
                self.keys[provider] = key
                self.completeLink(provider, report: report)
            case .failure(let error):
                let alert = NSAlert()
                alert.messageText = "\(provider.title) wasn't linked"
                alert.informativeText = error.message(for: provider) + ". Nothing was saved."
                alert.addButton(withTitle: "Try Again")
                alert.addButton(withTitle: "Cancel")
                NSApp.activate(ignoringOtherApps: true)
                if alert.runModal() == .alertFirstButtonReturn { self.askForKey(provider, prefill: key) }
            }
        }
    }

    private func completeLink(_ provider: AIProvider, report: AIUsageReport? = nil) {
        if !linked.contains(provider) { linked = linked + [provider] }
        if let report {
            lastGood[provider] = report
            lastError[provider] = nil
            updatedAt[provider] = Date()
        } else {
            refresh(force: true, only: [provider])
        }
        rebuild()
        updateStatus()
    }

    private func explain(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func showAbout() {
        explain("About These Figures", """
        AI Usage reads your own accounts through each provider's documented usage API, with a key you paste or, for Gemini, a Google sign-in. Keys are kept in your Mac's Keychain and sent only to that provider. MaxCandela has no server and never sees them.

        OpenAI, OpenRouter, DeepSeek, Kimi and Ollama report as their APIs do. Claude API cost covers finished UTC days; its tokens arrive within about 30 minutes. Gemini figures come from Google Cloud Monitoring and count requests and tokens, not money.

        Claude Code is counted from its own logs in the .claude folder on this Mac, which MaxCandela only reads: tokens, not money, and not claude.ai chats or other Macs.

        Not available: ChatGPT Plus or Pro, Claude Pro or Max and Gemini app limits — none of them has a public API. Groq and Perplexity publish no usage API either.
        """)
    }

    // MARK: Claude Code

    /// Explains, then asks for the folder in an open panel — the sandbox's way
    /// of letting the user hand over one folder, read-only. Saves nothing until
    /// a read of it has worked.
    private func linkClaudeCode() {
        let intro = NSAlert()
        intro.messageText = "Link Claude Code on This Mac"
        intro.informativeText = AIProvider.claudeCode.linkGuide
        intro.addButton(withTitle: "Choose Folder…")
        intro.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard intro.runModal() == .alertFirstButtonReturn else { return }

        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        panel.directoryURL = ClaudeCodeLogReader.defaultFolder
        panel.prompt = "Choose"
        panel.message = "Choose the .claude folder in your home folder. MaxCandela only reads it."
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        guard let bookmark = ShelfBookmark.make(for: folder) else {
            explain("Claude Code wasn't linked", "macOS didn't let MaxCandela keep access to that folder. Nothing was saved.")
            return
        }

        let reader = client.claudeCode
        reader.bookmark = bookmark
        inFlight.insert(.claudeCode)
        rebuild()
        Task { @MainActor [weak self] in
            let result = await Self.load { try await reader.read(now: Date()) }
            guard let self else { return }
            self.inFlight.remove(.claudeCode)
            switch result {
            case .success(let report):
                self.completeLink(.claudeCode, report: report)
            case .failure(let error):
                reader.forget()
                self.rebuild()
                self.explain("Claude Code wasn't linked", error.message(for: .claudeCode) + ". Nothing was saved.")
            }
        }
    }

    // MARK: Google

    private func linkGoogle() {
        // Say what the browser is about to ask before it opens: the sign-in,
        // Google's notice while it reviews the app, the one permission, and
        // the project ID that follows.
        let intro = NSAlert()
        intro.messageText = "Link the Gemini API"
        intro.informativeText = AIProvider.google.linkGuide
        intro.addButton(withTitle: "Continue")
        intro.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard intro.runModal() == .alertFirstButtonReturn else { return }
        google.signIn { [weak self] outcome in
            guard let self else { return }
            switch outcome {
            case .success:
                self.askForGoogleProject(linking: true)
            case .failure(let message):
                self.explain("Gemini API wasn't linked", message)
            case .cancelled:
                break
            }
        }
    }

    @objc private func changeGoogleProject() { askForGoogleProject(linking: false) }

    private func askForGoogleProject(linking: Bool) {
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        field.placeholderString = "my-project-123"
        field.stringValue = google.projectID ?? ""
        let alert = NSAlert()
        alert.messageText = "Which Google Cloud project?"
        alert.informativeText = "Type the ID of the project your Gemini API key belongs to. Google AI Studio shows it under API Keys, next to each key."
        alert.accessoryView = field
        alert.addButton(withTitle: linking ? "Link" : "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        while alert.runModal() == .alertFirstButtonReturn {
            guard let project = GoogleUsage.validProjectID(field.stringValue) else {
                NSSound.beep()
                alert.informativeText = "That isn't a project ID. An ID has 6 to 30 lowercase letters, digits and hyphens, like my-project-123. Google AI Studio shows it under API Keys, below each key's project name."
                continue
            }
            let previous = google.projectID
            google.projectID = project
            verifyGoogle(linking: linking, previous: previous)
            return
        }
        if linking { google.signOut() }
    }

    /// `previous`: the project to go back to when a change doesn't work.
    private func verifyGoogle(linking: Bool, previous: String?) {
        inFlight.insert(.google)
        let google = google
        Task { @MainActor [weak self] in
            let result = await Self.load { try await google.fetch(now: Date()) }
            guard let self else { return }
            self.inFlight.remove(.google)
            switch result {
            case .success(let report):
                self.completeLink(.google, report: report)
            case .failure(let error):
                if linking { self.google.signOut() } else { self.google.projectID = previous }
                self.rebuild()
                self.explain(linking ? "Gemini API wasn't linked" : "The project wasn't changed",
                             error.message(for: .google) + ". Check that the signed-in account can view that project's monitoring.")
            }
        }
    }
}
