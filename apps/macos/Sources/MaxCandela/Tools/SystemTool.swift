import AppKit

/// A figure the user can pin to the menu bar, next to the ☀️.
enum SystemPin: String, CaseIterable {
    case cpu, memory, disk, battery

    var title: String {
        switch self {
        case .cpu: return "CPU"
        case .memory: return "Memory"
        case .disk: return "Free Disk Space"
        case .battery: return "Battery"
        }
    }

    /// Pure, unit-tested. The pinned figures in a fixed order, short enough
    /// for the menu bar: "CPU 12%  RAM 61%  SSD 212 GB  BAT 84%". A figure
    /// that can't be read (no battery on a desktop) is left out, not shown
    /// as a dash. Percentages are padded with a figure space so the text
    /// keeps its width as 9% becomes 10% and the menu bar doesn't shuffle.
    static func statusText(pins: Set<SystemPin>, cpu: Double?, memory: Double?,
                           diskFreeBytes: Int64?, battery: Int?) -> String? {
        func percent(_ fraction: Double) -> String {
            let value = Int((max(0, min(1, fraction)) * 100).rounded())
            return (value < 10 ? "\u{2007}" : "") + "\(value)%"
        }
        var parts: [String] = []
        if pins.contains(.cpu), let cpu { parts.append("CPU \(percent(cpu))") }
        if pins.contains(.memory), let memory { parts.append("RAM \(percent(memory))") }
        if pins.contains(.disk), let diskFreeBytes {
            parts.append("SSD \(Int((Double(diskFreeBytes) / 1_000_000_000).rounded())) GB")
        }
        if pins.contains(.battery), let battery { parts.append("BAT \(percent(Double(battery) / 100))") }
        return parts.isEmpty ? nil : parts.joined(separator: "  ")
    }
}

/// System: a live read-out of CPU, memory, disk, battery, uptime and the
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

    /// Runs only while something is pinned. Every 2 s: often enough to feel
    /// live, slow enough that the sampling itself doesn't show up in the CPU
    /// figure it reports. Its own tick state, separate from the open-menu
    /// read-out, so the two sampling intervals don't shorten each other.
    private func restartPinTimer() {
        pinTimer?.invalidate()
        pinTimer = nil
        pinnedCPU = nil
        guard !pins.isEmpty else {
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
        let current = pins
        if current.contains(.cpu), let ticks = SystemStats.cpuTicks() {
            if let previous = pinTicks, let usage = SystemStats.cpuUsage(from: previous, to: ticks) {
                pinnedCPU = usage
            }
            pinTicks = ticks
        }
        let total = Double(ProcessInfo.processInfo.physicalMemory)
        let memory = current.contains(.memory) ? SystemStats.memoryUsed().map { Double($0) / total } : nil
        let disk = current.contains(.disk) ? SystemStats.disk()?.free : nil
        let battery = current.contains(.battery) ? SystemStats.battery()?.percent : nil
        let text = SystemPin.statusText(pins: current, cpu: pinnedCPU, memory: memory,
                                        diskFreeBytes: disk, battery: battery)
        guard text != statusText else { return }
        statusText = text
        onStatusChange?()
    }

    @objc private func togglePin(_ sender: NSMenuItem) {
        guard let pin = sender.representedObject as? String, let value = SystemPin(rawValue: pin) else { return }
        var current = pins
        if current.contains(value) { current.remove(value) } else { current.insert(value) }
        pins = current
        restartPinTimer()
    }

    private func updatePinsMenu() {
        let current = pins
        for item in pinsMenu.items {
            guard let raw = item.representedObject as? String, let pin = SystemPin(rawValue: raw) else { continue }
            item.state = current.contains(pin) ? .on : .off
        }
    }

    func shutdown() {
        pinTimer?.invalidate()
        #if SWIFT_PACKAGE
        fanControl.stop()
        #endif
    }

    private let submenu = NSMenu()
    private let cpuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let memoryItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let diskItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let batteryItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let batteryHealthItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let uptimeItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let ipItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    #if SWIFT_PACKAGE
    private let sensors = SMCSensors()
    private let cpuTemperatureItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let fanItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let fanControl = FanControl()
    private let fanControlItem = NSMenuItem(title: "Control the Fans…", action: nil, keyEquivalent: "")
    private let fanSliderItem = NSMenuItem()
    private lazy var fanSlider = SliderMenuItemView(
        title: "Fans at Least", symbol: "fan", value: 0, describe: FanControl.levelText
    ) { [weak self] in self?.fanControl.set($0) }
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
            (cpuItem, "cpu"), (memoryItem, "memorychip"), (diskItem, "internaldrive"),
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
            item.symbol(symbol)
        }
        rows.forEach { submenu.addItem($0.0) }
        #if SWIFT_PACKAGE
        fanControlItem.target = self
        fanControlItem.action = #selector(startFanControl)
        fanControlItem.toolTip = "Asks for your Mac's administrator password"
        fanSliderItem.view = fanSlider
        let below = submenu.index(of: fanItem) + 1
        submenu.insertItem(fanSliderItem, at: below)
        submenu.insertItem(fanControlItem.symbol("slider.horizontal.3"), at: below)
        fanControl.onChange = { [weak self] in self?.fanControlChanged(problem: $0) }
        #endif
        submenu.addItem(.separator())
        submenu.addItem(ipItem)

        submenu.addItem(.separator())
        for pin in SystemPin.allCases {
            let item = NSMenuItem(title: pin.title, action: #selector(togglePin(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = pin.rawValue
            pinsMenu.addItem(item)
        }
        let pinsItem = NSMenuItem(title: "Show in Menu Bar", action: nil, keyEquivalent: "")
        pinsItem.submenu = pinsMenu
        submenu.addItem(pinsItem.symbol("pin"))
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

    private func update() {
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
        #endif

        let total = ProcessInfo.processInfo.physicalMemory
        if let used = SystemStats.memoryUsed() {
            memoryItem.title = "Memory — \(Self.bytes.string(fromByteCount: Int64(used))) of \(Self.bytes.string(fromByteCount: Int64(total)))"
        } else {
            memoryItem.title = "Memory — \(Self.bytes.string(fromByteCount: Int64(total)))"
        }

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

        if let ip = SystemStats.localIPAddress() {
            ipItem.title = "Local IP — \(ip)"
            ipItem.isHidden = false
        } else {
            ipItem.isHidden = true
        }
    }

    #if SWIFT_PACKAGE
    @objc private func startFanControl() { fanControl.start() }

    private func fanControlChanged(problem: String?) {
        if fanControl.state != .on { fanSlider.show(0) }
        update()
        guard let problem else { return }
        let alert = NSAlert()
        alert.messageText = "The Fans Are Back Under macOS"
        alert.informativeText = problem
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
    #endif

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
