import AppKit

/// Currency: what an amount is worth in the currencies you choose, at the
/// European Central Bank's daily rates. Clicking a row copies its figure; the
/// first one can sit in the menu bar.
///
/// The app asks the ECB for its rates only when this submenu is opened, a rate
/// is in the menu bar or a Currency widget is placed, so whoever never uses the
/// tool never contacts it.
/// It is one plain download, the same for everybody: what is converted stays
/// on the Mac. The last rates are kept, for a Mac that is offline.
///
/// Free, not Pro: the ECB asks anyone who sells its figures to tell buyers
/// they are free on its website.
final class CurrencyTool: NSObject, MenuTool, NSMenuDelegate {
    let menuItem = NSMenuItem(title: "Currency", action: nil, keyEquivalent: "")
    var onStatusChange: (() -> Void)?
    private(set) var statusText: String?

    // MARK: Choices

    private enum Key {
        static let from = "com.maxcandela.currency.from"
        static let to = "com.maxcandela.currency.to"
        static let amount = "com.maxcandela.currency.amount"
        static let pinned = "com.maxcandela.currency.pinned"
        static let rates = "com.maxcandela.currency.rates"
        static let checkedAt = "com.maxcandela.currency.checkedAt"
    }

    static let amounts: [Double] = [1, 10, 100, 1_000, 10_000, 100_000, 1_000_000]

    private let defaults: UserDefaults
    private var from: String {
        get { defaults.string(forKey: Key.from) ?? "USD" }
        set { defaults.set(newValue, forKey: Key.from) }
    }
    /// In the order they were ticked; the first is the one in the menu bar.
    private var to: [String] {
        get { defaults.stringArray(forKey: Key.to) ?? Self.defaultTargets(local: Locale.current.currency?.identifier) }
        set { defaults.set(newValue, forKey: Key.to) }
    }
    private var amount: Double {
        get { defaults.object(forKey: Key.amount) as? Double ?? 1 }
        set { defaults.set(newValue, forKey: Key.amount) }
    }
    private var isPinned: Bool {
        get { defaults.bool(forKey: Key.pinned) }
        set { defaults.set(newValue, forKey: Key.pinned) }
    }

    /// From the dollar to the Mac's own currency, and two of the others.
    /// Pure, unit-tested.
    static func defaultTargets(local: String?) -> [String] {
        let others = ["EUR", "JPY", "GBP"]
        guard let local, local != "USD", ExchangeRates.codes.contains(local) else { return others }
        return [local] + others.filter { $0 != local }.prefix(2)
    }

    /// Choosing a currency to convert from that was one to convert to turns
    /// the two round, so the pair stays on screen. Pure, unit-tested.
    static func targets(_ targets: [String], from old: String, changedTo new: String) -> [String] {
        guard old != new, let index = targets.firstIndex(of: new) else { return targets }
        var turned = targets
        if targets.contains(old) { turned.remove(at: index) } else { turned[index] = old }
        return turned
    }

    // MARK: Menu

    private let submenu = NSMenu()
    /// Above the divider: a row per currency, or one line of explanation.
    private var rows: [NSMenuItem] = []
    private let amountItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let fromItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let toItem = NSMenuItem(title: "To", action: nil, keyEquivalent: "")
    private let pinItem = NSMenuItem(title: "Show in Menu Bar", action: nil, keyEquivalent: "")
    private let sourceItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    private var rates: ExchangeRates?
    private var isLoading = false
    private var hasFailed = false
    private var refreshTimer: Timer?
    /// Fetches the ECB's file; tests put their own here.
    private let load: (@escaping (Data?) -> Void) -> Void

