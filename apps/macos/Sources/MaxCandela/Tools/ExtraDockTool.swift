import AppKit
import Carbon.HIToolbox
import UniformTypeIdentifiers

/// Extra Dock (Pro): a second Dock the user drags anywhere — onto another
/// display, beside a window, against a screen edge. It holds pinned apps,
/// folders, files and websites, then (after a divider, like the Dock) the
/// apps that are running. Clicking an icon opens it, or switches to an app
/// that is already open. Daniel's request, 2026-12-14: an extra dock, on
/// this screen or a second one, with bookmarks you click.
///
/// Options: Show Open Apps, Hide at the Screen Edge (the dock snaps to the
/// nearest free edge and slides away until the pointer touches that edge),
/// Vertical, Icon Size, and an opt-in ⌃⌥⌘D that shows or hides it.
///
/// How it stays inside the sandbox, with no new entitlement and no
/// permission prompt:
///  - apps open through Launch Services (`NSWorkspace.openApplication`),
///    which also brings an open app forward — the same request the Dock
///    makes, so an app with no windows opens one;
///  - pinned files and folders are kept with read-only security-scoped
///    bookmarks (`ShelfBookmark`, under the existing user-selected-files
///    entitlement), made from what the user picked in an open panel or
///    dropped on the dock;
///  - auto-hide follows the pointer by reading `NSEvent.mouseLocation` ten
///    times a second while it is on — no event tap, no Accessibility.
///
/// Nothing system-wide changes: quitting removes the dock.
final class ExtraDockTool: NSObject, MenuTool, ExtraDockPanelDelegate {
    let menuItem = NSMenuItem(title: "Extra Dock", action: nil, keyEquivalent: "")
    var onStatusChange: (() -> Void)?
    var isPro: Bool { true }

    enum IconSize: String, CaseIterable {
        case small, medium, large

        var points: CGFloat {
            switch self {
            case .small: return 32
            case .medium: return 44
            case .large: return 56
            }
        }

        var title: String { rawValue.capitalized }
    }

    static let shortcut = Shortcut(keyCode: UInt32(kVK_ANSI_D),
                                   carbonModifiers: Shortcut.standard.carbonModifiers,
                                   display: "⌃⌥⌘D")

    private let hotKey = GlobalHotKey()
    private var panelIfBuilt: ExtraDockPanel?
    private var pins: [DockPin] = []
    /// Where each pinned file, folder or bookmarked app was found this run.
    private var resolved: [UUID: URL] = [:]
    /// The subset we hold security-scoped access to; released on unload.
    private var accessing: [UUID: URL] = [:]
    private var loaded = false

    /// The dock's frame when shown. While auto-hidden the window is off
    /// screen, so this — not the window — says where the dock lives.
    private var dockFrame: CGRect?
    /// The frame the user last gave the dock, saved. Only the user moves it;
    /// every layout starts from it (`DockGeometry.placed`).
    private var home: CGRect?
    private var revealed = false
    private var pointerLeftAt: Date?
    /// After the shortcut or a setting change calls the dock out, it stays
    /// until this time even if the pointer never comes near.
    private var holdUntil = Date.distantPast
    private var autoHideTimer: Timer?
    private var reloadPending = false

    private let showItem = NSMenuItem(title: "Show Extra Dock", action: nil, keyEquivalent: "")
    private let addOpenItem = NSMenuItem(title: "Add Open App", action: nil, keyEquivalent: "")
    private let removeItem = NSMenuItem(title: "Remove", action: nil, keyEquivalent: "")
    private let openAppsItem = NSMenuItem(title: "Show Open Apps", action: nil, keyEquivalent: "")
    private let autoHideItem = NSMenuItem(title: "Hide at the Screen Edge", action: nil, keyEquivalent: "")
    private let verticalItem = NSMenuItem(title: "Vertical", action: nil, keyEquivalent: "")
    private let sizeItem = NSMenuItem(title: "Icon Size", action: nil, keyEquivalent: "")
    private let shortcutItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    // MARK: - Settings

    private static let shownKey = "com.maxcandela.dock.shown"
    private static let pinsKey = "com.maxcandela.dock.pins"
    private static let openAppsKey = "com.maxcandela.dock.openApps"
    private static let autoHideKey = "com.maxcandela.dock.autoHide"
    private static let verticalKey = "com.maxcandela.dock.vertical"
    private static let sizeKey = "com.maxcandela.dock.iconSize"
    private static let shortcutKey = "com.maxcandela.dock.shortcut"
    private static let originKey = "com.maxcandela.dock.origin"
    private static let edgeKey = "com.maxcandela.dock.edge"
    private static let helpSeenKey = "com.maxcandela.dock.helpSeen"

    private let defaults = UserDefaults.standard

    private var shown: Bool {
        get { defaults.bool(forKey: Self.shownKey) }
        set {
            defaults.set(newValue, forKey: Self.shownKey)
            // Every way the dock goes up or down ends here: the menu, its
            // own right-click menu, the shortcut, a first pin, the widget.
            WidgetSwitchBoard.shared.noteChange()
        }
    }

