import Foundation

// A press on a widget: what the app and its widgets say to each other. The
// Switches tiles, the Timer & Focus buttons and AI Usage's refresh all go
// this way.
//
// A widget's button runs in the widget extension's process (Apple, "Adding
// interactivity to widgets and Live Activities", read 2026-12-20: "By
// default, the system runs the app intent in the same process as the widget
// extension"), and what a button changes lives in the app: the power
// assertion, the gamma table, the timer. So the widget asks, and the app
// answers:
//
//   widget → app   a distributed notification named
//                  `WidgetCommand.notificationName`, its object the command
//                  as text ("keepAwake|on|<id>", "timer|start-15|<id>"). A
//                  sandboxed process may post one as long as it carries no
//                  userInfo dictionary.
//   app → widget   switches.json in the group container: the command's id
//                  goes into `received` the moment it arrives (so the widget
//                  knows the app is running) and into `answered` once it is
//                  done — after the app has written whatever the press
//                  changed (timer.json, ai-usage.json), because the system
//                  draws the widget again as soon as the widget stops
//                  waiting. Both keep the last few ids, not one: presses
//                  made in quick succession are in the air together, and
//                  each waits for its own.
//
// Foundation only, like everything in WidgetShared/.

/// One switch. The raw value is in the file and in the command: never rename
/// one. The order here is the order of the tiles; the small size shows the
/// first four.
enum WidgetSwitch: String, Codable, CaseIterable {
    case boost, keepAwake, extraDim, desktopIcons, dimWindows, extraDock

    /// On a tile: short enough for two lines in a 68 pt square.
    var title: String {
        switch self {
        case .boost: return "Boost"
        case .keepAwake: return "Keep Awake"
        case .extraDim: return "Extra Dim"
        case .desktopIcons: return "Hide Icons"
        case .dimWindows: return "Dim Windows"
        case .extraDock: return "Extra Dock"
        }
    }

    /// The SF Symbol of the tool's row in the menu, filled while on where a
    /// filled one exists.
    func symbol(on: Bool) -> String {
        switch self {
        case .boost: return on ? "sun.max.fill" : "sun.max"
        case .keepAwake: return on ? "cup.and.saucer.fill" : "cup.and.saucer"
        case .extraDim: return on ? "moon.fill" : "moon"
        case .desktopIcons: return on ? "eye.slash.fill" : "eye.slash"
        case .dimWindows: return "square.filled.on.square"
        case .extraDock: return on ? "dock.rectangle" : "dock.rectangle"
        }
    }
}

/// What the Switches widget is handed.
struct SwitchesWidgetData: Codable, Equatable {
    struct Item: Codable, Equatable {
        /// `WidgetSwitch.rawValue`.
        var id: String
        var isOn: Bool
        /// Needs Pro, and Pro is not there: a click brings up the app's offer.
        var locked = false
        /// In place of "On" / "Off": "50%", "Paused", "until 4:30 PM". A
        /// clock time, never "in 2 h": the picture stays up.
        var note: String?

        var control: WidgetSwitch? { WidgetSwitch(rawValue: id) }
    }

    /// A new value with each launch of the app; nil once it has quit, when
    /// nothing is on any more.
    var session: String?
    var items: [Item]
    /// The ids of the last presses, from any widget, that have reached the
    /// app, newest last,
    var received: [String] = []
    /// and of those it has dealt with. Several, because a widget only stops
    /// waiting when it finds its own: with one id here, three quick clicks
    /// overwrote each other's, two of them waited out the whole time allowed
    /// (9.5 s, 2026-12-20), and the system holds a widget's picture back
    /// for as long as a press on it is unanswered.
    var answered: [String] = []

    /// How many ids are kept.
    static let remembered = 12

    /// `ids` with `id` added, and the oldest dropped.
    static func noting(_ id: String, in ids: [String]) -> [String] {
        Array((ids.filter { $0 != id } + [id]).suffix(remembered))
    }

    var isRunning: Bool { session != nil }

    /// What the widget draws, without the bookkeeping: two values that are
    /// equal here look the same, and need no new picture.
    var shown: SwitchesWidgetData {
        SwitchesWidgetData(session: isRunning ? "" : nil, items: items)
    }

    /// The tiles in the widget's order, with those this build doesn't know
    /// left out.
    var tiles: [(item: Item, control: WidgetSwitch)] {
        items.compactMap { item in item.control.map { (item, $0) } }
    }

    /// After the app has quit: the same switches, all off. `last` is what
    /// the widget showed; nil gives every switch there is.
    static func notRunning(after last: SwitchesWidgetData?) -> SwitchesWidgetData {
        let ids = last?.items.map(\.id) ?? WidgetSwitch.allCases.map(\.rawValue)
        return SwitchesWidgetData(session: nil, items: ids.map { Item(id: $0, isOn: false) })
    }

    /// The gallery's picture.
    static let sample = SwitchesWidgetData(session: "sample", items: [
        Item(id: WidgetSwitch.boost.rawValue, isOn: true),
        Item(id: WidgetSwitch.keepAwake.rawValue, isOn: true),
        Item(id: WidgetSwitch.extraDim.rawValue, isOn: false),
        Item(id: WidgetSwitch.desktopIcons.rawValue, isOn: false),
        Item(id: WidgetSwitch.dimWindows.rawValue, isOn: false),
        Item(id: WidgetSwitch.extraDock.rawValue, isOn: true),
    ])
}

