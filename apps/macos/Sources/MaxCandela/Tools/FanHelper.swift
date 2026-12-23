// Only in builds made with Swift Package Manager; see SMCSensors.swift.
#if SWIFT_PACKAGE
import Foundation

/// Decides, once a second, who runs the fans. Pure, unit-tested.
///
/// While the fans are held, macOS can't speed them up, and the SMC's own
/// minimum-speed keys are read-only (checked on an M1 Pro). So the promise that
/// the fans never run slower than macOS wants is kept by asking: on a warm chip
/// the fans go back to macOS for a few seconds, and what it asks for there
/// becomes the least they are held at.
///
/// **Asking is not free, so it happens when the answer may have changed**: the
/// chip got hotter or cooler, or `trustFor` has gone by. Where macOS wants no
/// fans they stop dead and need about ten seconds to start again. Asking every
/// 30 seconds, as this did at first, left them standing for over a third of
/// the time on a chip at 85°C (seen 2026-12-23).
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
    /// Looks are at least this far apart,
    static let lookEvery: TimeInterval = 30
    /// and this far while the temperature stays within `newsworthy` of what
    /// it was at the last one.
    static let trustFor: TimeInterval = 300
    static let newsworthy = 4.0
    /// The hottest sensor jumps by 5°C from one second to the next; this is
    /// how many seconds of it are averaged.
    static let smoothing: TimeInterval = 15
    /// How long macOS gets to settle on a speed before it is read.
    static let lookFor: TimeInterval = 4

    /// What the app asks for.
    struct Request: Equatable {
        /// The least the fans run at, 0 (leave it to macOS) to 100 (flat out).
        var percent = 0
        /// On top of what macOS wants, as a share of the fan's range: "Auto,
        /// and a bit more", for while the boost is on. Whichever of the two
        /// is faster counts; they don't add up.
        var extra = 0
    }

    var request = Request()
    private(set) var order = Order.macOS
    private var since = -TimeInterval.infinity
    private var macOSWants: [Double] = []
    private var heat: (celsius: Double, at: TimeInterval)?
    /// `heat` when macOS was last asked.
    private var lookedAt = 0.0

    /// `asked` is the speed each fan is being told to run at, which is macOS's
    /// own choice only while `order` is `.macOS`.
    mutating func next(now: TimeInterval, hottest: Double?, asked: [Double], limits: [ClosedRange<Double>]) -> Order {
        // Without a temperature there is no telling when to look, so don't hold.
        guard request != Request(), let hottest, !limits.isEmpty, asked.count == limits.count else {
            return turn(.macOS, at: now)
        }
        let heat = smoothed(hottest, at: now)
        switch order {
        case .macOS:
            guard now - since >= Self.lookFor else { return order }
            macOSWants = asked
            lookedAt = heat
            // Already at least as fast as asked: stay out of the way.
            guard zip(goals(limits, over: asked), asked).contains(where: { $0 > $1 }) else { return order }
        case .hold:
            // Held faster than the request alone, for what macOS wanted then.
            let isRaised = goals(limits, over: macOSWants) != goals(limits, over: limits.map { _ in 0 })
            let mayWantMore = heat >= Self.warm && heat >= lookedAt + Self.newsworthy
            let mayWantLess = isRaised && heat <= lookedAt - Self.newsworthy
            let isOld = (heat >= Self.warm || isRaised) && now - since >= Self.trustFor
            if max(request.percent, request.extra) < 100, now - since >= Self.lookEvery, mayWantMore || mayWantLess || isOld {
                return turn(.macOS, at: now)
            }
        }
        return turn(.hold(goals(limits, over: macOSWants)), at: now)
    }

    private mutating func smoothed(_ hottest: Double, at now: TimeInterval) -> Double {
        let before = heat ?? (hottest, now)
        let share = min(max((now - before.at) / Self.smoothing, 0), 1)
        let celsius = before.celsius + (hottest - before.celsius) * share
        heat = (celsius, now)
        return celsius
    }

    /// Never less than `wanted`, which is what macOS asked for.
    private func goals(_ limits: [ClosedRange<Double>], over wanted: [Double]) -> [Double] {
        zip(limits, wanted).map { limits, wanted in
            var goal = wanted
            if request.percent > 0 { goal = max(goal, Self.speed(percent: request.percent, limits: limits)) }
            if request.extra > 0 {
                // A fan macOS keeps off counts from its slowest speed.
                let more = Self.speed(percent: request.extra, limits: limits) - limits.lowerBound
                goal = max(goal, min(max(wanted, limits.lowerBound) + more, limits.upperBound))
            }
            return goal
        }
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

    /// The last whole line of what the app sent: "50+20", or "50" alone.
    /// Anything but numbers from 0 to 100 is ignored.
    static func request(in text: String) -> Request? {
        text.split(separator: "\n", omittingEmptySubsequences: false).dropLast().compactMap { line in
            let parts = line.split(separator: "+", omittingEmptySubsequences: false)
            let numbers = parts.compactMap { Int($0) }.filter { (0...100).contains($0) }
            guard (1...2).contains(parts.count), numbers.count == parts.count else { return nil }
            return Request(percent: numbers[0], extra: numbers.count == 2 ? numbers[1] : 0)
        }.last
    }

    /// What `request(in:)` reads back.
    static func line(for request: Request) -> String { "\(request.percent)+\(request.extra)\n" }
}

/// The part that runs as root: this same program, started by `FanControl` with
/// `--fan-helper`, which `main.swift` hands over before any of the app starts.
///
/// It does one thing, so that root can do nothing else: read requests from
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
                if let request = FanGovernor.request(in: received) { governor.request = request }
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
