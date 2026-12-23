// Only in builds made with Swift Package Manager (`swift run`), never in the
// Xcode build that goes to the App Store: the sandbox refuses the SMC, and its
// call format is not a public API (Guideline 2.5.1). Measurements:
// docs/notes/brightness.md, "Thermal handling".
#if SWIFT_PACKAGE
import Foundation

/// CPU temperature and fan speeds, read from the SMC (`SMCConnection`). This
/// type never writes; `FanHelper` does.
///
/// Apple silicon only, and checked on an M1 Pro: the CPU sensors are the keys
/// starting `Tp` and `Te` (performance and efficiency cores). Key names differ
/// between chips, so a Mac without these simply shows no row.
///
/// All SMC state lives on `queue`; what the menu reads is behind `lock`. That
/// is what makes `@unchecked Sendable` true.
final class SMCSensors: @unchecked Sendable {
    struct Reading: Equatable {
        /// Every CPU sensor, in °C.
        var cpu: [Double] = []
        /// Every fan, in revolutions per minute; 0 is a fan standing still.
        var fans: [Double] = []
    }

    private let queue = DispatchQueue(label: "com.maxcandela.smc", qos: .userInitiated)
    private let lock = NSLock()
    private var stored: Reading?

    private var smc: SMCConnection?
    private var cpuKeys: [UInt32] = []
    private var fanKeys: [UInt32] = []

    /// The last reading, or nil when there is none (yet).
    var latest: Reading? { lock.withLock { stored } }

    /// Finds this Mac's sensors, once: the SMC has ~2,000 keys and going
    /// through them takes about a second, so it happens off the main thread.
    init() {
        guard !AppSandbox.isActive else { return }
        queue.async { [self] in
            guard let smc = SMCConnection() else { return }
            self.smc = smc
            fanKeys = Self.fanKeys("Ac", in: smc)
            cpuKeys = smc.keys(where: Self.isCPUSensor).filter { smc.value(of: $0) != nil }
            sample()
        }
    }

    /// Reads the sensors again; `latest` has the result a few milliseconds
    /// later, and `done` is then called on the main thread.
    func refresh(then done: (() -> Void)? = nil) {
        queue.async { [self] in
            sample()
            guard let done else { return }
            // The common modes, so it isn't held up by an open menu.
            RunLoop.main.perform(inModes: [.common], block: done)
            CFRunLoopWakeUp(CFRunLoopGetMain())
        }
    }

    private func sample() {
        guard let smc else { return }
        let reading = Reading(cpu: cpuKeys.compactMap(smc.value(of:)).filter(Self.plausibleCelsius.contains),
                              fans: fanKeys.compactMap(smc.value(of:)).filter { (0...20_000).contains($0) })
        lock.withLock { stored = reading }
    }

    /// One key per fan: "Ac" is its speed, "Tg" the speed asked for, "Mn" and
    /// "Mx" its limits, "Md" who decides (0 is macOS).
    static func fanKeys(_ suffix: String, in smc: SMCConnection) -> [UInt32] {
        (0..<Int(smc.bytes(of: code("FNum"))?.first ?? 0)).prefix(10).map { code("F\($0)\(suffix)") }
    }

    // MARK: Pure, unit-tested

    /// A sensor that is switched off reads 0 or less.
    static let plausibleCelsius: ClosedRange<Double> = 1...130

    static func code(_ name: String) -> UInt32 { SMCConnection.code(name) }

    static func isCPUSensor(_ key: UInt32) -> Bool {
        key >> 16 == code("Tp") || key >> 16 == code("Te")
    }

    static func isGPUSensor(_ key: UInt32) -> Bool { key >> 16 == code("Tg") }

    /// "82°C, hottest 91°C": the average of the sensors, then the highest. In
    /// the unit the user's region uses.
    static func cpuText(_ sensors: [Double], locale: Locale = .autoupdatingCurrent) -> String? {
        guard let hottest = sensors.max(), let average = average(sensors) else { return nil }
        return "\(FansWidgetData.temperature(average, locale: locale)), hottest \(FansWidgetData.temperature(hottest, locale: locale))"
    }

    static func average(_ sensors: [Double]) -> Double? {
        sensors.isEmpty ? nil : sensors.reduce(0, +) / Double(sensors.count)
    }

    /// "1,717 and 1,828 rpm", or "off" when every fan stands still.
    static func fanText(_ fans: [Double], locale: Locale = .autoupdatingCurrent) -> String? {
        FansWidgetData.speeds(fans, locale: locale)
    }
}
#endif