/// What a press asks for. The text forms travel in every press, between
/// two processes that may be of different builds for a moment: never change
/// one.
enum WidgetAction: Equatable {
    case setSwitch(WidgetSwitch, on: Bool)
    case startTimer(minutes: Int)
    case cancelTimer
    /// An index into `WidgetPresets.focusCycles`.
    case startFocus(cycle: Int)
    case pauseFocus, resumeFocus, skipFocus, stopFocus
    /// Read every linked AI account again, now.
    case refreshUsage
    #if SWIFT_PACKAGE || MAXCANDELA_FANS
    /// The least the fans run at, 0…100; 0 leaves them to macOS.
    case setFans(percent: Int)
    /// Read the fans and the CPU temperature again, now.
    case refreshFans
    #endif

    /// "keepAwake|on", "timer|start-15", "focus|pause", "usage|refresh",
    /// "fans|set-50".
    var text: String {
        switch self {
        case .setSwitch(let control, let on): return "\(control.rawValue)|\(on ? "on" : "off")"
        case .startTimer(let minutes): return "timer|start-\(minutes)"
        case .cancelTimer: return "timer|cancel"
        case .startFocus(let cycle): return "focus|start-\(cycle)"
        case .pauseFocus: return "focus|pause"
        case .resumeFocus: return "focus|resume"
        case .skipFocus: return "focus|skip"
        case .stopFocus: return "focus|stop"
        case .refreshUsage: return "usage|refresh"
        #if SWIFT_PACKAGE || MAXCANDELA_FANS
        case .setFans(let percent): return "fans|set-\(percent)"
        case .refreshFans: return "fans|refresh"
        #endif
        }
    }

    /// Nil for anything that is not exactly an action. Pure, unit-tested.
    init?(text: String) {
        let parts = text.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 else { return nil }
        /// "start-15" → 15, within `range`; digits only, so "start-+5" is nothing.
        func count(_ prefix: String = "start-", in range: ClosedRange<Int>) -> Int? {
            guard parts[1].hasPrefix(prefix) else { return nil }
            let digits = parts[1].dropFirst(prefix.count)
            guard (1...3).contains(digits.count), digits.allSatisfy({ $0.isASCII && $0.isNumber }),
                  let value = Int(digits), range.contains(value) else { return nil }
            return value
        }
        if let control = WidgetSwitch(rawValue: parts[0]) {
            guard parts[1] == "on" || parts[1] == "off" else { return nil }
            self = .setSwitch(control, on: parts[1] == "on")
            return
        }
        switch (parts[0], parts[1]) {
        case ("timer", "cancel"): self = .cancelTimer
        case ("timer", _):
            guard let minutes = count(in: 1...600) else { return nil }
            self = .startTimer(minutes: minutes)
        case ("focus", "pause"): self = .pauseFocus
        case ("focus", "resume"): self = .resumeFocus
        case ("focus", "skip"): self = .skipFocus
        case ("focus", "stop"): self = .stopFocus
        case ("focus", _):
            guard let cycle = count(in: 0...9) else { return nil }
            self = .startFocus(cycle: cycle)
        case ("usage", "refresh"): self = .refreshUsage
        #if SWIFT_PACKAGE || MAXCANDELA_FANS
        case ("fans", "refresh"): self = .refreshFans
        case ("fans", _):
            guard let percent = count("set-", in: 0...100) else { return nil }
            self = .setFans(percent: percent)
        #endif
        default: return nil
        }
    }
}

/// A press, on its way to the app.
struct WidgetCommand: Equatable {
    var action: WidgetAction
    /// Made up by the widget for each press; the app repeats it in
    /// `SwitchesWidgetData.received` and `.answered`, which is how the
    /// widget knows the press has been dealt with before it draws itself
    /// again.
    var id: String

    init(action: WidgetAction, id: String) {
        self.action = action
        self.id = id
    }

    /// "keepAwake|on|4F1C…".
    var text: String { "\(action.text)|\(id)" }

    /// Nil for anything that is not exactly a command: any process on the
    /// Mac can post a notification under our name. Pure, unit-tested.
    init?(text: String) {
        guard let cut = text.lastIndex(of: "|") else { return nil }
        let id = text[text.index(after: cut)...]
        guard (1...64).contains(id.count),
              id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }),
              let action = WidgetAction(text: String(text[..<cut])) else { return nil }
        self.init(action: action, id: String(id))
    }

    /// The notification's name for the app whose group is `group`: its
    /// bundle ID and ".widget.press". A test copy has its own group
    /// (`WidgetShare.group(forBundleID:)`), so its widgets never press the
    /// real app's buttons.
    static func notificationName(group: String) -> String {
        let id = group.hasPrefix(WidgetShare.teamPrefix) ? String(group.dropFirst(WidgetShare.teamPrefix.count)) : group
        return id + ".widget.press"
    }
}

/// What the Timer & Focus widget offers to start: the lists of the Timer and
/// Focus menus (WidgetTests checks them against the tools').
enum WidgetPresets {
    static let timerMinutes = [5, 10, 15, 25, 45, 60]
    /// The three the small size has room for, beside one focus button.
    static let quickTimerMinutes = [5, 15, 25]

    struct FocusCycle: Equatable {
        let work: Int
        let rest: Int
    }
    static let focusCycles = [FocusCycle(work: 25, rest: 5), FocusCycle(work: 50, rest: 10),
                              FocusCycle(work: 90, rest: 20)]
}

/// Extra Dim is a slider. As a switch it goes between off and the level it
/// had last. Levels are the gamma scale: 1.0 is off, lower is dimmer.
enum ExtraDimSwitch {
    /// Half-way along the menu's slider, for a Mac that has never dimmed.
    static let firstLevel = 0.6

    static func isOn(_ level: Double) -> Bool { level < 0.995 }

    /// Where switching on goes: the level remembered from the last time it
    /// was switched off, if that dims at all. Pure, unit-tested.
    static func levelWhenOn(remembered: Double?) -> Double {
        guard let remembered, isOn(remembered), remembered > 0 else { return firstLevel }
        return remembered
    }
}
