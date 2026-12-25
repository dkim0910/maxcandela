import AppKit

/// A figure the user can pin to the menu bar, next to the ☀️.
///
/// Every row of the System menu has one. The raw value is what is saved:
/// never rename one. The order is the menu's.
enum SystemPin: String, CaseIterable {
    case cpu
    #if SWIFT_PACKAGE
    case cpuTemperature, fans
    #endif
    case memory, swap, disk, battery, batteryHealth, uptime, localIP

    var title: String {
        switch self {
        case .cpu: return "CPU"
        #if SWIFT_PACKAGE
        case .cpuTemperature: return "CPU Temperature"
        case .fans: return "Fan Speed"
        #endif
        case .memory: return "Memory"
        case .swap: return "Swap Used"
        case .disk: return "Free Disk Space"
        case .battery: return "Battery"
        case .batteryHealth: return "Battery Health"
        case .uptime: return "Uptime"
        case .localIP: return "Local IP"
        }
    }

    /// Pure, unit-tested. The pinned figures in a fixed order, short enough
    /// for the menu bar: "CPU 12%  RAM 61%  SWAP 2.4 GB  BAT 84%". A figure
    /// that can't be read (no battery on a desktop) is left out, not shown
    /// as a dash. Percentages are padded with a figure space so the text
    /// keeps its width as 9% becomes 10% and the menu bar doesn't shuffle.
    /// `temperature` and `fans` come as text ("62°C", "3,125"): only a repo
    /// build has them.
    static func statusText(pins: Set<SystemPin>, cpu: Double?, memory: Double?, swapBytes: UInt64? = nil,
                           diskFreeBytes: Int64?, battery: Int?, batteryHealth: Double? = nil,
                           uptime: TimeInterval? = nil, localIP: String? = nil,
                           temperature: String? = nil, fans: String? = nil) -> String? {
        func percent(_ fraction: Double) -> String {
            let value = Int((max(0, min(1, fraction)) * 100).rounded())
            return (value < 10 ? "\u{2007}" : "") + "\(value)%"
        }
        var parts: [String] = []
        if pins.contains(.cpu), let cpu { parts.append("CPU \(percent(cpu))") }
        #if SWIFT_PACKAGE
        if pins.contains(.cpuTemperature), let temperature { parts.append(temperature) }
        if pins.contains(.fans), let fans { parts.append("FAN \(fans)") }
        #endif
        if pins.contains(.memory), let memory { parts.append("RAM \(percent(memory))") }
        if pins.contains(.swap), let swapBytes {
            // Counted like memory, in 1,024s, as Activity Monitor does.
            parts.append(String(format: "SWAP %.1f GB", Double(swapBytes) / 1_073_741_824))
        }
        if pins.contains(.disk), let diskFreeBytes {
            parts.append("SSD \(Int((Double(diskFreeBytes) / 1_000_000_000).rounded())) GB")
        }
        if pins.contains(.battery), let battery { parts.append("BAT \(percent(Double(battery) / 100))") }
        if pins.contains(.batteryHealth), let batteryHealth { parts.append("HEALTH \(percent(batteryHealth))") }
        if pins.contains(.uptime), let uptime { parts.append("UP \(SystemStats.uptimeText(seconds: uptime))") }
        if pins.contains(.localIP), let localIP { parts.append("IP \(localIP)") }
        return parts.isEmpty ? nil : parts.joined(separator: "  ")
    }
}

/// System: a live read-out of CPU, memory, swap, disk, battery, uptime and the
/// local IP address. A build run from the repo adds the CPU temperature, the
/// fan speeds (SMCSensors) and a slider for the fans (FanControl), which the
/// App Store build can't have. Clicking a row copies its figure; "Show in Menu
/// Bar" pins the ones you choose next to the status icon.
final class SystemTool: MenuTool {
    let menuItem = NSMenuItem(title: "System", action: nil, keyEquivalent: "")
    var onStatusChange: (() -> Void)?

    // MARK: Pinned figures

    private static let pinsKey = "com.maxcandela.system.pins"
    private let pinsMenu = NSMenu()
    private var pinTimer: Timer?
    private var pinTicks: SystemStats.CPUTicks?
    private var pinnedCPU: Double?
    private(set) var statusText: String?

