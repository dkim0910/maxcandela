import Foundation
import WidgetKit

/// The app's side of its widgets (WidgetExtension/): saves what they show
/// into the app group's container (WidgetShare) and tells WidgetKit when a
/// picture is out of date.
///
/// What each is fed from here:
///  - Timer & Focus: the running countdowns, from TimerTool and FocusTool;
///  - World Clock: the chosen cities, from WorldClockTool;
///  - Currency: the chosen amount in the chosen currencies, from CurrencyTool;
///  - AI Usage: the linked accounts' figures, from AIUsageTool;
///  - System reads its own figures and is only told whether to leave out the
///    local IP; in a repo build also the fans (`setFans`), which have a
///    widget of their own too.
///
/// Rules:
///  - Inert unless this build carries the widget extension. `swift run` and
///    the CLI bundle don't, so they write nothing and never touch the group
///    container (which an unentitled process may not open anyway).
///  - A file is rewritten only when its content changed, and a reload is
///    asked for only then. Reloads are rationed by the system (40 to 70 a
///    day for a widget that is looked at often), so things that move by
///    themselves are not news: a countdown ticking, a focus phase turning
///    over on schedule. The widget already has those in its timeline.
///  - At quit the countdowns are cleared: they live in this process, and a
///    widget left counting down for an app that is gone would never stop.
///    AI figures stay, with their age.
///
/// Main thread only, like the tools that call it.
final class WidgetFeed {
    static let shared: WidgetFeed = {
        let plugIn = Bundle.main.builtInPlugInsURL?
            .appendingPathComponent(WidgetShare.extensionName + ".appex")
        let hasExtension = plugIn.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        var folder = hasExtension ? WidgetShare.folder : nil
        #if DEBUG
        // MAXCANDELA_WIDGET_DIR=<folder> makes a bare `swift run` write the
        // widgets' files there, so what the app would hand them can be read
        // without an Xcode build.
        if let path = ProcessInfo.processInfo.environment["MAXCANDELA_WIDGET_DIR"], !path.isEmpty {
            folder = URL(fileURLWithPath: path, isDirectory: true)
        }
        #endif
        var commandName = hasExtension ? WidgetCommand.notificationName(group: WidgetShare.appGroup) : nil
        #if DEBUG
        // A stand-in folder (MAXCANDELA_WIDGET_DIR) has no widget to press
        // anything: a name of its own, so a script can, and so a debug run
        // never answers the real app's widgets.
        if !hasExtension, folder != nil { commandName = WidgetCommand.notificationName(group: "com.maxcandela.MaxCandela.dev") }
        #endif
        let feed = WidgetFeed(folder: folder, hasExtension: hasExtension, commandName: commandName)
        #if DEBUG
        // MAXCANDELA_WIDGET_SAMPLE=1 fills the AI Usage widget with the
        // gallery's sample accounts, for a picture of it without linking
        // real ones. The tool's own figures are then kept out.
        if ProcessInfo.processInfo.environment["MAXCANDELA_WIDGET_SAMPLE"] == "1" {
            feed.showSample()
            // Its 5-hour window is over two and a bit hours after it was
            // made: renew it while the copy runs.
            let renew = Timer(timeInterval: 30 * 60, repeats: true) { _ in feed.showSample() }
            RunLoop.main.add(renew, forMode: .common)
        }
        #endif
        return feed
    }()

    #if DEBUG
    private func showSample() {
        showsSample = true
        publish(AIUsageWidgetData.sample(now: Date()), kind: .aiUsage, urgent: true)
    }

    /// The widget's refresh button while the sample is up: the same sample,
    /// as of now, so a press on a test copy visibly does something.
    @discardableResult
    func renewSample() -> Bool {
        guard showsSample else { return false }
        showSample()
        return true
    }
    #endif

    /// Where the files go; nil when there is nothing to feed.
    private let folder: URL?
    /// False when the folder is a stand-in (DEBUG, tests) and no extension
    /// exists: files are written, WidgetKit is never asked anything.
    private let hasExtension: Bool

    private var written: [WidgetShare.Kind: Data] = [:]
    private var failedToSave: Set<WidgetShare.Kind> = []
    private var lastReload: [WidgetShare.Kind: Date] = [:]
    private var pendingReload: [WidgetShare.Kind: Timer] = [:]
    /// How many reloads each widget has been asked for by this run.
    private(set) var reloads: [WidgetShare.Kind: Int] = [:]
    private var timerData = TimerWidgetData.idle
    private var switches: SwitchesWidgetData?
    private var placementTimer: Timer?
    #if SWIFT_PACKAGE
    private var fansGiven = false
    #endif
    #if DEBUG
    private var showsSample = false
    #endif