    init(defaults: UserDefaults = .standard, load: @escaping (@escaping (Data?) -> Void) -> Void = CurrencyTool.download) {
        self.defaults = defaults
        self.load = load
        rates = defaults.data(forKey: Key.rates).flatMap { try? JSONDecoder().decode(ExchangeRates.self, from: $0) }
        super.init()

        let amountMenu = NSMenu()
        for value in Self.amounts {
            let item = row(ExchangeRates.amountText(value), #selector(chooseAmount(_:)), value)
            amountMenu.addItem(item)
        }
        amountMenu.addItem(.separator())
        let clipboard = row("Use the Amount on the Clipboard", #selector(useClipboard), nil)
        clipboard.toolTip = "Copy a price first, like 49.99 or $1,299.00"
        amountMenu.addItem(clipboard)
        amountItem.submenu = amountMenu

        let fromMenu = NSMenu(), toMenu = NSMenu()
        for code in ExchangeRates.codes {
            let title = Locale.current.localizedString(forCurrencyCode: code).map { "\(code) — \($0)" } ?? code
            fromMenu.addItem(row(title, #selector(chooseFrom(_:)), code))
            toMenu.addItem(row(title, #selector(toggleTo(_:)), code))
        }
        fromItem.submenu = fromMenu
        toItem.submenu = toMenu
        toItem.toolTip = "Tick as many as you like"

        pinItem.target = self
        pinItem.action = #selector(togglePin)
        pinItem.toolTip = "The first currency of the list, next to the menu bar icon"
        sourceItem.target = self
        sourceItem.action = #selector(openSource) // a website, so this row closes the menu
        sourceItem.toolTip = "The European Central Bank sets these once every working day and publishes them free on its website. "
            + "For information, not for transactions: a bank or a card charges its own rate. "
            + "Rates between two currencies other than the euro are worked out from their euro rates."

        submenu.addItem(.separator())
        submenu.addItem(amountItem.symbol("number"))
        submenu.addItem(fromItem.symbol("arrow.up.right"))
        submenu.addItem(toItem.symbol("arrow.down.left"))
        submenu.addItem(pinItem.symbol("pin").stayingOpen())
        submenu.addItem(.separator())
        submenu.addItem(sourceItem.symbol("building.columns"))
        submenu.delegate = self
        menuItem.submenu = submenu
        menuItem.symbol("dollarsign.arrow.circlepath")
        update()
        followUse()
        WidgetFeed.shared.observePlacement { [weak self] in self?.followUse() }
    }

    private func row(_ title: String, _ action: Selector, _ value: Any?) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = value
        return item.stayingOpen()
    }

    func menuWillOpen() { update() }

    /// This submenu, not the whole menu: only now are the rates wanted.
    func menuWillOpen(_ menu: NSMenu) { refresh() }

    func shutdown() { refreshTimer?.invalidate() }

    /// Everything that is on show, in place: any of these menus may be open.
    private func update() {
        let from = from, to = to, amount = amount
        amountItem.title = "Amount — \(ExchangeRates.amountText(amount))"
        amountItem.submenu?.items.forEach { $0.state = $0.representedObject as? Double == amount ? .on : .off }
        fromItem.title = "From — \(from)"
        fromItem.submenu?.items.forEach { $0.state = $0.representedObject as? String == from ? .on : .off }
        toItem.submenu?.items.forEach { item in
            item.state = (item.representedObject as? String).map(to.contains) == true ? .on : .off
        }
        pinItem.state = isPinned ? .on : .off
        sourceItem.isHidden = rates == nil
        if let rates { sourceItem.title = "Based on ECB Rates of \(rates.dayText())" }
        updateRows(from: from, to: to.filter { $0 != from }, amount: amount)

        WidgetFeed.shared.setCurrency(Self.widgetData(rates: rates, from: from, to: to, amount: amount))

        var pinned: String?
        if isPinned, let first = to.first(where: { $0 != from }), let rate = rates?.convert(1, from: from, to: first) {
            pinned = "\(from)/\(first) \(ExchangeRates.figure(rate))"
        }
        if pinned != statusText {
            statusText = pinned
            onStatusChange?()
        }
    }

    /// What the Currency widget shows: the menu's rows. Pure, unit-tested.
    static func widgetData(rates: ExchangeRates?, from: String, to: [String], amount: Double,
                           locale: Locale = .current) -> CurrencyWidgetData {
        CurrencyWidgetData(
            amount: ExchangeRates.amountText(amount, locale: locale), from: from,
            rows: to.filter { $0 != from }.compactMap { code in
                guard let value = rates?.convert(amount, from: from, to: code) else { return nil }
                return .init(code: code, name: locale.localizedString(forCurrencyCode: code) ?? code,
                             figure: ExchangeRates.figure(value, locale: locale))
            },
            day: rates?.dayText(locale: locale))
    }

    private func updateRows(from: String, to: [String], amount: Double) {
        var lines: [(title: String, copy: String?)] = []
        if let rates {
            lines = to.map { code in
                guard let value = rates.convert(amount, from: from, to: code) else { return ("\(code) — no rate", nil) }
                let figure = "\(ExchangeRates.figure(value)) \(code)"
                return ("\(ExchangeRates.amountText(amount)) \(from) = \(figure)", figure)
            }
            if lines.isEmpty { lines = [("No currencies chosen", nil)] }
        } else {
            lines = [(hasFailed && !isLoading ? "Couldn’t reach the European Central Bank" : "Getting the rates…", nil)]
        }
        while rows.count > lines.count { submenu.removeItem(rows.removeLast()) }
        while rows.count < lines.count {
            let item = row("", #selector(copyRow(_:)), nil).symbol("banknote")
            submenu.insertItem(item, at: rows.count)
            rows.append(item)
        }
        for (item, line) in zip(rows, lines) {
            if item.title != line.title { item.title = line.title }
            item.representedObject = line.copy
            // A row with nothing to copy is a note, and grey. AppKit works that
            // out from the action only when a menu opens; the rates arrive in
            // an open one, and the first row stayed grey. So say it as well.
            item.action = line.copy == nil ? nil : #selector(copyRow(_:))
            item.isEnabled = line.copy != nil
            item.toolTip = line.copy == nil ? nil : "Click to copy"
        }
    }

    // MARK: Actions

    @objc private func copyRow(_ sender: NSMenuItem) {
        guard let figure = sender.representedObject as? String else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(figure, forType: .string)
    }

    @objc private func chooseAmount(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? Double else { return }
        amount = value
        update()
    }

    /// Read only on this click, like every clipboard tool.
    @objc private func useClipboard() {
        guard let text = NSPasteboard.general.string(forType: .string),
              let money = MoneyText.parse(text, current: from) else {
            NSSound.beep()
            return
        }
        amount = money.amount
        if let currency = money.currency { change(from: currency) }
        update()
    }

    @objc private func chooseFrom(_ sender: NSMenuItem) {
        guard let code = sender.representedObject as? String else { return }
        change(from: code)
        update()
    }

    private func change(from new: String) {
        to = Self.targets(to, from: from, changedTo: new)
        from = new
    }

    @objc private func toggleTo(_ sender: NSMenuItem) {
        guard let code = sender.representedObject as? String else { return }
        to = to.contains(code) ? to.filter { $0 != code } : to + [code]
        update()
    }

    @objc private func togglePin() {
        isPinned.toggle()
        update()
        followUse()
    }

    @objc private func openSource() { NSWorkspace.shared.open(ExchangeRates.page) }

    // MARK: Rates

    /// With a rate in the menu bar or on the desktop, looks once an hour
    /// whether new ones are due.
    private func followUse() {
        let isShown = isPinned || WidgetFeed.shared.placed.contains(.currency)
        guard isShown != (refreshTimer != nil) else { return }
        refreshTimer?.invalidate()
        refreshTimer = nil
        guard isShown else { return }
        let timer = Timer(timeInterval: 3600, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = 300
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
        refresh()
    }

    private func refresh() {
        let checkedAt = defaults.object(forKey: Key.checkedAt) as? Date
        guard !isLoading, ExchangeRates.isDue(day: rates?.day, checkedAt: checkedAt, now: Date()) else { return }
        isLoading = true
        update()
        load { [weak self] data in
            guard let self else { return }
            self.isLoading = false
            if let new = data.flatMap(ExchangeRates.init(xml:)) {
                self.rates = new
                self.hasFailed = false
                self.defaults.set(try? JSONEncoder().encode(new), forKey: Key.rates)
                self.defaults.set(Date(), forKey: Key.checkedAt)
            } else {
                self.hasFailed = true // the old rates stay, with their date
            }
            self.update()
        }
    }

    /// No cookies, no cache, and no other host than the ECB's.
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        return URLSession(configuration: configuration, delegate: SameHostRedirects(), delegateQueue: nil)
    }()

    static func download(_ done: @escaping (Data?) -> Void) {
        session.dataTask(with: ExchangeRates.url) { data, response, _ in
            let isGood = (response as? HTTPURLResponse)?.statusCode == 200
            // Common modes: the menu is open, and must not have to close first.
            RunLoop.main.perform(inModes: [.common]) { done(isGood ? data : nil) }
            CFRunLoopWakeUp(CFRunLoopGetMain())
        }.resume()
    }
}
