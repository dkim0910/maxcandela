import AppKit

/// World Clock: the time in a few cities, live while the menu is open.
/// Clicking a row copies it; the Cities submenu chooses which are shown.
final class WorldClockTool: MenuTool {
    let menuItem = NSMenuItem(title: "World Clock", action: nil, keyEquivalent: "")
    var onStatusChange: (() -> Void)?

    /// City name → IANA time-zone identifier. A fixed list rather than a
    /// search field: a menu can't host a good one, and these cover the zones
    /// people actually schedule across.
    static let cities: [(name: String, zone: String)] = [
        ("Honolulu", "Pacific/Honolulu"), ("Los Angeles", "America/Los_Angeles"),
        ("Denver", "America/Denver"), ("Chicago", "America/Chicago"),
        ("New York", "America/New_York"), ("São Paulo", "America/Sao_Paulo"),
        ("UTC", "UTC"), ("London", "Europe/London"), ("Paris", "Europe/Paris"),
        ("Berlin", "Europe/Berlin"), ("Cairo", "Africa/Cairo"), ("Dubai", "Asia/Dubai"),
        ("Mumbai", "Asia/Kolkata"), ("Bangkok", "Asia/Bangkok"),
        ("Singapore", "Asia/Singapore"), ("Hong Kong", "Asia/Hong_Kong"),
        ("Seoul", "Asia/Seoul"), ("Tokyo", "Asia/Tokyo"),
        ("Sydney", "Australia/Sydney"), ("Auckland", "Pacific/Auckland"),
    ]

    private static let chosenKey = "com.maxcandela.worldclock.cities"
    private static let defaultCities = ["New York", "London", "Tokyo"]

    private let submenu = NSMenu()
    /// The rows above the divider: the clocks, or "No cities chosen".
    private var topItems: [NSMenuItem] = []
    private var clockItems: [(item: NSMenuItem, name: String, zone: TimeZone)] = []

    private var chosen: [String] {
        get { UserDefaults.standard.stringArray(forKey: Self.chosenKey) ?? Self.defaultCities }
        set { UserDefaults.standard.set(newValue, forKey: Self.chosenKey) }
    }

    init() {
        menuItem.submenu = submenu
        menuItem.symbol("globe")
        submenu.addItem(.separator())
        let citiesItem = NSMenuItem(title: "Cities", action: nil, keyEquivalent: "")
        let citiesMenu = NSMenu()
        let names = chosen
        for city in Self.cities {
            let item = NSMenuItem(title: city.name, action: #selector(toggleCity(_:)), keyEquivalent: "")
            item.target = self
            item.state = names.contains(city.name) ? .on : .off
            citiesMenu.addItem(item.stayingOpen())
        }
        citiesItem.submenu = citiesMenu
        submenu.addItem(citiesItem.symbol("list.bullet"))
        rebuildClocks()
        publishToWidget()
    }

    /// The World Clock widget shows the same cities, in the menu's order.
    private func publishToWidget() {
        let names = chosen
        WidgetFeed.shared.setCities(Self.cities.filter { names.contains($0.name) }
            .map { WorldClockWidgetData.City(name: $0.name, zone: $0.zone) })
    }

    func menuWillOpen() { rebuildClocks() }
    func tick() { updateTimes() }

    /// Pure, unit-tested. "Tokyo — 9:41 PM", with "tomorrow"/"yesterday" when
    /// the city is on a different calendar day from `local` — the detail
    /// that actually causes missed meetings.
    static func row(city: String, zone: TimeZone, now: Date,
                    local: TimeZone = .current, locale: Locale = .current) -> String {
        // The arithmetic is WorldClockMath's, which the widget shares.
        var text = "\(city) — \(WorldClockMath.time(in: zone, at: now, locale: locale))"
        let days = WorldClockMath.dayOffset(of: zone, at: now, local: local)
        if days > 0 { text += ", tomorrow" }
        if days < 0 { text += ", yesterday" }
        return text
    }

    /// Only the clocks: "Cities" stays where it is, or its open list would
    /// close under the pointer that is ticking cities in it.
    private func rebuildClocks() {
        topItems.forEach(submenu.removeItem)
        clockItems = []
        let names = chosen
        for city in Self.cities where names.contains(city.name) {
            guard let zone = TimeZone(identifier: city.zone) else { continue }
            let item = NSMenuItem(title: "", action: #selector(copyRow(_:)), keyEquivalent: "")
            item.target = self
            item.toolTip = "Click to copy"
            item.symbol("clock").stayingOpen()
            clockItems.append((item, city.name, zone))
        }
        topItems = clockItems.map(\.item)
        if topItems.isEmpty {
            let empty = NSMenuItem(title: "No cities chosen", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            topItems = [empty]
        }
        for (index, item) in topItems.enumerated() { submenu.insertItem(item, at: index) }
        updateTimes()
    }

    private func updateTimes() {
        let now = Date()
        for clock in clockItems {
            let title = Self.row(city: clock.name, zone: clock.zone, now: now)
            if clock.item.title != title { clock.item.title = title }
        }
    }

    @objc private func toggleCity(_ sender: NSMenuItem) {
        var names = chosen
        if let index = names.firstIndex(of: sender.title) {
            names.remove(at: index)
        } else {
            names.append(sender.title)
        }
        chosen = names
        sender.state = names.contains(sender.title) ? .on : .off
        rebuildClocks()
        publishToWidget()
    }

    @objc private func copyRow(_ sender: NSMenuItem) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(sender.title, forType: .string)
    }
}
