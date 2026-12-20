import AppIntents
import SwiftUI
import WidgetKit

/// Timer & Focus: the running countdowns, with their buttons — cancel,
/// pause, skip, stop — and, when nothing runs, buttons that start one
/// (a press goes to the app: WidgetPress.swift). The system keeps a counting-down
/// text and a filling bar moving by themselves, without asking the widget
/// again, and the moments at which the picture changes (a timer ending, a
/// focus phase giving way to a break) are in the timeline ahead of time
/// (TimerWidgetData). So this stays right between the few reloads a day a
/// widget gets, and the app only speaks up when the user changes something.
///
/// **Keep the timeline short.** Each picture in it takes 50 to 120 ms to
/// make (SwiftUI archiving the view; the profile shows nothing of ours),
/// the system makes them for every placed size before it shows the first,
/// and a press waits behind that. The bars were first drawn here with a
/// picture per minute: an hour's timer was 63 pictures, and Start and
/// Cancel took five seconds to show. Now they move by themselves
/// (MovingBar) and a timeline is three to five pictures.
struct TimerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.Kind.timer.rawValue, provider: TimerProvider()) { entry in
            TimerWidgetView(entry: entry).maxCandelaWidget(.timer)
        }
        .configurationDisplayName("Timer & Focus")
        .description("Start, pause and stop MaxCandela's timer and focus sessions, and watch them count down.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct TimerEntry: TimelineEntry {
    let date: Date
    let state: TimerWidgetState
}

struct TimerProvider: TimelineProvider {
    private func saved() -> TimerWidgetData {
        WidgetShare.read(TimerWidgetData.self, kind: .timer, in: WidgetShare.folder) ?? .idle
    }

    private static func sample(now: Date) -> TimerWidgetData {
        TimerWidgetData(
            timer: .init(endsAt: now.addingTimeInterval(8 * 60 + 20), duration: 10 * 60),
            focus: .init(phase: .work, completedWork: 1, endsAt: now.addingTimeInterval(18 * 60 + 5),
                         pausedRemaining: nil, workSeconds: 25 * 60, breakSeconds: 5 * 60,
                         longBreakSeconds: 15 * 60))
    }

    func placeholder(in context: Context) -> TimerEntry {
        let now = Date()
        return TimerEntry(date: now, state: Self.sample(now: now).state(at: now))
    }

    func getSnapshot(in context: Context, completion: @escaping (TimerEntry) -> Void) {
        let now = Date()
        let state = saved().state(at: now)
        // The widget gallery gets a running picture when nothing is.
        completion(TimerEntry(date: now, state: context.isPreview && state.isIdle
                              ? Self.sample(now: now).state(at: now) : state))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TimerEntry>) -> Void) {
        let now = Date()
        let data = saved()
        let pictures = data.pictureDates(after: now)
        let entries = ([now] + pictures).map { TimerEntry(date: $0, state: data.state(at: $0)) }
        // With pictures ahead: ask again after the last of them. With none
        // (nothing running, or a paused session): the app says when that
        // changes, and an hourly look is the net under it.
        completion(Timeline(entries: entries,
                            policy: pictures.isEmpty ? .after(now.addingTimeInterval(3600)) : .atEnd))
    }
}

struct TimerWidgetView: View {
    let entry: TimerEntry
    @Environment(\.widgetFamily) private var family

    private var state: TimerWidgetState { entry.state }
    private enum Part { case timer, focus }

    /// What one countdown shows.
    private struct Reading {
        /// Counting down to this,
        var end: Date?
        /// or stopped with this much left,
        var frozen: TimeInterval?
        /// or over: "Time's up".
        var title: String?
        /// when it started counting,
        var start: Date?
        /// How far through; nil when there is nothing to be through.
        var fraction: Double?
        /// "ends", "break at", "Paused",
        var label: String
        /// and the clock time that goes with it.
        var moment: String?

        var note: String { [label, moment].compactMap { $0 }.joined(separator: " ") }
    }

    private var timerRuns: Bool {
        if case .running = state.timer { return true }
        return false
    }

    /// When the timer ended, for the five minutes the widget says so.
    private var timerEnded: Date? {
        if case .finished(let at) = state.timer { return at }
        return nil
    }

