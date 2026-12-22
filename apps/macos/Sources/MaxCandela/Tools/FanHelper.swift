// Only in builds made with Swift Package Manager; see SMCSensors.swift.
#if SWIFT_PACKAGE
import Foundation

/// Decides, once a second, who runs the fans. Pure, unit-tested.
///
/// While the fans are held, macOS can't speed them up, and the SMC's own
/// minimum-speed keys are read-only (checked on an M1 Pro). So the promise that
/// the fans never run slower than macOS wants is kept by asking: on a warm chip
/// the fans go back to macOS for a few seconds in every `lookEvery`, and what
/// it asks for there becomes the least they are held at.
struct FanGovernor {
    enum Order: Equatable {
        /// macOS decides.
        case macOS
        /// Hold the fans at these speeds, one per fan.
        case hold([Double])
    }

    /// Below this macOS leaves the fans off or at their minimum, so there is
    /// nothing to look for.
    static let warm = 78.0
    static let lookEvery: TimeInterval = 30
    /// How long macOS gets to settle on a speed before it is read.
    static let lookFor: TimeInterval = 4

    /// What the user asked for, 0 (leave it to macOS) to 100 (flat out).
    var percent = 0
    private(set) var order = Order.macOS
    private var since = -TimeInterval.infinity
    private var macOSWants: [Double] = []

    /// `asked` is the speed each fan is being told to run at, which is macOS's
    /// own choice only while `order` is `.macOS`.
    mutating func next(now: TimeInterval, hottest: Double?, asked: [Double], limits: [ClosedRange<Double>]) -> Order {
        // Without a temperature there is no telling when to look, so don't hold.
        guard percent > 0, let hottest, !limits.isEmpty, asked.count == limits.count else {
            return turn(.macOS, at: now)
        }
        let goal = limits.map { Self.speed(percent: percent, limits: $0) }
        switch order {
        case .macOS:
            guard now - since >= Self.lookFor else { return order }
            macOSWants = asked
            // Already at least as fast as asked: stay out of the way.
            guard zip(goal, asked).contains(where: { $0 > $1 }) else { return order }
        case .hold:
            if percent < 100, hottest >= Self.warm, now - since >= Self.lookEvery {
                return turn(.macOS, at: now)
            }
        }
        return turn(.hold(zip(goal, macOSWants).map { max($0, $1) }), at: now)
    }

    /// Notes when the fans change hands; a new speed while holding does not count.
    private mutating func turn(_ new: Order, at now: TimeInterval) -> Order {
        if (order == .macOS) != (new == .macOS) { since = now }
        order = new
        return new
    }

    /// 1% is the fan's slowest speed, 100% its fastest.
    static func speed(percent: Int, limits: ClosedRange<Double>) -> Double {
        let share = Double(min(max(percent, 0), 100)) / 100
        return limits.lowerBound + (limits.upperBound - limits.lowerBound) * share
    }

    /// The last whole line of what the app sent, as a percentage; anything
    /// that isn't a number from 0 to 100 is ignored.
    static func percent(in text: String) -> Int? {
        text.split(separator: "\n", omittingEmptySubsequences: false).dropLast()
            .compactMap { Int($0) }.last { (0...100).contains($0) }
    }
}

/// The part that runs as root: this same program, started by `FanControl` with
/// `--fan-helper`, which `main.swift` hands over before any of the app starts.
///
/// It does one thing, so that root can do nothing else: read percentages from
/// the app's socket and set the fans. When the app goes away, by quitting or by
/// crashing, the socket closes, the fans go back to macOS and this exits.
enum FanHelper {
    static let argument = "--fan-helper"

    private static var isStopping: sig_atomic_t = 0

    static func run(socketPath: String) -> Never {
        guard getuid() == 0 else { fail("The fan helper needs root.") }
        guard let smc = SMCConnection() else { fail("This Mac's fans can't be reached.") }
        let speeds = SMCSensors.fanKeys("Tg", in: smc), modes = SMCSensors.fanKeys("Md", in: smc)
        let limits = zip(SMCSensors.fanKeys("Mn", in: smc), SMCSensors.fanKeys("Mx", in: smc)).compactMap { low, high in
            smc.value(of: low).flatMap { low in smc.value(of: high).flatMap { low < $0 ? low...$0 : nil } }
        }
        guard !speeds.isEmpty, limits.count == speeds.count else { fail("This Mac has no fans that can be set.") }
        let heat = smc.keys { SMCSensors.isCPUSensor($0) || SMCSensors.isGPUSensor($0) }

        guard let app = UnixSocket.connect(to: socketPath) else { fail("MaxCandela is no longer running.") }

        /// Hands every fan back; true once macOS has them all.
        func handBack() -> Bool {
            modes.map { smc.bytes(of: $0) == [0] || smc.write([0], to: $0) }.allSatisfy { $0 }
        }
        func hold(_ wanted: [Double]) -> Bool {
            zip(zip(speeds, modes), wanted).allSatisfy { keys, speed in
                // Also puts it back when macOS took over, as after a sleep.
                if let now = smc.value(of: keys.0), abs(now - speed) < 1, smc.bytes(of: keys.1) != [0] { return true }
                return smc.write([1], to: keys.1) && smc.write(speed, to: keys.0)
            }
        }

        for name in [SIGTERM, SIGINT, SIGHUP] { signal(name) { _ in FanHelper.isStopping = 1 } }
        var governor = FanGovernor()
        var isHolding = false
        var received = ""
        while isStopping == 0 {
            var waiting = pollfd(fd: app, events: Int16(POLLIN), revents: 0)
            if poll(&waiting, 1, 1000) > 0 {
                var buffer = [UInt8](repeating: 0, count: 256)
                let count = read(app, &buffer, buffer.count)
                guard count > 0 else { break } // the app is gone
                received += String(decoding: buffer.prefix(count), as: UTF8.self)
                if let percent = FanGovernor.percent(in: received) { governor.percent = percent }
                received = String(received.split(separator: "\n", omittingEmptySubsequences: false).last?.suffix(16) ?? "")
            }
            let order = governor.next(now: ProcessInfo.processInfo.systemUptime,
                                      hottest: heat.compactMap(smc.value(of:)).filter(SMCSensors.plausibleCelsius.contains).max(),
                                      asked: speeds.compactMap(smc.value(of:)), limits: limits)
            switch order {
            case .macOS:
                if isHolding { isHolding = !handBack() }
            case .hold(let wanted):
                isHolding = true
                guard hold(wanted) else {
                    _ = handBack()
                    fail("This Mac didn't accept a fan speed.")
                }
            }
        }
        if isHolding { _ = handBack() }
        exit(0)
    }

    /// `osascript` passes what is written here on to the app.
    private static func fail(_ reason: String) -> Never {
        FileHandle.standardError.write(Data(reason.utf8))
        exit(1)
    }
}
#endif
