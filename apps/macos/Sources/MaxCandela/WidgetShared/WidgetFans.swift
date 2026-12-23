// The Fans widget and the fan rows of the System widget. Never in the App
// Store build: SWIFT_PACKAGE is the app made with Swift Package Manager (the
// only one with the fan code, see Tools/SMCSensors.swift), MAXCANDELA_FANS
// the widget extension that scripts/local-app.sh builds to go with it.
#if SWIFT_PACKAGE || MAXCANDELA_FANS
import Foundation

/// What the app tells its widgets about the fans (fans.json). A widget is
/// sandboxed and can't read them itself.
struct FansWidgetData: Codable, Equatable {
    /// Who runs the fans.
    enum Control: String, Codable {
        /// macOS, and MaxCandela has not been allowed to.
        case off
        /// macOS still; the administrator password has been asked for.
        case asking
        /// MaxCandela may: `percent` says what it asks of them.
        case on
    }

    /// False once the app has quit, which hands the fans back.
    var isRunning = true
    var control = Control.off
    /// The least the fans run at, 0…100; 0 leaves them to macOS.
    var percent = 0
    /// On top of what macOS wants, in percent: 5, 80 or 100 while the boost is on.
    var extra = 0
    /// Every fan, in revolutions per minute; 0 is a fan standing still.
    var fans: [Int] = []
    /// The CPU's sensors, in °C: their average, and the highest.
    var cpu: Double?
    var hottest: Double?
    var readAt: Date?

    static let notRunning = FansWidgetData(isRunning: false)

    /// The app reads the fans every minute while a widget shows them, so an
    /// older file is from an app that crashed, or a Mac that slept.
    static let currentFor: TimeInterval = 5 * 60

    func isCurrent(at now: Date) -> Bool {
        guard isRunning, let readAt else { return false }
        return abs(now.timeIntervalSince(readAt)) <= Self.currentFor
    }

    /// The button that is lit: the setting in force, or nil when that isn't
    /// known. While the password is waited for it is the one asked for.
    func setting(at now: Date) -> Int? {
        guard isRunning else { return 0 }
        guard isCurrent(at: now) else { return nil }
        return control == .off ? 0 : percent
    }

    /// One line under the speed.
    func status(at now: Date) -> String {
        guard isRunning else { return "MaxCandela isn't running" }
        guard isCurrent(at: now) else { return "Not read lately" }
        switch control {
        case .asking: return "Waiting for password"
        case .on where percent > 0: return percent == 100 ? "At full speed" : "At least \(percent)%"
        case .on where extra >= 100: return "Boost: full speed"
        case .on where extra > 0: return "Boost: macOS + \(extra)%"
        case .on, .off: return "macOS decides"
        }
    }

    // MARK: Texts

    /// "1,717 and 1,828 rpm", or "off" when every fan stands still.
    static func speeds(_ fans: [Double], locale: Locale = .autoupdatingCurrent) -> String? {
        guard !fans.isEmpty else { return nil }
        guard fans.contains(where: { $0 >= 1 }) else { return "off" }
        return fans.map { figure($0, locale: locale) }.joined(separator: " and ") + " rpm"
    }

    /// "1,828".
    static func figure(_ speed: Double, locale: Locale = .autoupdatingCurrent) -> String {
        speed.formatted(.number.precision(.fractionLength(0)).locale(locale))
    }

    /// "82°C", in the unit the user's region uses.
    static func temperature(_ celsius: Double, locale: Locale = .autoupdatingCurrent) -> String {
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.numberFormatter.maximumFractionDigits = 0
        return formatter.string(from: Measurement(value: celsius, unit: UnitTemperature.celsius))
    }

    /// On a button: "Auto", "50%", "Max".
    static func buttonTitle(_ percent: Int) -> String {
        percent <= 0 ? "Auto" : percent >= 100 ? "Max" : "\(percent)%"
    }

    static func sample(now: Date) -> FansWidgetData {
        FansWidgetData(control: .on, percent: 50, fans: [2893, 3125], cpu: 62, hottest: 71, readAt: now)
    }
}

/// The speeds the widgets offer; the menu's slider has every one between.
enum FanPresets {
    static let all = [0, 25, 50, 75, 100]
    /// What the small size has room for.
    static let few = [0, 50, 100]
}
#endif