    /// Every state has its buttons: what is running can be stopped here, and
    /// what is not can be started. In the medium size the timer has the left
    /// half and the focus session the right, each on its own.
    var body: some View {
        if family == .systemSmall {
            if state.focus == nil {
                if timerRuns { running(.timer) } else { starter }
            } else if state.timer == .idle {
                running(.focus)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    compact(.timer)
                    compact(.focus)
                }
            }
        } else {
            HStack(alignment: .top, spacing: 16) {
                if timerRuns { running(.timer) } else { timerStarter }
                if state.focus != nil { running(.focus) } else { focusStarter }
            }
        }
    }

    private func reading(_ part: Part) -> Reading? {
        let now = entry.date
        switch part {
        case .timer:
            switch state.timer {
            case .running(let endsAt, let duration):
                return Reading(end: endsAt, start: endsAt.addingTimeInterval(-duration),
                               fraction: TimerWidgetData.elapsed(at: now, end: endsAt, duration: duration),
                               label: "ends", moment: WidgetClock.moment(endsAt, from: now))
            case .finished(let at):
                return Reading(title: "Time’s up", label: "ended", moment: WidgetClock.moment(at, from: now))
            case .idle:
                return nil
            }
        case .focus:
            guard let focus = state.focus else { return nil }
            let length = focus.duration(of: focus.phase)
            if let endsAt = focus.endsAt {
                return Reading(end: endsAt, start: endsAt.addingTimeInterval(-length),
                               fraction: TimerWidgetData.elapsed(at: now, end: endsAt, duration: length),
                               label: focus.phase == .work ? "break at" : "focus at",
                               moment: WidgetClock.moment(endsAt, from: now))
            }
            let left = focus.pausedRemaining ?? 0
            return Reading(frozen: left, fraction: length > 0 ? max(0, min(1, 1 - left / length)) : 0,
                           label: "Paused")
        }
    }

    // MARK: Running

    /// One countdown with room to itself: the time left, its bar, when it
    /// ends, and its buttons across the bottom.
    private func running(_ part: Part) -> some View {
        let reading = reading(part)
        return VStack(alignment: .leading, spacing: 0) {
            header(part)
            Gap()
            if let reading {
                face(reading, size: 42)
                Gap(min: 2)
                bar(reading, height: 7)
                Text(reading.note).font(.footnote).foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.8).padding(.top, 5).rigid()
            }
            controls(part).frame(height: 26).padding(.top, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Both countdowns in the small size: the time left with its buttons
    /// beside it, and the bar.
    private func compact(_ part: Part) -> some View {
        let reading = reading(part)
        return VStack(alignment: .leading, spacing: 0) {
            header(part)
            Gap()
            if let reading {
                HStack(spacing: 5) {
                    face(reading, size: 28).frame(maxWidth: .infinity, alignment: .leading)
                    switch part {
                    case .timer:
                        if timerRuns {
                            RoundButton(symbol: "xmark", label: "Cancel Timer", intent: WidgetPressIntent(.cancelTimer))
                        }
                    case .focus:
                        pauseButton(round: true)
                        RoundButton(symbol: "stop.fill", label: "Stop", intent: WidgetPressIntent(.stopFocus))
                    }
                }
                Gap(min: 2)
                bar(reading, height: 5)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func controls(_ part: Part) -> some View {
        switch part {
        case .timer:
            WidgetButton(intent: WidgetPressIntent(.cancelTimer)) {
                Text("Cancel").font(.caption.weight(.semibold))
            }
        case .focus:
            HStack(spacing: 5) {
                pauseButton(round: false)
                iconButton("forward.end.fill", state.focus?.phase == .work ? "Skip to Break" : "Skip to Focus", .skipFocus)
                iconButton("stop.fill", "Stop", .stopFocus)
            }
        }
    }

    /// Pause while running, resume while paused: named, not a flip, so a
    /// press that arrives twice does one thing.
    @ViewBuilder
    private func pauseButton(round: Bool) -> some View {
        let paused = state.focus?.isPaused == true
        let symbol = paused ? "play.fill" : "pause.fill"
        let label = paused ? "Resume" : "Pause"
        let action: WidgetAction = paused ? .resumeFocus : .pauseFocus
        if round {
            RoundButton(symbol: symbol, label: label, intent: WidgetPressIntent(action))
        } else {
            iconButton(symbol, label, action)
        }
    }

    private func iconButton(_ symbol: String, _ label: String, _ action: WidgetAction) -> some View {
        WidgetButton(intent: WidgetPressIntent(action)) {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold))
        }
        .accessibilityLabel(Text(label))
    }

    // MARK: Nothing running

    /// The small size with nothing running: three timers and a focus
    /// session, one press each.
    private var starter: some View {
        let minutes = WidgetPresets.quickTimerMinutes
        return VStack(alignment: .leading, spacing: 8) {
            timerHeader(idle: "Timer & Focus")
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    minutesButton(minutes[0])
                    minutesButton(minutes[1])
                }
                HStack(spacing: 6) {
                    minutesButton(minutes[2])
                    WidgetButton(intent: WidgetPressIntent(.startFocus(cycle: 0))) {
                        VStack(spacing: 1) {
                            Text("Focus").font(.system(size: 14, weight: .semibold, design: .rounded))
                            Text(cycleText(WidgetPresets.focusCycles[0])).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The timer's half of the medium size: the menu's six lengths.
    private var timerStarter: some View {
        let minutes = WidgetPresets.timerMinutes
        let rows = stride(from: 0, to: minutes.count, by: 3).map { Array(minutes[$0..<min($0 + 3, minutes.count)]) }
        return VStack(alignment: .leading, spacing: 8) {
            timerHeader(idle: "Timer")
            VStack(spacing: 6) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 6) {
                        ForEach(row, id: \.self) { minutesButton($0) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The focus half of the medium size: the menu's three rhythms.
    private var focusStarter: some View {
        VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(symbol: "brain.head.profile", title: "Focus")
            VStack(spacing: 6) {
                ForEach(Array(WidgetPresets.focusCycles.enumerated()), id: \.offset) { index, cycle in
                    WidgetButton(intent: WidgetPressIntent(.startFocus(cycle: index))) {
                        HStack(spacing: 4) {
                            Text("\(cycle.work) min").font(.system(size: 14, weight: .semibold, design: .rounded))
                            Text("· \(cycle.rest) break").font(.caption).foregroundStyle(.secondary)
                        }
                        .lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func minutesButton(_ minutes: Int) -> some View {
        WidgetButton(intent: WidgetPressIntent(.startTimer(minutes: minutes))) {
            VStack(spacing: -1) {
                Text("\(minutes)").font(.system(size: 19, weight: .semibold, design: .rounded)).monospacedDigit()
                Text("min").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .accessibilityLabel(Text("Start a \(minutes)-minute timer"))
    }

    /// "25 / 5 min".
    private func cycleText(_ cycle: WidgetPresets.FocusCycle) -> String {
        "\(cycle.work) / \(cycle.rest) min"
    }

    /// Over the start buttons: what this is, or, for five minutes after a
    /// timer ran out, that it did and when.
    @ViewBuilder
    private func timerHeader(idle: String) -> some View {
        if let ended = timerEnded {
            HStack(spacing: 5) {
                Image(systemName: "bell.fill")
                Text("Time’s up · \(WidgetClock.moment(ended, from: entry.date))").lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(WidgetTint.accent)
        } else {
            WidgetHeader(symbol: "timer", title: idle)
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private func header(_ part: Part) -> some View {
        switch part {
        case .timer: WidgetHeader(symbol: "timer", title: "Timer")
        case .focus: WidgetHeader(symbol: "brain.head.profile", title: state.focus?.title ?? "Focus")
        }
    }

    /// The large line. A running countdown is drawn and kept moving by the
    /// system: no reload per second.
    @ViewBuilder
    private func face(_ reading: Reading, size: CGFloat) -> some View {
        if let end = reading.end {
            Text(timerInterval: min(entry.date, end)...end, countsDown: true)
                .font(.system(size: size, weight: .semibold, design: .rounded))
                .monospacedDigit().multilineTextAlignment(.leading)
                .minimumScaleFactor(0.4).lineLimit(1)
        } else if let left = reading.frozen {
            Text(WidgetClock.countdown(left))
                .font(.system(size: size, weight: .semibold, design: .rounded))
                .monospacedDigit().foregroundStyle(.secondary).minimumScaleFactor(0.4).lineLimit(1)
        } else if let title = reading.title {
            Text(title).font(.system(size: size * 0.62, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.6).lineLimit(1)
        }
    }

    /// A running countdown's bar fills by itself; a paused one stands still.
    @ViewBuilder
    private func bar(_ reading: Reading, height: CGFloat) -> some View {
        if let start = reading.start, let end = reading.end, start < end, !WidgetDrawing.offScreen {
            MovingBar(from: start, to: end, height: height)
        } else if let fraction = reading.fraction {
            Bar(fraction: fraction, color: reading.end == nil ? .secondary : WidgetTint.accent, height: height)
        }
    }
}