    private var showOpenApps: Bool {
        get { defaults.object(forKey: Self.openAppsKey) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Self.openAppsKey) }
    }

    private var autoHide: Bool {
        get { defaults.bool(forKey: Self.autoHideKey) }
        set { defaults.set(newValue, forKey: Self.autoHideKey) }
    }

    private var verticalPreference: Bool {
        get { defaults.bool(forKey: Self.verticalKey) }
        set { defaults.set(newValue, forKey: Self.verticalKey) }
    }

    private var iconSize: IconSize {
        get { defaults.string(forKey: Self.sizeKey).flatMap(IconSize.init) ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: Self.sizeKey) }
    }

    private var shortcutEnabled: Bool {
        get { defaults.bool(forKey: Self.shortcutKey) }
        set { defaults.set(newValue, forKey: Self.shortcutKey) }
    }

    private var savedEdge: DockEdge? {
        get { defaults.string(forKey: Self.edgeKey).flatMap(DockEdge.init) }
        set { defaults.set(newValue?.rawValue, forKey: Self.edgeKey) }
    }

    /// x, y, width, height. Build 29 saved only x and y: those come back with
    /// no size, and `settleHome` gives them one.
    private var savedHome: CGRect? {
        get {
            guard let saved = defaults.array(forKey: Self.originKey) as? [Double], saved.count >= 2 else { return nil }
            return CGRect(x: saved[0], y: saved[1], width: saved.count == 4 ? saved[2] : 0,
                          height: saved.count == 4 ? saved[3] : 0)
        }
        set {
            defaults.set(newValue.map { [$0.minX, $0.minY, $0.width, $0.height].map(Double.init) }, forKey: Self.originKey)
        }
    }

    // MARK: - Life cycle

    override init() {
        super.init()
        let submenu = NSMenu()
        // Or AppKit re-enables Vertical while the dock hides at an edge.
        submenu.autoenablesItems = false
        showItem.target = self
        showItem.action = #selector(toggleShown)
        showItem.toolTip = "A second Dock you can drag anywhere, onto another display too. Click an icon to open it, or to switch to an app that's already open."
        submenu.addItem(showItem.symbol("dock.rectangle").stayingOpen())
        submenu.addItem(.separator())
        submenu.addItem(action("Add App…", #selector(addApps), symbol: "plus.app"))
        addOpenItem.submenu = NSMenu()
        submenu.addItem(addOpenItem.symbol("app.badge.checkmark"))
        submenu.addItem(action("Add Folder or File…", #selector(addFiles), symbol: "folder.badge.plus"))
        submenu.addItem(action("Add Website…", #selector(addWebsite), symbol: "globe"))
        removeItem.submenu = NSMenu()
        submenu.addItem(removeItem.symbol("minus.circle"))
        submenu.addItem(.separator())
        for (item, selector, symbol) in [(openAppsItem, #selector(toggleOpenApps), "square.grid.2x2"),
                                         (autoHideItem, #selector(toggleAutoHide), "arrow.down.to.line"),
                                         (verticalItem, #selector(toggleVertical), "rectangle.portrait")] {
            item.target = self
            item.action = selector
            submenu.addItem(item.symbol(symbol).stayingOpen())
        }
        openAppsItem.toolTip = "After a divider, the apps that are open and not pinned, like the Dock."
        autoHideItem.toolTip = "The dock moves to the nearest screen edge and slides away. Push the pointer against that edge to bring it back."
        let sizes = NSMenu()
        for size in IconSize.allCases {
            let item = NSMenuItem(title: size.title, action: #selector(chooseSize(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = size.rawValue
            sizes.addItem(item.stayingOpen())
        }
        sizeItem.submenu = sizes
        submenu.addItem(sizeItem.symbol("plus.magnifyingglass"))
        submenu.addItem(.separator())
        shortcutItem.title = "Shortcut \(Self.shortcut.display) Shows or Hides the Dock"
        shortcutItem.target = self
        shortcutItem.action = #selector(toggleShortcut)
        submenu.addItem(shortcutItem.symbol("keyboard").stayingOpen())
        submenu.addItem(action("How to Use the Extra Dock…", #selector(showHelp), symbol: "questionmark.circle"))
        menuItem.submenu = submenu
        _ = menuItem.symbol("dock.rectangle")

        hotKey.onPress = { [weak self] in self?.shortcutPressed() }
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            workspace.addObserver(self, selector: #selector(appsChanged), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(appsChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        ProGate.shared.observe { [weak self] allowed in self?.proChanged(allowed) }
        if ProGate.shared.isAllowed { proChanged(true) }
        updateMenu()
    }

    func menuWillOpen() { updateMenu() }

    func shutdown() {
        hotKey.unregister()
        dismiss()
        unload()
    }

    private func action(_ title: String, _ selector: Selector, symbol: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        item.target = self
        return item.symbol(symbol)
    }

    // MARK: - Pro

    /// Pro arriving loads the pins and brings the dock back if it was on.
    /// Pro lapsing takes the dock down, lets the shortcut go and releases
    /// every file the dock had access to; the pins stay saved.
    private func proChanged(_ allowed: Bool) {
        if allowed {
            load()
            if shortcutEnabled { hotKey.register(Self.shortcut) }
            if shown { present(reveal: false) }
        } else {
            hotKey.unregister()
            dismiss()
            unload()
        }
        updateMenu()
    }

    private func load() {
        guard !loaded else { return }
        if let data = defaults.data(forKey: Self.pinsKey),
           let saved = try? JSONDecoder().decode([DockPin].self, from: data) {
            pins = saved
        }
        home = savedHome
        var refreshed = false
        for pin in pins where pin.bookmark != nil {
            refreshed = resolve(pin.id) || refreshed
        }
        loaded = true
        if refreshed { savePins() }
    }

    /// Finds a bookmarked pin and starts access to it. True when its
    /// bookmark was stale and has been renewed.
    @discardableResult
    private func resolve(_ id: UUID) -> Bool {
        guard let index = pins.firstIndex(where: { $0.id == id }), let data = pins[index].bookmark,
              let found = ShelfBookmark.resolve(data) else { return false }
        if accessing[id] == nil, found.url.startAccessingSecurityScopedResource() { accessing[id] = found.url }
        resolved[id] = found.url
        guard found.isStale, let fresh = ShelfBookmark.make(for: found.url) else { return false }
        pins[index].bookmark = fresh
        return true
    }

    private func release(_ id: UUID) {
        accessing.removeValue(forKey: id)?.stopAccessingSecurityScopedResource()
        resolved[id] = nil
    }

    /// Where a bookmarked pin is now, or nil when it can't be found or sits
    /// in the Trash. Looked up again whenever nothing is at the known path:
    /// the bookmark follows an item renamed or moved in Finder, and one on a
    /// drive that has been plugged in since.
    private func location(of id: UUID) -> URL? {
        func present() -> URL? {
            resolved[id].flatMap { FileManager.default.fileExists(atPath: $0.path) && !DockModel.isInTrash($0) ? $0 : nil }
        }
        if let url = present() { return url }
        guard loaded else { return nil }
        release(id)
        if resolve(id) { savePins() }
        return present()
    }

    private func unload() {
        accessing.values.forEach { $0.stopAccessingSecurityScopedResource() }
        accessing = [:]
        resolved = [:]
        loaded = false
        // Stops the pointer check, which only runs while loaded: left on
        // after Pro lapsed, it kept bringing the dock back from its edge.
        updateAutoHideTimer()
    }

    private func savePins() {
        if let data = try? JSONEncoder().encode(pins) { defaults.set(data, forKey: Self.pinsKey) }
    }

    // MARK: - Menu

    private func updateMenu() {
        // Named for what a click does — a tick on "Show Extra Dock" didn't
        // read as the way to close it (Daniel, 2026-12-14: "how to close dock?").
        showItem.title = shown ? "Hide Extra Dock" : "Show Extra Dock"
        openAppsItem.state = showOpenApps ? .on : .off
        autoHideItem.state = autoHide ? .on : .off
        verticalItem.state = currentVertical ? .on : .off
        verticalItem.isEnabled = !autoHide
        verticalItem.toolTip = autoHide
            ? "While the dock hides at a screen edge, the edge decides: upright at the sides, across at the bottom."
            : "Stand the dock upright instead of across."
        shortcutItem.state = hotKey.isRegistered ? .on : .off
        sizeItem.submenu?.items.forEach { $0.state = ($0.representedObject as? String) == iconSize.rawValue ? .on : .off }
        rebuildAddOpen()
        rebuildRemove()
    }

    private func rebuildAddOpen() {
        let menu = addOpenItem.submenu ?? NSMenu()
        menu.removeAllItems()
        let pinnedIDs = Set(pins.compactMap(\.bundleID))
        let apps = runningApps().filter { !pinnedIDs.contains($0.bundleIdentifier ?? "") }
            .sorted { ($0.localizedName ?? "").localizedStandardCompare($1.localizedName ?? "") == .orderedAscending }
        for app in apps {
            let item = NSMenuItem(title: app.localizedName ?? app.bundleIdentifier ?? "App",
                                  action: #selector(pinOpenApp(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = app.bundleIdentifier
            item.image = Self.menuIcon(app.icon)
            item.showingImage()
            menu.addItem(item.stayingOpen())
        }
        if apps.isEmpty {
            let none = NSMenuItem(title: "Every open app is already pinned", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
    }

    private func rebuildRemove() {
        let menu = removeItem.submenu ?? NSMenu()
        menu.removeAllItems()
        for pin in pins {
            let item = NSMenuItem(title: pin.title, action: #selector(removeFromMenu(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = pin.id.uuidString
            item.image = Self.menuIcon(image(for: pin).image)
            item.showingImage()
            menu.addItem(item.stayingOpen())
        }
        removeItem.isEnabled = !pins.isEmpty
    }

    private static func menuIcon(_ image: NSImage?) -> NSImage? {
        guard let copy = image?.copy() as? NSImage else { return nil }
        copy.size = NSSize(width: 16, height: 16)
        return copy
    }

    // MARK: - Menu actions

    @objc private func toggleShown() {
        ProGate.shared.run {
            if shown {
                hideDock()
            } else {
                setShown(true)
                showHelpIfFirstUse()
            }
        }
    }

    /// Never gated: closing the dock must always work.
    private func hideDock() {
        shown = false
        dismiss()
        updateMenu()
    }

    /// Up (on the screen or waiting at its edge), as the menu row says it.
    var isShown: Bool { shown && ProGate.shared.isAllowed }

    /// The menu row's two halves, also for the Switches widget, without the
    /// first-use help (`showHelpIfFirstUse`). Putting it up without Pro does
    /// nothing: the caller shows the offer.
    func setShown(_ on: Bool) {
        guard on else { return hideDock() }
        guard ProGate.shared.isAllowed, !shown else { return }
        shown = true
        present(reveal: true)
        updateMenu()
    }

    func showHelpIfFirstUse() {
        if shown { showHelpOnce() }
    }

    // MARK: - How to use it

    /// What can go on the dock, how to add, remove and hide — shown once,
    /// the first time the user puts the dock up, and from the menus after.
    @objc private func showHelp() {
        let alert = NSAlert()
        alert.messageText = "Using the Extra Dock"
        alert.informativeText = Self.helpText(shortcut: shortcutEnabled)
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    private func showHelpOnce() {
        guard !defaults.bool(forKey: Self.helpSeenKey) else { return }
        defaults.set(true, forKey: Self.helpSeenKey)
        // After the dock is on screen, so the text has something to point at.
        // A timer, not DispatchQueue.main: a dialog opened from a block on
        // that queue holds up everything else on it, presses on a widget
        // included, until it is closed (seen 2026-12-23). A default-mode one,
        // so it waits for an open menu to be closed.
        Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in self?.showHelp() }
    }

    static func helpText(shortcut: Bool) -> String {
        let bringBack = shortcut
            ? "Bring it back with \(Self.shortcut.display), or from the MaxCandela menu: Extra Dock ▸ Show Extra Dock."
            : "Bring it back from the MaxCandela menu: Extra Dock ▸ Show Extra Dock."
        return """
        Keep apps, folders, files and websites on it. Click an icon to open it, or to switch to an app that is already open.

        Add: drag an app, folder or file from Finder onto the dock, or a link from your browser. Or right-click the dock and choose Add App…, Add Folder or File… or Add Website…. To keep an open app, right-click it and choose Keep in Dock.

        Remove: right-click an icon and choose Remove from Dock.

        Rearrange: drag icons along the dock. To move the dock, point at it and drag the handle that appears at its end.

        Hide the dock: right-click it and choose Hide Extra Dock. \(bringBack)
        """
    }

    /// Off → on, showing it. On but tucked away at an edge → out for a few
    /// seconds. On and visible → off.
    private func shortcutPressed() {
        ProGate.shared.run {
            if !shown {
                shown = true
                present(reveal: true)
                showHelpOnce()
            } else if autoHide, !revealed {
                reveal(holdFor: 3)
            } else {
                shown = false
                dismiss()
            }
            updateMenu()
        }
    }

    @objc private func toggleShortcut() {
        ProGate.shared.run {
            shortcutEnabled.toggle()
            if shortcutEnabled { hotKey.register(Self.shortcut) } else { hotKey.unregister() }
            updateMenu()
        }
    }

    @objc private func toggleOpenApps() {
        ProGate.shared.run {
            showOpenApps.toggle()
            reloadPanel()
            updateMenu()
        }
    }

    @objc private func toggleAutoHide() {
        ProGate.shared.run {
            autoHide.toggle()
            if autoHide { savedEdge = nearestFreeEdge(for: dockFrame ?? home) }
            pointerLeftAt = nil
            if shown {
                reloadPanel()
                keepPlace()
                // Let the user see where it went before it slides away.
                reveal(holdFor: 1.5)
            }
            updateAutoHideTimer()
            updateMenu()
        }
    }

    @objc private func toggleVertical() {
        ProGate.shared.run {
            verticalPreference.toggle()
            reloadPanel()
            updateMenu()
        }
    }

    @objc private func chooseSize(_ sender: NSMenuItem) {
        ProGate.shared.run {
            guard let raw = sender.representedObject as? String, let size = IconSize(rawValue: raw) else { return }
            iconSize = size
            reloadPanel()
            updateMenu()
        }
    }

    @objc private func addApps() {
        ProGate.shared.run {
            let panel = NSOpenPanel()
            panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
            panel.allowedContentTypes = [.application]
            panel.allowsMultipleSelection = true
            panel.canChooseDirectories = false
            panel.prompt = "Add"
            panel.message = "Choose apps to keep on the Extra Dock."
            NSApp.activate(ignoringOtherApps: true)
            guard panel.runModal() == .OK else { return }
            add(panel.urls.compactMap(makePin), at: pins.count)
        }
    }

    @objc private func addFiles() {
        ProGate.shared.run {
            let panel = NSOpenPanel()
            panel.canChooseFiles = true
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = true
            panel.prompt = "Add"
            panel.message = "Choose folders or files to keep on the Extra Dock. MaxCandela only opens them when you click."
            NSApp.activate(ignoringOtherApps: true)
            guard panel.runModal() == .OK else { return }
            add(panel.urls.compactMap(makePin), at: pins.count)
        }
    }

    @objc private func addWebsite() {
        ProGate.shared.run {
            let address = NSTextField(frame: NSRect(x: 0, y: 32, width: 300, height: 24))
            address.placeholderString = "example.com"
            let name = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
            name.placeholderString = "Name (optional)"
            let fields = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 56))
            fields.addSubview(address)
            fields.addSubview(name)

            let alert = NSAlert()
            alert.messageText = "Add a Website to the Extra Dock"
            alert.informativeText = "Clicking it opens the page in your default browser. You can also drag a link from the browser onto the dock."
            alert.accessoryView = fields
            alert.addButton(withTitle: "Add")
            alert.addButton(withTitle: "Cancel")
            alert.window.initialFirstResponder = address
            NSApp.activate(ignoringOtherApps: true)
            while alert.runModal() == .alertFirstButtonReturn {
                guard let url = DockModel.websiteURL(from: address.stringValue) else {
                    NSSound.beep()
                    alert.informativeText = "That isn't a web address. Type one like example.com or https://example.com/page."
                    continue
                }
                let typed = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
                add([DockPin(kind: .website, title: typed.isEmpty ? DockModel.websiteTitle(for: url) : typed,
                             address: url.absoluteString)], at: pins.count)
                return
            }
        }
    }

    @objc private func pinOpenApp(_ sender: NSMenuItem) {
        ProGate.shared.run {
            guard let bundleID = sender.representedObject as? String else { return }
            pinRunningApp(bundleID, at: pins.count)
        }
    }

    @objc private func removeFromMenu(_ sender: NSMenuItem) {
        ProGate.shared.run {
            guard let raw = sender.representedObject as? String, let id = UUID(uuidString: raw) else { return }
            remove(id)
        }
    }

    // MARK: - Changing the pins

    private func makePin(from url: URL) -> DockPin? {
        guard url.isFileURL else {
            guard let site = DockModel.websiteURL(from: url.absoluteString) else { return nil }
            return DockPin(kind: .website, title: DockModel.websiteTitle(for: site), address: site.absoluteString)
        }
        let title = FileManager.default.displayName(atPath: url.path)
        if (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType)?.conforms(to: .application) == true
            || url.pathExtension == "app" {
            let bundleID = Bundle(url: url)?.bundleIdentifier
            let name = title.hasSuffix(".app") ? String(title.dropLast(4)) : title
            return DockPin(kind: .app, title: name, bundleID: bundleID, bookmark: ShelfBookmark.make(for: url))
        }
        guard let bookmark = ShelfBookmark.make(for: url) else { return nil }
        return DockPin(kind: .file, title: title, bookmark: bookmark)
    }

    private func pinRunningApp(_ bundleID: String, at index: Int) {
        guard let app = runningApps().first(where: { $0.bundleIdentifier == bundleID }) else { return }
        add([DockPin(kind: .app, title: app.localizedName ?? bundleID, bundleID: bundleID)], at: index)
    }

    /// Adds what isn't on the dock already, in order, at `index`.
    private func add(_ new: [DockPin], at index: Int) {
        var insert = max(0, min(index, pins.count))
        var added = 0
        for pin in new {
            guard pins.count < DockModel.capacity else {
                NSSound.beep()
                break
            }
            if isAlreadyPinned(pin) { continue }
            pins.insert(pin, at: insert)
            insert += 1
            added += 1
            if pin.bookmark != nil { resolve(pin.id) }
        }
        guard added > 0 else { return }
        savePins()
        if !shown {
            shown = true
            present(reveal: true)
            showHelpOnce()
        } else {
            reloadPanel()
            if autoHide { reveal(holdFor: 1.5) }
        }
        updateMenu()
    }

    private func isAlreadyPinned(_ pin: DockPin) -> Bool {
        pins.contains { existing in
            switch pin.kind {
            case .app:
                if let id = pin.bundleID { return existing.bundleID == id }
                return false
            case .website:
                return existing.kind == .website && existing.address == pin.address
            case .file:
                guard existing.kind == .file, let data = pin.bookmark,
                      let new = ShelfBookmark.resolve(data)?.url else { return false }
                return resolved[existing.id]?.standardizedFileURL == new.standardizedFileURL
            }
        }
    }

    private func remove(_ id: UUID) {
        pins.removeAll { $0.id == id }
        release(id)
        savePins()
        reloadPanel()
        updateMenu()
    }

    // MARK: - What the dock shows

    private func runningApps() -> [NSRunningApplication] {
        let own = ProcessInfo.processInfo.processIdentifier
        return NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && !$0.isTerminated && $0.bundleIdentifier != nil
                && $0.processIdentifier != own
        }
    }

    private func appURL(for pin: DockPin) -> URL? {
        if let id = pin.bundleID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { return url }
        return location(of: pin.id)
    }

    private func image(for pin: DockPin) -> (image: NSImage, missing: Bool) {
        switch pin.kind {
        case .app:
            if let url = appURL(for: pin) { return (NSWorkspace.shared.icon(forFile: url.path), false) }
            return (NSWorkspace.shared.icon(for: .application), true)
        case .file:
            if let url = location(of: pin.id) { return (NSWorkspace.shared.icon(forFile: url.path), false) }
            return (NSWorkspace.shared.icon(for: .data), true)
        case .website:
            return (Self.websiteIcon(title: pin.title), false)
        }
    }

    /// A coloured tile with the site's first letter — no favicon fetch, so
    /// MaxCandela never contacts a site the user hasn't clicked.
    static func websiteIcon(title: String) -> NSImage {
        let letter = title.first.map { String($0).uppercased() } ?? "?"
        let colours: [NSColor] = [.systemBlue, .systemTeal, .systemIndigo, .systemGreen,
                                  .systemOrange, .systemPink, .systemPurple]
        let colour = colours[DockModel.colourIndex(for: title, count: colours.count)]
        return NSImage(size: NSSize(width: 64, height: 64), flipped: false) { rect in
            colour.setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: 5, dy: 5), xRadius: 13, yRadius: 13).fill()
            let text = NSAttributedString(string: letter, attributes: [
                .font: NSFont.systemFont(ofSize: 30, weight: .semibold),
                .foregroundColor: NSColor.white,
            ])
            let size = text.size()
            text.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))
            return true
        }
    }

    private var currentVertical: Bool {
        if autoHide, let edge = activeEdge { return edge.isVertical }
        return verticalPreference
    }

    // MARK: - The window

    private func makePanel() -> ExtraDockPanel {
        if let panelIfBuilt { return panelIfBuilt }
        let built = ExtraDockPanel()
        built.delegate = self
        panelIfBuilt = built
        return built
    }

    /// Puts the dock up. `reveal`: when it hides at an edge, bring it out
    /// for a moment so the user sees where it is.
    private func present(reveal shouldReveal: Bool) {
        guard loaded else { return }
        _ = makePanel()
        reloadPanel()
        if autoHide, activeEdge != nil {
            if shouldReveal { reveal(holdFor: 2) } else { conceal(animated: false) }
        } else {
            revealed = true
            panelIfBuilt?.show()
        }
        updateAutoHideTimer()
    }

    private func dismiss() {
        panelIfBuilt?.hide()
        revealed = false
        updateAutoHideTimer()
    }

    @objc private func appsChanged() {
        guard loaded, shown, !reloadPending else { return }
        reloadPending = true
        // Screen changes arrive in bursts, and a launch is often followed
        // by its own activation; one reload covers them.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self else { return }
            self.reloadPending = false
            // Not under a held icon or a dragged bar: it would jump back to
            // where the drag began.
            if self.panelIfBuilt?.isBusy == true { return self.appsChanged() }
            self.reloadPanel()
        }
    }

    /// Rebuilds the icons and puts the dock where it belongs at its new size.
    private func reloadPanel() {
        guard loaded, let panel = panelIfBuilt else { return }
        let apps = runningApps()
        let running = apps.compactMap { app in
            app.bundleIdentifier.map { DockRunningApp(bundleID: $0, name: app.localizedName ?? $0) }
        }
        let slots = DockModel.slots(pins: pins, running: running, showOpenApps: showOpenApps)
        let pinned: [DockIcon] = zip(pins, slots.pinned).map { pin, slot in
            let art = image(for: pin)
            return DockIcon(source: slot.source, title: slot.title, image: art.image,
                            isRunning: slot.isRunning, isPinned: true, isMissing: art.missing)
        }
        let open: [DockIcon] = slots.open.compactMap { slot in
            guard case .running(let id) = slot.source,
                  let app = apps.first(where: { $0.bundleIdentifier == id }) else { return nil }
            return DockIcon(source: slot.source, title: slot.title,
                            image: app.icon ?? NSWorkspace.shared.icon(for: .application),
                            isRunning: true, isPinned: false, isMissing: false)
        }
        settleHome(pinned: pinned.count, open: open.count)
        let vertical = currentVertical
        let size = DockGeometry.size(pinned: pinned.count, open: open.count, icon: iconSize.points, vertical: vertical)
        let frame = placement(for: size, vertical: vertical && !(pinned.isEmpty && open.isEmpty))
        panel.load(pinned: pinned, open: open, iconSize: iconSize.points, vertical: vertical,
                   dotEdge: autoHide ? activeEdge : nil)
        dockFrame = frame
        if !autoHide || revealed {
            panel.setFrame(frame, animated: panel.isVisible)
        }
    }

    /// A home before the first layout: where the dock goes the first time it
    /// is shown, or the size an older version didn't save.
    private func settleHome(pinned: Int, open: Int) {
        guard home?.isEmpty ?? true, let main = NSScreen.main ?? NSScreen.screens.first else { return }
        let upright = autoHide ? savedEdge?.isVertical == true : verticalPreference
        let size = DockGeometry.size(pinned: pinned, open: open, icon: iconSize.points, vertical: upright)
        home = home.map { CGRect(origin: $0.origin, size: size) }
            ?? DockGeometry.placed(size: size, vertical: upright, home: nil, screen: DockScreen(main))
        savedHome = home
    }

    /// The user put the dock where it is now: that is its home.
    private func keepPlace() {
        home = dockFrame
        savedHome = home
    }

    private static var screens: [DockScreen] { NSScreen.screens.map(DockScreen.init) }

    private var homeScreen: DockScreen? { DockGeometry.screen(for: home, screens: Self.screens) }

    /// Where a dock of `size` goes: around its home, and against its edge
    /// when it hides there.
    private func placement(for size: CGSize, vertical: Bool) -> CGRect {
        guard let screen = homeScreen else { return CGRect(origin: .zero, size: size) }
        let base = DockGeometry.placed(size: size, vertical: vertical, home: home, screen: screen)
        guard let edge = activeEdge else { return base }
        return DockGeometry.snapped(size: size, near: base, to: edge, screen: screen.frame, visible: screen.visible)
    }

    // MARK: - Hiding at the edge

    /// The edge the dock hides at, if it can hide on its screen at all.
    private var activeEdge: DockEdge? {
        guard autoHide, let screen = homeScreen else { return nil }
        return DockGeometry.hidingEdge(saved: savedEdge, home: home, screen: screen, screens: Self.screens)
    }

    private func nearestFreeEdge(for frame: CGRect?) -> DockEdge? {
        guard let screen = DockGeometry.screen(for: frame, screens: Self.screens) else { return .bottom }
        return DockGeometry.hidingEdge(saved: nil, home: frame, screen: screen, screens: Self.screens)
    }

    private func reveal(holdFor seconds: TimeInterval) {
        guard let panel = panelIfBuilt, let shownFrame = dockFrame else { return }
        holdUntil = Date().addingTimeInterval(seconds)
        pointerLeftAt = nil
        guard !revealed || !panel.isVisible else { return }
        revealed = true
        if let edge = activeEdge {
            panel.setFrame(DockGeometry.hidden(shownFrame, edge: edge), animated: false)
        }
        panel.show()
        panel.setFrame(shownFrame, animated: true)
    }

    private func conceal(animated: Bool) {
        guard let panel = panelIfBuilt else { return }
        revealed = false
        pointerLeftAt = nil
        guard animated, panel.isVisible, let shownFrame = dockFrame, let edge = activeEdge else {
            panel.hide()
            return
        }
        panel.setFrame(DockGeometry.hidden(shownFrame, edge: edge), animated: true) { [weak self] in
            // The pointer may have come back during the slide.
            guard let self, !self.revealed else { return }
            panel.hide()
        }
    }

    private func updateAutoHideTimer() {
        let wanted = loaded && shown && autoHide
        if wanted, autoHideTimer == nil {
            let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.followPointer() }
            // .common: an open menu runs the run loop in event-tracking mode.
            RunLoop.main.add(timer, forMode: .common)
            autoHideTimer = timer
        } else if !wanted {
            autoHideTimer?.invalidate()
            autoHideTimer = nil
        }
    }

    private func followPointer() {
        guard let panel = panelIfBuilt, let shownFrame = dockFrame, let edge = activeEdge,
              let screen = homeScreen else { return }
        let pointer = NSEvent.mouseLocation
        let zone = DockGeometry.revealZone(for: shownFrame, edge: edge, screen: screen.frame)
        guard revealed else {
            if zone.contains(pointer) { reveal(holdFor: 0) }
            return
        }
        // The outer frame includes the grab handle, which sticks out past shownFrame.
        let dock = shownFrame.union(panel.outerFrame)
        if panel.isBusy || dock.insetBy(dx: -12, dy: -12).contains(pointer) || zone.contains(pointer) {
            pointerLeftAt = nil
            holdUntil = .distantPast
            return
        }
        guard Date() >= holdUntil else { return }
        guard let left = pointerLeftAt else {
            pointerLeftAt = Date()
            return
        }
        if Date().timeIntervalSince(left) > 0.5 { conceal(animated: true) }
    }

    // MARK: - Panel delegate

    func dockOpen(_ source: DockSlot.Source) {
        ProGate.shared.run {
            switch source {
            case .running(let bundleID):
                guard let app = runningApps().first(where: { $0.bundleIdentifier == bundleID }) else { return }
                if let url = app.bundleURL { openApp(at: url) } else { app.activate() }
            case .pin(let id):
                guard let pin = pins.first(where: { $0.id == id }) else { return }
                switch pin.kind {
                case .app:
                    guard let url = appURL(for: pin) else { return NSSound.beep() }
                    openApp(at: url)
                case .file:
                    guard let url = location(of: id), NSWorkspace.shared.open(url) else { return NSSound.beep() }
                case .website:
                    guard let address = pin.address, let url = DockModel.websiteURL(from: address),
                          NSWorkspace.shared.open(url) else { return NSSound.beep() }
                }
            }
        }
    }

    /// Launch Services opens the app, or brings it forward if it is running
    /// — and asks it to open a window if it has none, as the Dock does.
    private func openApp(at url: URL) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
            guard let error else { return }
            DispatchQueue.main.async {
                NSLog("MaxCandela: Extra Dock could not open %@: %@", url.lastPathComponent, error.localizedDescription)
                NSSound.beep()
            }
        }
    }

    func dockMenu(for source: DockSlot.Source) -> NSMenu? {
        let menu = NSMenu()
        menu.autoenablesItems = false
        func item(_ title: String, _ run: @escaping () -> Void) {
            menu.addItem(ClosureMenuItem(title: title, run: run))
        }
        switch source {
        case .running(let bundleID):
            item("Keep in Dock") { [weak self] in self?.pinRunningApp(bundleID, at: self?.pins.count ?? 0) }
            if let url = runningApps().first(where: { $0.bundleIdentifier == bundleID })?.bundleURL {
                item("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
        case .pin(let id):
            guard let pin = pins.first(where: { $0.id == id }) else { return nil }
            item("Open") { [weak self] in self?.dockOpen(source) }
            switch pin.kind {
            case .app:
                if let url = appURL(for: pin) {
                    item("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }
            case .file:
                if let url = location(of: id) {
                    item("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }
            case .website:
                if let address = pin.address {
                    item("Copy Address") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(address, forType: .string)
                    }
                }
            }
            menu.addItem(.separator())
            item("Remove from Dock") { [weak self] in self?.remove(id) }
        }
        menu.addItem(.separator())
        item("Hide Extra Dock") { [weak self] in self?.hideDock() }
        return menu
    }

    /// Right-click on the bar itself or its handle.
    func dockBackgroundMenu() -> NSMenu? {
        let menu = NSMenu()
        menu.autoenablesItems = false
        func item(_ title: String, on: Bool? = nil, _ run: @escaping () -> Void) {
            let row = ClosureMenuItem(title: title, run: run)
            if let on { row.state = on ? .on : .off }
            menu.addItem(row)
        }
        item("Add App…") { [weak self] in self?.addApps() }
        item("Add Folder or File…") { [weak self] in self?.addFiles() }
        item("Add Website…") { [weak self] in self?.addWebsite() }
        menu.addItem(.separator())
        item("Show Open Apps", on: showOpenApps) { [weak self] in self?.toggleOpenApps() }
        item("Hide at the Screen Edge", on: autoHide) { [weak self] in self?.toggleAutoHide() }
        menu.addItem(.separator())
        item("How to Use the Extra Dock…") { [weak self] in self?.showHelp() }
        item("Hide Extra Dock") { [weak self] in self?.hideDock() }
        return menu
    }

    func dockMovePin(_ id: UUID, toBoundary boundary: Int) {
        guard let from = pins.firstIndex(where: { $0.id == id }) else { return }
        let to = DockModel.destination(forBoundary: boundary, from: from)
        guard to != from else { return }
        pins = DockModel.move(pins, id: id, to: to)
        savePins()
        reloadPanel()
        updateMenu()
    }

    func dockKeepApp(_ bundleID: String, atBoundary boundary: Int) {
        ProGate.shared.run { pinRunningApp(bundleID, at: boundary) }
    }

    func dockDrop(urls: [URL], atBoundary boundary: Int) -> Bool {
        guard ProGate.shared.isAllowed else {
            ProGate.shared.requestUpgrade()
            return false
        }
        let before = pins.count
        add(urls.compactMap(makePin), at: boundary)
        return pins.count > before
    }

    func dockWasMoved() {
        guard let panel = panelIfBuilt, panel.isVisible else { return }
        home = panel.frame
        if autoHide {
            savedEdge = nearestFreeEdge(for: home)
            holdUntil = Date().addingTimeInterval(1)
        }
        reloadPanel()
        keepPlace()
        updateMenu()
    }
}

private extension DockScreen {
    init(_ screen: NSScreen) { self.init(frame: screen.frame, visible: screen.visibleFrame) }
}

/// A menu row that runs a closure — for the dock's right-click menu, whose
/// rows are built per click.
private final class ClosureMenuItem: NSMenuItem {
    private let run: () -> Void

    init(title: String, run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func fire() { run() }
}

#if DEBUG
// MARK: - Screenshot mode (scripts/make-app-screenshots.sh)

extension ExtraDockTool {
    /// For the App Store screenshot (`MAXCANDELA_SHOT=ExtraDockTool`): the
    /// dock with Apple's own apps, two folders and the MaxCandela site,
    /// centred on `centre` and raised to `level` so it shows above the
    /// backdrop. Never the user's pins or open apps, and nothing is saved —
    /// the pins live in memory for this run only.
    func presentForScreenshot(centredOn centre: CGPoint, level: NSWindow.Level) {
        let apps = ["com.apple.finder", "com.apple.Safari", "com.apple.mail", "com.apple.iCal",
                    "com.apple.Notes", "com.apple.Music", "com.apple.Photos"]
        let running: Set<String> = ["com.apple.finder", "com.apple.Safari", "com.apple.mail", "com.apple.Notes"]
        let others = ["com.apple.TextEdit", "com.apple.Preview", "com.apple.systempreferences"]
        let folders = [URL(fileURLWithPath: "/Applications", isDirectory: true),
                       FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads", isDirectory: true)]

        var demo: [DockPin] = apps.compactMap { id in
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return nil }
            return DockPin(kind: .app, title: FileManager.default.displayName(atPath: url.path), bundleID: id)
        }
        for folder in folders {
            let pin = DockPin(kind: .file, title: FileManager.default.displayName(atPath: folder.path))
            resolved[pin.id] = folder
            demo.append(pin)
        }
        demo.append(DockPin(kind: .website, title: "MaxCandela", address: "https://maxcandela.com/"))
        pins = demo

        let pinned = pins.map { pin in
            DockIcon(source: .pin(pin.id), title: pin.title, image: image(for: pin).image,
                     isRunning: pin.bundleID.map(running.contains) ?? false, isPinned: true, isMissing: false)
        }
        let open: [DockIcon] = others.compactMap { id in
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return nil }
            return DockIcon(source: .running(id), title: FileManager.default.displayName(atPath: url.path),
                            image: NSWorkspace.shared.icon(forFile: url.path),
                            isRunning: true, isPinned: false, isMissing: false)
        }
        let icon = IconSize.medium.points
        let size = DockGeometry.size(pinned: pinned.count, open: open.count, icon: icon, vertical: false)
        let panel = makePanel()
        panel.load(pinned: pinned, open: open, iconSize: icon, vertical: false, dotEdge: nil)
        panel.setFrame(CGRect(x: centre.x - size.width / 2, y: centre.y - size.height / 2,
                              width: size.width, height: size.height), animated: false)
        panel.setLevelForScreenshot(level)
        panel.show()

        updateMenu()
        showItem.title = "Hide Extra Dock"
        openAppsItem.state = .on
    }
}
#endif