    /// The kinds of widget the user has placed, as WidgetKit last said.
    private(set) var placed: Set<WidgetShare.Kind> = []
    private var placementObservers: [() -> Void] = []

    /// `block` runs whenever `placed` changes. AI Usage and Currency keep
    /// their figures fresh without the menu being opened only while their
    /// widget is placed.
    func observePlacement(_ block: @escaping () -> Void) { placementObservers.append(block) }

    var isActive: Bool { folder != nil }
    /// Whether this build carries the widget extension, i.e. whether there
    /// are widgets for the user to add (`WidgetHelp`).
    var hasWidgets: Bool { hasExtension }

    /// The distributed notification a press on a widget arrives as
    /// (`WidgetSwitchBoard` listens); nil when there is no widget.
    let commandName: String?

    /// How soon after a reload the next one for the same widget may follow,
    /// unless the user just did something (`urgent`). AI figures can change
    /// every minute while Claude Code is working; asking that often would
    /// spend the day's reloads by lunch.
    private static let quietGap: TimeInterval = 15 * 60

    /// The app uses `shared`. A nil folder makes the feed inert.
    init(folder: URL?, hasExtension: Bool, commandName: String? = nil) {
        self.folder = folder
        self.hasExtension = hasExtension
        self.commandName = commandName
        guard folder != nil else { return }

        // Whatever the last run left behind — after a crash, a countdown
        // that no longer exists.
        publish(timerData, kind: .timer, urgent: true)

        guard hasExtension else { return }
        checkPlacement()
        // .common, so it also runs while a menu is open.
        let timer = Timer(timeInterval: 5 * 60, repeats: true) { [weak self] _ in self?.checkPlacement() }
        timer.tolerance = 60
        RunLoop.main.add(timer, forMode: .common)
        placementTimer = timer
    }

    // MARK: What the tools hand over

    /// The one-shot Timer: started (a countdown) or cancelled (nil). A timer
    /// that simply runs out is not reported: the widget knows when it ends.
    func setTimer(_ countdown: TimerWidgetData.Countdown?) {
        guard timerData.timer != countdown else { return }
        timerData.timer = countdown
        publish(timerData, kind: .timer, urgent: true)
    }

    /// The Focus session after anything happened to it, or nil when stopped.
    func setFocus(_ focus: TimerWidgetData.Focus?) {
        guard Self.isNews(focus, shown: timerData.focus, now: Date()) else { return }
        timerData.focus = focus
        publish(timerData, kind: .timer, urgent: true)
    }

    /// Pure, unit-tested. False when the widget's own projection of what it
    /// was last given already shows `focus`: a phase that ended on schedule.
    static func isNews(_ focus: TimerWidgetData.Focus?, shown: TimerWidgetData.Focus?, now: Date) -> Bool {
        guard let focus, let shown else { return focus != shown }
        return !shown.projected(at: now).matches(focus)
    }

    func setCities(_ cities: [WorldClockWidgetData.City]) {
        publish(WorldClockWidgetData(cities: cities), kind: .worldClock, urgent: true)
    }

    /// New once a working day, or when the user chose something else.
    func setCurrency(_ data: CurrencyWidgetData) {
        publish(data, kind: .currency, urgent: true)
    }

    /// The Switches widget's tiles, and the answer to its last press. The
    /// file is written whenever anything changed; a new picture is asked for
    /// only when the tiles did. An answer that changed nothing (a locked
    /// switch) needs none, and after a press the system draws the widget
    /// again by itself.
    func setSwitches(_ data: SwitchesWidgetData) {
        let changed = data.shown != switches?.shown
        switches = data
        // One file, two widgets: Switches, and its icons-only version.
        if publish(data, kind: .switches, urgent: true, reloads: changed), changed {
            reload(.switchIcons, urgent: true)
        }
    }

    /// The one thing the System widget can't see for itself.
    func setSystem(_ settings: SystemWidgetSettings) {
        publish(settings, kind: .system, urgent: true)
    }

