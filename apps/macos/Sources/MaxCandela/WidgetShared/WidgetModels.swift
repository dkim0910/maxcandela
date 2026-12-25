import Foundation

// What each widget shows, as the app saves it (WidgetFeed) and the widget
// reads it (WidgetShare), plus the arithmetic that turns it into what is on
// screen at a given moment. All of it pure and unit-tested (WidgetTests):
// the SwiftUI in WidgetExtension/ only lays the results out.
//
// A widget is not running while it is on screen. It hands the system a
// timeline (the picture now, and the picture at each later moment it can
// already predict) and is asked again only now and then: Apple puts a
// frequently viewed widget at 40 to 70 reloads a day
// (developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date,
// read 2026-12-19). So everything here answers "what is true at <date>?"
// rather than "what is true now?", and the moments a picture changes by
// itself (a countdown ending, a focus phase turning into a break, a plan
// limit resetting) are worked out ahead instead of waited for.

// MARK: - Times, said so they stay true

enum WidgetClock {
    /// A moment as a clock time: "4:30 PM" when it falls on `now`'s day,
    /// "Thu 4:30 PM" within a week of it, "Dec 28" beyond. Widgets say
    /// "resets 4:30 PM" and "as of 2:32 PM", never "in 2 h" or "3 min ago":
    /// a picture can stay up for half an hour, and a clock time is as true
    /// at the end of it as at the start.
    static func moment(_ date: Date, from now: Date, calendar: Calendar = .current,
                       locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        let template: String
        if calendar.isDate(date, inSameDayAs: now) {
            template = "jmm"
        } else if abs(date.timeIntervalSince(now)) < 7 * 86_400 {
            template = "EEEjmm"
        } else {
            template = "MMMd"
        }
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    /// "12:34", "1:05:00"; never negative. For a countdown that is standing
    /// still (a paused focus phase); a running one is drawn by the system.
    static func countdown(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        let (h, m, s) = (total / 3600, (total % 3600) / 60, total % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}

// MARK: - Timer & Focus

struct TimerWidgetData: Codable, Equatable {
    /// The one-shot Timer.
    struct Countdown: Codable, Equatable {
        var endsAt: Date
        /// Its full length, for the progress bar.
        var duration: TimeInterval
    }

    /// A Focus session, as `FocusSession` holds it, in wall-clock dates.
    struct Focus: Codable, Equatable {
        enum Phase: String, Codable { case work, shortBreak, longBreak }

        var phase: Phase
        /// Work sessions finished so far.
        var completedWork: Int
        /// When the running phase ends; nil while paused.
        var endsAt: Date?
        /// Time left in the phase while paused; nil while running.
        var pausedRemaining: TimeInterval?
        var workSeconds: TimeInterval
        var breakSeconds: TimeInterval
        var longBreakSeconds: TimeInterval
    }

    var timer: Countdown?
    var focus: Focus?

    static let idle = TimerWidgetData(timer: nil, focus: nil)

    /// How long the widget says "Time's up" after a timer ends. The menu bar
    /// says it for 15 seconds; a widget's pictures should be minutes apart.
    static let finishedFor: TimeInterval = 5 * 60
}

extension TimerWidgetData.Focus {
    /// The same rhythm as `FocusPreset.sessionsPerLongBreak`; WidgetTests
    /// checks the two against each other.
    static let sessionsPerLongBreak = 4

    var isPaused: Bool { pausedRemaining != nil }

    func duration(of phase: Phase) -> TimeInterval {
        switch phase {
        case .work: return workSeconds
        case .shortBreak: return breakSeconds
        case .longBreak: return longBreakSeconds
        }
    }

    /// The "2" in "Focus 2 of 4": which session of the set of four this is
    /// (work) or follows (break).
    var sessionInSet: Int {
        let n = Self.sessionsPerLongBreak
        return phase == .work ? completedWork % n + 1 : max(0, completedWork - 1) % n + 1
    }

    /// "Focus 2 of 4", "Break", "Long break".
    var title: String {
        switch phase {
        case .work: return "Focus \(sessionInSet) of \(Self.sessionsPerLongBreak)"
        case .shortBreak: return "Break"
        case .longBreak: return "Long break"
        }
    }

    /// The phase after this one, running from `date`.
    func next(startingAt date: Date) -> Self {
        var after = self
        if phase == .work { after.completedWork += 1 }
        switch phase {
        case .work:
            after.phase = after.completedWork % Self.sessionsPerLongBreak == 0 ? .longBreak : .shortBreak
        case .shortBreak, .longBreak:
            after.phase = .work
        }
        after.endsAt = date.addingTimeInterval(after.duration(of: after.phase))
        after.pausedRemaining = nil
        return after
    }

    /// The session as it will stand at `date` if nobody touches it: each
    /// phase that has ended by then gives way to the next, which starts where
    /// the last one ended. A paused session stays as it is.
    func projected(at date: Date) -> Self {
        var session = self
        // 400 phases is days of 25-minute cycles; the bound only stops a
        // zero-length phase from looping forever.
        for _ in 0..<400 {
            guard let end = session.endsAt, date >= end else { break }
            let following = session.next(startingAt: end)
            guard let nextEnd = following.endsAt, nextEnd > end else { break }
            session = following
        }
        return session
    }

    /// True when `other` is this session a moment later: what the widget's
    /// own projection already shows. The app starts each phase on its next
    /// one-second tick, not at the exact end of the last, so a small
    /// difference in the end time is the same session, not news.
    func matches(_ other: Self, tolerance: TimeInterval = 3) -> Bool {
        guard phase == other.phase, completedWork == other.completedWork,
              workSeconds == other.workSeconds, breakSeconds == other.breakSeconds,
              longBreakSeconds == other.longBreakSeconds else { return false }
        switch (endsAt, other.endsAt) {
        case let (mine?, theirs?): return abs(mine.timeIntervalSince(theirs)) <= tolerance
        case (nil, nil): return pausedRemaining == other.pausedRemaining
        default: return false
        }
    }
}

/// What the Timer & Focus widget shows at one moment.
struct TimerWidgetState: Equatable {
    enum Timer: Equatable {
        case idle
        case running(endsAt: Date, duration: TimeInterval)
        case finished(at: Date)
    }

    var timer: Timer
    var focus: TimerWidgetData.Focus?

    var isIdle: Bool { timer == .idle && focus == nil }
}

extension TimerWidgetData {
    func state(at date: Date) -> TimerWidgetState {
        var state = TimerWidgetState(timer: .idle, focus: focus?.projected(at: date))
        if let timer {
            if date < timer.endsAt {
                state.timer = .running(endsAt: timer.endsAt, duration: timer.duration)
            } else if date < timer.endsAt.addingTimeInterval(Self.finishedFor) {
                state.timer = .finished(at: timer.endsAt)
            }
        }
        return state
    }

    /// The moments after `now` at which the picture changes by itself: the
    /// timer ending, "Time's up" going away, and the next `phases` focus
    /// phases turning over. Sorted, none twice.
    func changeDates(after now: Date, phases: Int = 8) -> [Date] {
        var dates: [Date] = []
        if let timer {
            dates.append(timer.endsAt)
            dates.append(timer.endsAt.addingTimeInterval(Self.finishedFor))
        }
        if var session = focus?.projected(at: now) {
            for _ in 0..<phases {
                guard let end = session.endsAt else { break }
                dates.append(end)
                session = session.next(startingAt: end)
            }
        }
        return Array(Set(dates.filter { $0 > now })).sorted()
    }

    /// The moments ahead at which the widget needs another picture: a timer
    /// ending, "Time's up" going away, a focus phase giving way to the next
    /// (two of them; the widget is asked again after the last). **Nothing
    /// in between.** The digits and the bars the system keeps moving by
    /// itself (Text(timerInterval:), MovingBar), and every picture in a
    /// timeline takes the widget 50 to 120 ms to make, all of them for
    /// every placed size before the first is shown. With one per minute, as
    /// it was first built, a press on the widget took five seconds to show
    /// for an hour's timer, and three times that for a 90-minute focus
    /// session (measured 2026-12-20).
    func pictureDates(after now: Date) -> [Date] {
        changeDates(after: now, phases: Self.phasesAhead)
    }

    /// How many focus phases a timeline looks ahead.
    static let phasesAhead = 2

    /// How much of a countdown of `duration` ending at `end` has passed at
    /// `date`, 0…1.
    static func elapsed(at date: Date, end: Date, duration: TimeInterval) -> Double {
        guard duration > 0 else { return 1 }
        return max(0, min(1, 1 - end.timeIntervalSince(date) / duration))
    }
}

// MARK: - World Clock

struct WorldClockWidgetData: Codable, Equatable {
    struct City: Codable, Equatable {
        var name: String
        /// IANA time-zone identifier.
        var zone: String
    }

    var cities: [City]

    /// What the tool itself starts with (`WorldClockTool.defaultCities`),
    /// for a widget placed before the app has saved anything.
    static let fallback = WorldClockWidgetData(cities: [
        City(name: "New York", zone: "America/New_York"),
        City(name: "London", zone: "Europe/London"),
        City(name: "Tokyo", zone: "Asia/Tokyo"),
    ])
}

enum WorldClockMath {
    /// How many calendar days `zone` is ahead of `local` at `now`: 1 when it
    /// is already tomorrow there, -1 when it is still yesterday.
    static func dayOffset(of zone: TimeZone, at now: Date, local: TimeZone) -> Int {
        var there = Calendar(identifier: .gregorian)
        there.timeZone = zone
        var here = Calendar(identifier: .gregorian)
        here.timeZone = local
        let thereDay = there.dateComponents([.year, .month, .day], from: now)
        let hereDay = here.dateComponents([.year, .month, .day], from: now)
        // Compare the two wall-calendar dates as if they were in one zone.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        guard let a = utc.date(from: thereDay), let b = utc.date(from: hereDay) else { return 0 }
        return utc.dateComponents([.day], from: b, to: a).day ?? 0
    }

    /// "9:41 PM" (or "21:41", as the locale has it) in `zone`.
    static func time(in zone: TimeZone, at now: Date, locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = zone
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: now)
    }

    /// How far `zone` is from `local`, and on which day: "Same time",
    /// "+9 h", "−5 h", "+5:30", "+14 h, tomorrow", "−8 h, yesterday".
    static func difference(of zone: TimeZone, at now: Date, local: TimeZone) -> String {
        let minutes = (zone.secondsFromGMT(for: now) - local.secondsFromGMT(for: now)) / 60
        var text: String
        if minutes == 0 {
            text = "Same time"
        } else {
            let (hours, rest) = (abs(minutes) / 60, abs(minutes) % 60)
            text = (minutes > 0 ? "+" : "−") + (rest == 0 ? "\(hours) h" : String(format: "%d:%02d", hours, rest))
        }
        let days = dayOffset(of: zone, at: now, local: local)
        if days > 0 { text += ", tomorrow" }
        if days < 0 { text += ", yesterday" }
        return text
    }

    /// `now`, then the start of each of the next `count - 1` minutes: one
    /// picture a minute, which is what keeps a widget's clock right.
    static func minuteDates(from now: Date, count: Int) -> [Date] {
        guard count > 0 else { return [] }
        let nextMinute = Date(timeIntervalSinceReferenceDate:
            (now.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60 + 60)
        return [now] + (0..<(count - 1)).map { nextMinute.addingTimeInterval(TimeInterval($0) * 60) }
    }
}

// MARK: - Currency

/// Everything as text, written the way the Currency tool's menu writes it.
struct CurrencyWidgetData: Codable, Equatable {
    struct Row: Codable, Equatable {
        var code: String
        var name: String
        var figure: String
    }

    var amount: String
    var from: String
    var rows: [Row]
    /// The day the rates are for, "Dec 24"; nil when there are none yet.
    var day: String?

    static let empty = CurrencyWidgetData(amount: "1", from: "USD", rows: [], day: nil)

    /// For the widget gallery: the ECB's rates of December 24, 2026.
    static let sample = CurrencyWidgetData(amount: "1", from: "USD", rows: [
        Row(code: "EUR", name: "Euro", figure: "0.935"),
        Row(code: "JPY", name: "Japanese Yen", figure: "161.95"),
        Row(code: "GBP", name: "British Pound", figure: "0.7828"),
    ], day: "Dec 24")
}

// MARK: - AI Usage

struct AIUsageWidgetData: Codable, Equatable {
    /// One limit of a Claude plan (ClaudePlanLimits.Window).
    struct Limit: Codable, Equatable {
        /// "5-hour", "Weekly", "Spend".
        var name: String
        /// Percent used; past 100 for a spend limit that was exceeded.
        var used: Double
        var resetsAt: Date
        /// "$314.12 of $500.00", for a spend limit that gave its dollars.
        var detail: String?

        func isRunning(at date: Date) -> Bool { resetsAt > date }
        /// 0…1, for a ring or a bar.
        var fraction: Double { max(0, min(1, used / 100)) }
        var percentText: String { "\(Int(max(0, used).rounded()))%" }

        /// "resets 4:30 PM" while it runs, "reset 4:30 PM" once that time
        /// has passed: what has been used since isn't known until Claude
        /// Code replies again.
        func resetText(at now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
            (isRunning(at: now) ? "resets " : "reset ")
                + WidgetClock.moment(resetsAt, from: now, calendar: calendar, locale: locale)
        }
    }

    /// "Today — $0.42" is ("Today", "$0.42"); a row with no dash is all label.
    static func split(_ row: String) -> (label: String, value: String?) {
        guard let dash = row.range(of: " — ") else { return (row, nil) }
        return (String(row[..<dash.lowerBound]), String(row[dash.upperBound...]))
    }

    /// One linked account, as its row in the menu reads.
    struct Account: Codable, Equatable {
        /// `AIProvider.rawValue`.
        var id: String
        /// "Claude Code", "OpenAI".
        var name: String
        /// After the dash in the menu row: "$12.34 this month". Nil while
        /// nothing has been read yet.
        var headline: String?
        /// The short figure: "$12.34".
        var figure: String?
        /// The account's rows in the menu, a few of them.
        var rows: [String] = []
        /// "offline", "key rejected": the last read failed.
        var problem: String?
        var updatedAt: Date?
        var limits: [Limit] = []

        func runningLimits(at date: Date) -> [Limit] { limits.filter { $0.isRunning(at: date) } }

        /// The rows that add something to the figure: not the one that only
        /// repeats it ("This month — $12.34" under "$12.34 this month").
        var detailRows: [String] {
            guard let figure else { return rows }
            return rows.filter { AIUsageWidgetData.split($0).value != figure }
        }

        /// What the headline says besides the figure: "this month" of
        /// "$12.34 this month". The whole headline when it doesn't begin
        /// with the figure; nil when there is nothing more to say.
        var headlineAfterFigure: String? {
            guard let headline else { return nil }
            guard let figure, headline.hasPrefix(figure) else { return headline }
            let rest = headline.dropFirst(figure.count).trimmingCharacters(in: .whitespaces)
            return rest.isEmpty ? nil : rest
        }

        /// What stands beside the account's name in a list at `date`: its
        /// running limits ("5-hour 24% · weekly 41%"), else its headline,
        /// else why there is none.
        func summary(at date: Date) -> String {
            let running = runningLimits(at: date)
            if !running.isEmpty {
                return running.map { "\($0.name.lowercased()) \($0.percentText)" }.joined(separator: " · ")
            }
            if !limits.isEmpty { return "limits reset, waiting for Claude Code" }
            return headline ?? problem ?? "checking…"
        }
    }

    var accounts: [Account]

    static let empty = AIUsageWidgetData(accounts: [])

    /// The account a small widget gives its space to: the first with a plan
    /// limit, else the first with a figure, else the first.
    var featured: Account? {
        accounts.first { !$0.limits.isEmpty } ?? accounts.first { $0.figure != nil } ?? accounts.first
    }

    /// The moments after `now` at which the picture changes by itself: each
    /// limit's reset. Sorted, none twice.
    func changeDates(after now: Date) -> [Date] {
        Array(Set(accounts.flatMap(\.limits).map(\.resetsAt).filter { $0 > now })).sorted()
    }

    /// What the widget gallery shows before anything is linked. Dates hang
    /// off `now` so the picture never looks expired.
    static func sample(now: Date) -> AIUsageWidgetData {
        AIUsageWidgetData(accounts: [
            Account(id: "claudeCode", name: "Claude Code", headline: "5-hour 24% · weekly 41%", figure: "24%",
                    rows: ["Last hour — 1.2M in · 48K out", "Last 7 days — 61M in · 2.1M out"],
                    updatedAt: now.addingTimeInterval(-120),
                    limits: [
                        Limit(name: "5-hour", used: 24, resetsAt: now.addingTimeInterval(2.2 * 3600)),
                        Limit(name: "Weekly", used: 41, resetsAt: now.addingTimeInterval(4.3 * 86_400)),
                    ]),
            Account(id: "openAI", name: "OpenAI", headline: "$12.34 this month", figure: "$12.34",
                    rows: ["Today — $0.42", "This month — $12.34"], updatedAt: now.addingTimeInterval(-300)),
            Account(id: "openRouter", name: "OpenRouter", headline: "$7.90 left", figure: "$7.90",
                    rows: ["Credits left — $7.90"], updatedAt: now.addingTimeInterval(-300)),
        ])
    }
}

// MARK: - System

/// What the app tells the System widget (system.json).
struct SystemWidgetSettings: Codable, Equatable {
    /// System ▸ Show Local IP.
    var showsLocalIP = false
}

/// The System widget reads its own figures (SystemStats) each time it is
/// asked for a timeline; the app has no part in it. Because that happens
/// minutes apart, the CPU figure is the average over the stretch since the
/// widget last looked, not a one-second glance: the first is true for the
/// time the picture stays up, the second only for the second it was taken.
struct SystemWidgetFigures: Equatable {
    /// Share of CPU time spent busy, 0…1.
    var cpu: Double?
    /// Start of the stretch `cpu` is averaged over; nil for a one-second
    /// sample (the first time, after a restart, or `cpuIsNow`).
    var cpuSince: Date?
    /// Measured a moment ago because the refresh button was pressed.
    var cpuIsNow = false
    /// Share of memory in use, 0…1.
    var memory: Double?
    var diskFree: Int64?
    var diskTotal: Int64?
    /// Percent; nil on a Mac with no battery.
    var battery: Int?
    var isCharging = false
    var bootDate: Date?
    // The large size only.
    var memoryUsed: UInt64?
    var memoryTotal: UInt64?
    /// Full-charge capacity as a share of the design capacity, 0…1+.
    var batteryHealth: Double?
    var batteryCycles: Int?
    var localIP: String?
    #if SWIFT_PACKAGE || MAXCANDELA_FANS
    /// From the app; nil when it has never said.
    var fans: FansWidgetData?
    #endif

    /// A line of the large size.
    struct Row: Equatable {
        var symbol: String
        var name: String
        var value: String
    }

    /// The large size's list, under its rings. What can't be read is left
    /// out. Pure, unit-tested.
    func rows(at now: Date) -> [Row] {
        var rows: [Row] = []
        #if SWIFT_PACKAGE || MAXCANDELA_FANS
        if let fans, fans.isCurrent(at: now) {
            if let cpu = fans.cpu {
                var text = FansWidgetData.temperature(cpu)
                if let hottest = fans.hottest { text += ", hottest \(FansWidgetData.temperature(hottest))" }
                rows.append(Row(symbol: "thermometer.medium", name: "CPU Temperature", value: text))
            }
            if let speeds = FansWidgetData.speeds(fans.fans.map(Double.init)) {
                rows.append(Row(symbol: "fan", name: fans.fans.count == 1 ? "Fan" : "Fans", value: speeds))
            }
        }
        #endif
        func bytes(_ count: Int64, _ style: ByteCountFormatter.CountStyle) -> String {
            ByteCountFormatter.string(fromByteCount: count, countStyle: style)
        }
        if let memoryUsed, let memoryTotal {
            rows.append(Row(symbol: "memorychip", name: "Memory",
                            value: "\(bytes(Int64(memoryUsed), .memory)) of \(bytes(Int64(memoryTotal), .memory))"))
        }
        if let diskFree, let diskTotal {
            rows.append(Row(symbol: "internaldrive", name: "Disk",
                            value: "\(bytes(diskFree, .file)) free of \(bytes(diskTotal, .file))"))
        }
        var health: [String] = []
        if let batteryHealth { health.append("\(Int((batteryHealth * 100).rounded()))%") }
        if let batteryCycles { health.append("\(batteryCycles) cycles") }
        if !health.isEmpty {
            rows.append(Row(symbol: "heart", name: "Battery Health", value: health.joined(separator: ", ")))
        }
        if let bootDate {
            rows.append(Row(symbol: "clock", name: "Uptime",
                            value: SystemStats.uptimeText(seconds: now.timeIntervalSince(bootDate))))
        }
        if let localIP { rows.append(Row(symbol: "network", name: "Local IP", value: localIP)) }
        return rows
    }

    /// Share of the disk in use, 0…1.
    var diskUsed: Double? {
        guard let diskFree, let diskTotal, diskTotal > 0 else { return nil }
        return max(0, min(1, 1 - Double(diskFree) / Double(diskTotal)))
    }

    /// "212 GB": free space in decimal gigabytes, as Finder counts them.
    var diskFreeText: String? {
        guard let diskFree else { return nil }
        let gigabytes = Double(diskFree) / 1_000_000_000
        return gigabytes >= 10 ? "\(Int(gigabytes.rounded())) GB" : String(format: "%.1f GB", gigabytes)
    }

    static func percent(_ fraction: Double?) -> String {
        guard let fraction else { return "–" }
        return "\(Int((max(0, min(1, fraction)) * 100).rounded()))%"
    }

    static func sample(now: Date) -> SystemWidgetFigures {
        SystemWidgetFigures(cpu: 0.14, cpuSince: now.addingTimeInterval(-900), memory: 0.61,
                            diskFree: 212_000_000_000, diskTotal: 494_000_000_000, battery: 84,
                            isCharging: false, bootDate: now.addingTimeInterval(-3 * 86_400 - 4 * 3600),
                            memoryUsed: 10_480_000_000, memoryTotal: 17_179_869_184, batteryHealth: 0.91,
                            batteryCycles: 212)
    }
}

enum SystemWidgetMath {
    /// How long a CPU sample taken for the refresh button stands in for the
    /// average: long enough for the picture that follows the press, short
    /// enough that the next quarter-hourly look is an average again.
    static let liveFor: TimeInterval = 20

    /// Pure, unit-tested. A sample from the future (a clock set back) is not
    /// fresh.
    static func isLive(sampledAt: Date, now: Date) -> Bool {
        let age = now.timeIntervalSince(sampledAt)
        return age >= 0 && age <= liveFor
    }

    /// A tick count the widget kept from the last time it looked.
    struct Mark: Equatable {
        var busy: UInt64
        var idle: UInt64
        var at: Date
    }

    /// The CPU share between an earlier mark and now, when the earlier one
    /// can stand as the start of an average: at least half a minute old (or
    /// the figure is a glance), at most six hours (or it says nothing about
    /// now), and from this boot (the counters only grow until a restart).
    static func average(from earlier: Mark?, to now: Mark) -> Double? {
        guard let earlier else { return nil }
        let age = now.at.timeIntervalSince(earlier.at)
        guard age >= 30, age <= 6 * 3600, now.busy >= earlier.busy, now.idle >= earlier.idle else { return nil }
        let busy = now.busy - earlier.busy
        let total = busy + (now.idle - earlier.idle)
        return total > 0 ? Double(busy) / Double(total) : nil
    }
}
