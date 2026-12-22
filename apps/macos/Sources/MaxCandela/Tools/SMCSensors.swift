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

    /// Reads the sensors again; `latest` has the result a few milliseconds later.
    func refresh() {
        queue.async { [self] in sample() }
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
        guard let hottest = sensors.max() else { return nil }
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.numberFormatter.maximumFractionDigits = 0
        func text(_ celsius: Double) -> String {
            formatter.string(from: Measurement(value: celsius, unit: UnitTemperature.celsius))
        }
        return "\(text(sensors.reduce(0, +) / Double(sensors.count))), hottest \(text(hottest))"
    }

    /// "1,717 and 1,828 rpm", or "off" when every fan stands still.
    static func fanText(_ fans: [Double], locale: Locale = .autoupdatingCurrent) -> String? {
        guard !fans.isEmpty else { return nil }
        guard fans.contains(where: { $0 >= 1 }) else { return "off" }
        let figures = fans.map { $0.formatted(.number.precision(.fractionLength(0)).locale(locale)) }
        return figures.joined(separator: " and ") + " rpm"
    }
}
#endif