    #if SWIFT_PACKAGE
    /// The fans and the CPU temperature, for the Fans widget and the large
    /// System widget. `redraw` when a setting changed or a widget asked; the
    /// minute's reading only goes into the file.
    func setFans(_ data: FansWidgetData, redraw: Bool) {
        fansGiven = true
        if publish(data, kind: .fans, urgent: true, reloads: redraw), redraw, placed.contains(.system) {
            reload(.system, urgent: true)
        }
    }
    #endif

    /// `urgent` when the user just linked or unlinked something; a figure
    /// that merely moved waits its turn (`quietGap`).
    func setAIUsage(_ data: AIUsageWidgetData, urgent: Bool) {
        #if DEBUG
        if showsSample { return }
        #endif
        publish(data, kind: .aiUsage, urgent: urgent)
    }

    /// What the AI Usage widget was last given, by this run or an earlier
    /// one: an account not read yet in this run keeps its place and figures.
    var savedAIUsage: AIUsageWidgetData? {
        if let data = written[.aiUsage] { return WidgetShare.decode(AIUsageWidgetData.self, from: data) }
        return WidgetShare.read(AIUsageWidgetData.self, kind: .aiUsage, in: folder)
    }

    // MARK: Placement

    /// Asks WidgetKit which of our widgets are placed. Cheap; run at launch,
    /// when the menu opens, and every few minutes.
    func checkPlacement() {
        guard hasExtension else { return }
        WidgetCenter.shared.getCurrentConfigurations { [weak self] result in
            guard case .success(let widgets) = result else { return }
            let kinds = Set(widgets.compactMap { WidgetShare.Kind(rawValue: $0.kind) })
            // The common modes, so the answer isn't held up by an open menu.
            RunLoop.main.perform(inModes: [.common]) {
                guard let self, kinds != self.placed else { return }
                self.placed = kinds
                self.placementObservers.forEach { $0() }
            }
            CFRunLoopWakeUp(CFRunLoopGetMain())
        }
    }

    // MARK: Quit

    func shutdown() {
        placementTimer?.invalidate()
        pendingReload.values.forEach { $0.invalidate() }
        pendingReload = [:]
        timerData = .idle
        publish(timerData, kind: .timer, urgent: true)
        // Nothing is on once the app has quit; a press then starts it again.
        if let switches { setSwitches(.notRunning(after: switches)) }
        #if SWIFT_PACKAGE
        // Quitting hands the fans back to macOS.
        if fansGiven { setFans(.notRunning, redraw: true) }
        #endif
    }

    // MARK: Writing and reloading

    @discardableResult
    private func publish<T: Encodable>(_ value: T, kind: WidgetShare.Kind, urgent: Bool, reloads: Bool = true) -> Bool {
        guard let folder, let data = WidgetShare.encode(value) else { return false }
        if written[kind] == nil {
            // What an earlier run left: no rewrite and no reload for a value
            // that is already there.
            written[kind] = try? Data(contentsOf: folder.appendingPathComponent(kind.fileName))
        }
        guard written[kind] != data else { return false }
        guard WidgetShare.write(data, kind: kind, in: folder) else {
            // Nothing else would say so, and the widget just stays empty.
            // The usual cause: a build whose entitlements don't name the
            // group in WidgetShare.appGroup. Said once per widget.
            if failedToSave.insert(kind).inserted {
                NSLog("MaxCandela: could not save %@ for the widgets in %@", kind.fileName, folder.path)
            }
            return false
        }
        written[kind] = data
        if reloads { reload(kind, urgent: urgent) }
        return true
    }

    private func reload(_ kind: WidgetShare.Kind, urgent: Bool) {
        let now = Date()
        if !urgent, let last = lastReload[kind], now.timeIntervalSince(last) < Self.quietGap {
            // Too soon: one reload when the gap is over, carrying whatever
            // has been written by then.
            guard pendingReload[kind] == nil else { return }
            let wait = last.addingTimeInterval(Self.quietGap).timeIntervalSince(now)
            let timer = Timer(timeInterval: wait, repeats: false) { [weak self] _ in self?.reloadNow(kind) }
            RunLoop.main.add(timer, forMode: .common)
            pendingReload[kind] = timer
            return
        }
        reloadNow(kind)
    }

    private func reloadNow(_ kind: WidgetShare.Kind) {
        pendingReload[kind]?.invalidate()
        pendingReload[kind] = nil
        lastReload[kind] = Date()
        reloads[kind, default: 0] += 1
        guard hasExtension else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: kind.rawValue)
    }
}
