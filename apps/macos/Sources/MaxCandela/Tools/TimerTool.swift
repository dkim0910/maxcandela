import AppKit

/// A countdown timer that shows its remaining time next to the status icon
/// and plays a sound when it ends. No notification permission involved — the
/// menu bar *is* the notification.
final class TimerTool: MenuTool {
    let menuItem = NSMenuItem(title: "Timer", action: nil, keyEquivalent: "")
    var onStatusChange: (() -> Void)?

    private let submenu = NSMenu()
    private let cancelItem = NSMenuItem(title: "Cancel Timer", action: nil, keyEquivalent: "")
    private var endDate: Date?
    private var ticker: Timer?
    /// Shown briefly after the timer ends.
    private var finishedUntil: Date?

    /// The same list the Timer & Focus widget offers (WidgetPresets;
    /// WidgetTests checks the two against each other).
    static let presets = [5, 10, 15, 25, 45, 60]

    /// A countdown is running.
    var isRunning: Bool { endDate != nil }

    init() {
        menuItem.submenu = submenu
        menuItem.symbol("timer")
        build()
    }

    /// Pure, unit-tested. "24:59", "1:05:00"; never negative.
    static func format(remaining: TimeInterval) -> String {
        let total = max(0, Int(remaining.rounded(.up)))
        let (h, m, s) = (total / 3600, (total % 3600) / 60, total % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    var statusText: String? {
        if let endDate { return Self.format(remaining: endDate.timeIntervalSinceNow) }
        if let finishedUntil, Date() < finishedUntil { return "Time’s up" }
        return nil
    }

    func menuWillOpen() { updateTitle() }
    func tick() { updateTitle() }
    func shutdown() { ticker?.invalidate() }

    private func build() {
        // Always there, grey with nothing to cancel: a row that came and went
        // would move the others under the pointer that just started a timer.
        submenu.autoenablesItems = false
        cancelItem.target = self
        cancelItem.action = #selector(cancel)
        submenu.addItem(cancelItem.stayingOpen())
        submenu.addItem(.separator())
        for minutes in Self.presets {
            let item = NSMenuItem(title: "\(minutes) Minutes", action: #selector(start(_:)), keyEquivalent: "")
            item.target = self
            item.tag = minutes
            submenu.addItem(item.stayingOpen())
        }
        updateTitle()
    }

    private func updateTitle() {
        cancelItem.isEnabled = isRunning
        if let endDate {
            menuItem.title = "Timer — \(Self.format(remaining: endDate.timeIntervalSinceNow))"
            menuItem.state = .on
        } else {
            menuItem.title = "Timer"
            menuItem.state = .off
        }
    }

    @objc private func start(_ sender: NSMenuItem) { start(minutes: sender.tag) }

    /// The menu's rows and the widget's buttons. Replaces a running timer.
    func start(minutes: Int) {
        guard minutes > 0 else { return }
        let duration = TimeInterval(minutes * 60)
        let end = Date().addingTimeInterval(duration)
        endDate = end
        // The widget counts down by itself from here, and knows when the
        // timer ends: only a start and a cancel are news to it.
        WidgetFeed.shared.setTimer(.init(endsAt: end, duration: duration))
        finishedUntil = nil
        startTicker()
        updateTitle()
        onStatusChange?()
    }

    @objc private func cancel() { cancelTimer() }

    func cancelTimer() {
        endDate = nil
        WidgetFeed.shared.setTimer(nil)
        ticker?.invalidate()
        ticker = nil
        updateTitle()
        onStatusChange?()
    }

    private func startTicker() {
        ticker?.invalidate()
        // .common so the countdown keeps moving while a menu is open.
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.second()
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private func second() {
        if let endDate, endDate.timeIntervalSinceNow <= 0 {
            self.endDate = nil
            finishedUntil = Date().addingTimeInterval(15)
            NSSound(named: "Glass")?.play()
            updateTitle()
        } else if endDate == nil, finishedUntil.map({ Date() >= $0 }) ?? true {
            // "Time's up" has been shown long enough; nothing left to count.
            finishedUntil = nil
            ticker?.invalidate()
            ticker = nil
        }
        onStatusChange?()
    }
}