    private var pins: Set<SystemPin> {
        get { Set((UserDefaults.standard.stringArray(forKey: Self.pinsKey) ?? []).compactMap(SystemPin.init)) }
        set { UserDefaults.standard.set(newValue.map(\.rawValue).sorted(), forKey: Self.pinsKey) }
    }
    private var shownPins: Set<SystemPin> { showsIP ? pins : pins.subtracting([.localIP]) }

    // MARK: Show Local IP

    private static let showsIPKey = "com.maxcandela.system.showsLocalIP"
    private let showIPItem = NSMenuItem(title: "Show Local IP", action: nil, keyEquivalent: "")

    /// The address in the menu, the menu bar and the System widget, or in none
    /// of them. Off until it is switched on: not everyone wants it on a screen
    /// they share. A pin for it is kept, and shows again with the address.
    private var showsIP: Bool {
        get { UserDefaults.standard.bool(forKey: Self.showsIPKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.showsIPKey) }
    }

    @objc private func toggleShowsIP() {
        showsIP.toggle()
        WidgetFeed.shared.setSystem(SystemWidgetSettings(showsLocalIP: showsIP))
        updatePinsMenu()
        update()
        restartPinTimer()
    }

    /// Runs only while something is pinned. Every 2 s: often enough to feel
    /// live, slow enough that the sampling itself doesn't show up in the CPU
    /// figure it reports. Its own tick state, separate from the open-menu
    /// read-out, so the two sampling intervals don't shorten each other.
    private func restartPinTimer() {
        pinTimer?.invalidate()
        pinTimer = nil
        pinnedCPU = nil
        guard !shownPins.isEmpty else {
            statusText = nil
            onStatusChange?()
            return
        }
        pinTicks = SystemStats.cpuTicks()
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            self?.updatePinned()
        }
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
        pinTimer = timer
        updatePinned()
    }

    private func updatePinned() {
        let current = shownPins
        if current.contains(.cpu), let ticks = SystemStats.cpuTicks() {
            if let previous = pinTicks, let usage = SystemStats.cpuUsage(from: previous, to: ticks) {
                pinnedCPU = usage
            }
            pinTicks = ticks
        }
        let total = Double(ProcessInfo.processInfo.physicalMemory)
        let memory = current.contains(.memory) ? SystemStats.memoryUsed().map { Double($0) / total } : nil
        let swap = current.contains(.swap) ? SystemStats.swapUsed() : nil
        let disk = current.contains(.disk) ? SystemStats.disk()?.free : nil
        let battery = current.isDisjoint(with: [.battery, .batteryHealth]) ? nil : SystemStats.battery()
        let uptime = current.contains(.uptime) ? SystemStats.bootDate().map { Date().timeIntervalSince($0) } : nil
        let ip = current.contains(.localIP) ? SystemStats.localIPAddress() : nil
        var temperature: String?, fans: String?
        #if SWIFT_PACKAGE
        if !current.isDisjoint(with: [.cpuTemperature, .fans]) {
            let reading = sensors.latest
            temperature = reading.flatMap { SMCSensors.average($0.cpu) }.map { FansWidgetData.temperature($0) }
            // The fastest: two figures side by side are too wide up there.
            fans = reading?.fans.max().map { $0 < 1 ? "off" : FansWidgetData.figure($0) }
            sensors.refresh() // for the next pass, two seconds from now
        }
        #endif
        let text = SystemPin.statusText(pins: current, cpu: pinnedCPU, memory: memory, swapBytes: swap,
                                        diskFreeBytes: disk, battery: battery?.percent,
                                        batteryHealth: battery?.health, uptime: uptime, localIP: ip,
                                        temperature: temperature, fans: fans)
        guard text != statusText else { return }
        statusText = text
        onStatusChange?()
    }

    @objc private func togglePin(_ sender: NSMenuItem) {
        guard let pin = sender.representedObject as? String, let value = SystemPin(rawValue: pin) else { return }
        var current = pins
        if current.contains(value) { current.remove(value) } else { current.insert(value) }
        pins = current
        updatePinsMenu()
        restartPinTimer()
    }

    private func updatePinsMenu() {
        let current = pins
        for item in pinsMenu.items {
            guard let raw = item.representedObject as? String, let pin = SystemPin(rawValue: raw) else { continue }
            item.state = current.contains(pin) ? .on : .off
            if pin == .localIP { item.isHidden = !showsIP }
            #if SWIFT_PACKAGE
            // Not every Mac has fans, or sensors under the names we know.
            let reading = sensors.latest
            if pin == .cpuTemperature { item.isHidden = reading?.cpu.isEmpty ?? true }
            if pin == .fans { item.isHidden = reading?.fans.isEmpty ?? true }
            #endif
        }
        showIPItem.state = showsIP ? .on : .off
    }

    func shutdown() {
        pinTimer?.invalidate()
        #if SWIFT_PACKAGE
        [widgetTimer, settleTimer].forEach { $0?.invalidate() }
        fanControl.stop()
        #endif
    }

    private let submenu = NSMenu()
    private let cpuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let memoryItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let swapItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let diskItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let batteryItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let batteryHealthItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let uptimeItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let ipItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    #if SWIFT_PACKAGE
    private let sensors = SMCSensors()
    private let cpuTemperatureItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let fanItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    let fanControl = FanControl()
    private let fanControlItem = NSMenuItem(title: "Control the Fans…", action: nil, keyEquivalent: "")
    private let fanSliderItem = NSMenuItem()
    private lazy var fanSlider = SliderMenuItemView(
        title: "Fans at Least", symbol: "fan", value: 0, describe: FanControl.levelText
    ) { [weak self] in
        self?.fanControl.set($0)
        self?.fansWereSet()
    }
    private let boostFansItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var boostIsOn = false
    private var thermalObserver: NSObjectProtocol?
    /// The boost asks for the password once in a run: whoever pressed Cancel
    /// isn't asked again each time it comes on.
    private var hasAskedForBoost = false
    /// The question on the screen is the boost's, not the user's own.
    private var isAskingForBoost = false
    private var widgetTimer: Timer?
    private var settleTimer: Timer?
    #endif

    private var lastTicks: SystemStats.CPUTicks?
    private var lastSampleAt = Date.distantPast
    private var cpuText = "…"

    private static let bytes: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .memory
        return formatter
    }()

    private static let diskBytes: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()

    init() {
        var rows: [(NSMenuItem, String)] = [
            (cpuItem, "cpu"), (memoryItem, "memorychip"),
            (swapItem, "arrow.left.arrow.right"), (diskItem, "internaldrive"),
            (batteryItem, "battery.75"), (batteryHealthItem, "heart"), (uptimeItem, "clock"),
        ]
        #if SWIFT_PACKAGE
        rows.insert(contentsOf: [(cpuTemperatureItem, "thermometer.medium"), (fanItem, "fan")], at: 1)
        #endif
        // Real rows, not disabled ones: AppKit draws a disabled row grey, which
        // made the whole read-out look unavailable. Each copies itself.
        for (item, symbol) in rows + [(ipItem, "network")] {
            item.target = self
            item.action = #selector(copyRow(_:))
            item.toolTip = "Click to copy"
            item.symbol(symbol).stayingOpen()
        }
        rows.forEach { submenu.addItem($0.0) }
        #if SWIFT_PACKAGE
        fanControlItem.target = self
        fanControlItem.action = #selector(startFanControl)
        fanControlItem.toolTip = "Asks for your Mac's administrator password"
        fanSliderItem.view = fanSlider
        boostFansItem.target = self
        boostFansItem.action = #selector(toggleFansWithBoost)
        boostFansItem.stayingOpen()
        boostFansItem.toolTip = "5% over what macOS wants, 80% when macOS reports serious heat, full speed when it is critical. Asks for your Mac's administrator password the first time the boost comes on"
        let below = submenu.index(of: fanItem) + 1
        submenu.insertItem(boostFansItem.symbol("sun.max"), at: below)
        submenu.insertItem(fanSliderItem, at: below)
        submenu.insertItem(fanControlItem.symbol("slider.horizontal.3"), at: below)
        fanControl.onChange = { [weak self] in self?.fanControlChanged(problem: $0) }
        // Foundation posts the change only once the state has been read.
        _ = ProcessInfo.processInfo.thermalState
        thermalObserver = NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.followBoost() }
        startFeedingWidgets()
        #endif
        submenu.addItem(.separator())
        submenu.addItem(ipItem)

        submenu.addItem(.separator())
        for pin in SystemPin.allCases {
            let item = NSMenuItem(title: pin.title, action: #selector(togglePin(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = pin.rawValue
            pinsMenu.addItem(item.stayingOpen())
        }
        let pinsItem = NSMenuItem(title: "Show in Menu Bar", action: nil, keyEquivalent: "")
        pinsItem.submenu = pinsMenu
        submenu.addItem(pinsItem.symbol("pin"))
        showIPItem.target = self
        showIPItem.action = #selector(toggleShowsIP)
        showIPItem.toolTip = "In this menu, in the menu bar and on the System widget"
        submenu.addItem(showIPItem.symbol("eye").stayingOpen())
        WidgetFeed.shared.setSystem(SystemWidgetSettings(showsLocalIP: showsIP))
        menuItem.submenu = submenu
        restartPinTimer()
        menuItem.symbol("cpu")
    }

    func menuWillOpen() {
        // Prime the CPU sample so the first figure covers the time until the
        // next tick rather than everything since boot.
        lastTicks = SystemStats.cpuTicks()
        lastSampleAt = Date()
        cpuText = "…"
        #if SWIFT_PACKAGE
        sensors.refresh()
        #endif
        updatePinsMenu()
        update()
    }

    func tick() {
        // The menu ticker runs at 5 Hz; a CPU figure over 0.2 s is noise.
        guard Date().timeIntervalSince(lastSampleAt) >= 1 else { return }
        if let current = SystemStats.cpuTicks() {
            if let previous = lastTicks, let usage = SystemStats.cpuUsage(from: previous, to: current) {
                cpuText = String(format: "%.0f%%", usage * 100)
            }
            lastTicks = current
        }
        lastSampleAt = Date()
        update()
        #if SWIFT_PACKAGE
        sensors.refresh() // for the next pass, a second from now
        #endif
    }

    #if DEBUG
    /// Shown instead of this Mac's own figures, for a picture that is
    /// published (`MAXCANDELA_SHOT`). The System widget's sample, so the menu
    /// and the widget agree when they are side by side.
    private var screenshotFigures: SystemWidgetFigures?

    /// The System menu, or its list of pins, with sample figures. Nothing is saved.
    func menuForScreenshot(pins wantsPins: Bool) -> NSMenu {
        menuWillOpen()
        screenshotFigures = .sample(now: Date())
        update()
        for item in pinsMenu.items {
            let pin = (item.representedObject as? String).flatMap(SystemPin.init)
            item.state = [.cpu, .memory, .battery].contains(pin) ? .on : .off
            if pin == .localIP { item.isHidden = true }
        }
        showIPItem.state = .off // as on a new install
        return wantsPins ? pinsMenu : submenu
    }

    private func show(_ figures: SystemWidgetFigures) {
        cpuItem.title = "CPU — \(Int(((figures.cpu ?? 0) * 100).rounded()))%"
        memoryItem.title = "Memory — \(Self.bytes.string(fromByteCount: Int64(figures.memoryUsed ?? 0))) of \(Self.bytes.string(fromByteCount: Int64(figures.memoryTotal ?? 0)))"
        swapItem.title = Self.swapRow(1_610_612_736)
        diskItem.title = "Disk — \(Self.diskBytes.string(fromByteCount: figures.diskFree ?? 0)) free of \(Self.diskBytes.string(fromByteCount: figures.diskTotal ?? 0))"
        batteryItem.title = "Battery — \(figures.battery ?? 0)%"
        batteryHealthItem.title = "Battery — \(Int(((figures.batteryHealth ?? 0) * 100).rounded()))% health, \(figures.batteryCycles ?? 0) cycles"
        uptimeItem.title = "Uptime — \(SystemStats.uptimeText(seconds: Date().timeIntervalSince(figures.bootDate ?? Date())))"
        [swapItem, diskItem, batteryItem, batteryHealthItem, uptimeItem].forEach { $0.isHidden = false }
        ipItem.isHidden = true
    }
    #endif

    private func update() {
        #if DEBUG
        if let screenshotFigures { return show(screenshotFigures) }
        #endif
        cpuItem.title = "CPU — \(cpuText)"

        #if SWIFT_PACKAGE
        let reading = sensors.latest
        let temperature = reading.flatMap { SMCSensors.cpuText($0.cpu) }
        cpuTemperatureItem.title = "CPU Temperature — \(temperature ?? "")"
        cpuTemperatureItem.isHidden = temperature == nil
        let fans = reading.flatMap { SMCSensors.fanText($0.fans) }
        fanItem.title = "\(reading?.fans.count == 1 ? "Fan" : "Fans") — \(fans ?? "")"
        fanItem.isHidden = fans == nil
        fanControlItem.isHidden = fans == nil || fanControl.state != .off
        fanSliderItem.isHidden = fanControl.state != .on
        boostFansItem.isHidden = fans == nil
        boostFansItem.state = fansFollowBoost ? .on : .off
        let extra = fanControl.state == .on ? fanControl.extra : 0
        boostFansItem.title = "More Fan While Boosting" + (extra > 0 ? " (+\(extra)%)" : "")
        #endif

        let total = ProcessInfo.processInfo.physicalMemory
        if let used = SystemStats.memoryUsed() {
            memoryItem.title = "Memory — \(Self.bytes.string(fromByteCount: Int64(used))) of \(Self.bytes.string(fromByteCount: Int64(total)))"
        } else {
            memoryItem.title = "Memory — \(Self.bytes.string(fromByteCount: Int64(total)))"
        }

        let swap = SystemStats.swapUsed()
        swapItem.title = Self.swapRow(swap ?? 0)
        swapItem.isHidden = swap == nil

        if let disk = SystemStats.disk() {
            diskItem.title = "Disk — \(Self.diskBytes.string(fromByteCount: disk.free)) free of \(Self.diskBytes.string(fromByteCount: disk.total))"
            diskItem.isHidden = false
        } else {
            diskItem.isHidden = true
        }

        if let battery = SystemStats.battery() {
            batteryItem.title = "Battery — \(battery.percent)%\(battery.isCharging ? ", charging" : "")"
            batteryItem.isHidden = false
            var parts: [String] = []
            if let health = battery.health { parts.append(String(format: "%.0f%% health", health * 100)) }
            if let cycles = battery.cycleCount { parts.append("\(cycles) cycles") }
            batteryHealthItem.title = "Battery — " + parts.joined(separator: ", ")
            batteryHealthItem.isHidden = parts.isEmpty
        } else {
            batteryItem.isHidden = true
            batteryHealthItem.isHidden = true
        }

        if let boot = SystemStats.bootDate() {
            uptimeItem.title = "Uptime — \(SystemStats.uptimeText(seconds: Date().timeIntervalSince(boot)))"
            uptimeItem.isHidden = false
        } else {
            uptimeItem.isHidden = true
        }

        if showsIP, let ip = SystemStats.localIPAddress() {
            ipItem.title = "Local IP — \(ip)"
            ipItem.isHidden = false
        } else {
            ipItem.isHidden = true
        }
    }

    #if SWIFT_PACKAGE
    @objc private func startFanControl() {
        isAskingForBoost = false
        fanControl.start()
    }

    // MARK: More fan while the boost is on

    private static let fansFollowBoostKey = "com.maxcandela.system.fansFollowBoost"
    private var fansFollowBoost: Bool {
        get { UserDefaults.standard.object(forKey: Self.fansFollowBoostKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.fansFollowBoostKey) }
    }

    @objc private func toggleFansWithBoost() {
        fansFollowBoost.toggle()
        hasAskedForBoost = false // switched on by hand: may ask again
        followBoost()
        update()
    }

    /// The boost is on or off, whoever switched it. Call freely. It stays
    /// "on" while the heat guard holds it back, when the fans matter most.
    func boostChanged(_ isOn: Bool) {
        guard isOn != boostIsOn else { return }
        boostIsOn = isOn
        followBoost()
    }

    /// The boost, the row in the menu or macOS's heat state changed.
    private func followBoost() {
        let extra = boostIsOn && fansFollowBoost ? FanControl.boostExtra(for: ThermalMonitor.osThermalState) : 0
        guard extra != fanControl.extra else { return }
        fanControl.extra = extra
        if extra == 0, isAskingForBoost, fanControl.state == .asking, fanControl.level == 0 {
            // Nobody needs the answer any more. It wasn't a no, either.
            fanControl.stop()
            isAskingForBoost = false
            hasAskedForBoost = false
        }
        update()
        fansWereSet()
        guard extra > 0 else { return }
        // A moment later: a double-click on the icon switches the boost on
        // and off again, and right after launch the sensors aren't read yet.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.sensors.refresh { [weak self] in self?.askForBoost() }
        }
    }

    private func askForBoost() {
        guard fanControl.extra > 0, fanControl.state == .off, !hasAskedForBoost,
              sensors.latest?.fans.isEmpty == false else { return }
        hasAskedForBoost = true
        isAskingForBoost = true
        // The password dialog can't be typed in under an open menu.
        if StayOpenMenu.closeFirst(then: { [weak self] in self?.fanControl.start() }) { return }
        fanControl.start()
    }

    private func fanControlChanged(problem: String?) {
        if fanControl.state != .asking { isAskingForBoost = false }
        fanSlider.show(fanControl.level)
        update()
        fansWereSet()
        guard let problem else { return }
        // From the run loop: the helper's end is reported on the main queue,
        // and a dialog opened there holds up everything else on it.
        RunLoop.main.perform(inModes: [.default]) {
            let alert = NSAlert()
            alert.messageText = "The Fans Are Back Under macOS"
            alert.informativeText = problem
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    // MARK: The fans on the widgets

    /// The Fans widget and the large System widget show what is read here:
    /// a widget is sandboxed and can't. Once at launch, then every minute
    /// while one of them is placed. That only keeps the file current; the
    /// widgets look at it when they are drawn, every quarter of an hour.
    private func startFeedingWidgets() {
        guard WidgetFeed.shared.isActive else { return }
        sensors.refresh { [weak self] in self?.publishFans(redraw: true) }
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            guard let self, !WidgetFeed.shared.placed.isDisjoint(with: [.fans, .system]) else { return }
            self.sensors.refresh { [weak self] in self?.publishFans(redraw: false) }
        }
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        widgetTimer = timer
    }

    private func publishFans(redraw: Bool) {
        let reading = sensors.latest
        WidgetFeed.shared.setFans(FansWidgetData(
            control: fanControl.state.forWidget, percent: FanControl.percent(fanControl.level),
            extra: fanControl.state == .on ? fanControl.extra : 0,
            fans: (reading?.fans ?? []).map { Int($0.rounded()) },
            cpu: reading.flatMap { SMCSensors.average($0.cpu) }, hottest: reading?.cpu.max(),
            readAt: Date()), redraw: redraw)
    }

    /// The slider, a widget or the helper changed what the fans are asked
    /// for. The widgets are told once a drag has come to rest, and again
    /// when the fans have had time to get there: from a standstill they take
    /// about 13 seconds.
    private func fansWereSet() {
        guard WidgetFeed.shared.isActive else { return }
        redrawFans(after: WidgetSwitchBoard.settle) { [weak self] in self?.redrawFans(after: 15) }
    }

    private func redrawFans(after seconds: TimeInterval, then next: (() -> Void)? = nil) {
        settleTimer?.invalidate()
        let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
            self?.sensors.refresh { [weak self] in self?.publishFans(redraw: true) }
            next?()
        }
        RunLoop.main.add(timer, forMode: .common)
        settleTimer = timer
    }

    /// A press on a widget's fan button. The first one of a run asks for the
    /// administrator password, as "Control the Fans…" does, and the speed
    /// waits for it. The file is written before this returns.
    func setFansFromWidget(percent: Int) {
        isAskingForBoost = false // from here on it is the user's own question
        if percent > 0 || fanControl.state != .off {
            fanControl.set(Double(percent) / 100)
            // Auto while the password is still asked for: never mind, then.
            if percent == 0, fanControl.state == .asking { fanControl.stop() }
            if percent > 0, fanControl.state == .off { fanControl.start() }
            fanSlider.show(fanControl.level)
            update()
        }
        publishFans(redraw: false)
        fansWereSet()
    }

    /// A widget's refresh button: back once the file has the new figures.
    @MainActor
    func refreshFansForWidget() async {
        await withCheckedContinuation { done in sensors.refresh { done.resume() } }
        publishFans(redraw: true)
    }
    #endif

    /// Pure, unit-tested. "Swap Used — 1.5 GB"; "none" reads better than the
    /// formatter's "Zero KB".
    static func swapRow(_ used: UInt64) -> String {
        "Swap Used — " + (used == 0 ? "none" : bytes.string(fromByteCount: Int64(used)))
    }

    /// Copies the figure — the part after the dash — so "Local IP —
    /// 192.168.1.20" pastes as the address alone.
    @objc private func copyRow(_ sender: NSMenuItem) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(Self.value(ofRow: sender.title), forType: .string)
    }

    /// Pure, unit-tested.
    static func value(ofRow title: String) -> String {
        title.components(separatedBy: " — ").dropFirst().joined(separator: " — ")
            .trimmingCharacters(in: .whitespaces)
    }
}
