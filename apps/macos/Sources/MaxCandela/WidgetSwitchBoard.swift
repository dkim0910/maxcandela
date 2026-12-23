import Foundation

/// The app's side of every press on a widget (WidgetShared/
/// WidgetSwitches.swift says how the two talk). It listens for a press, does
/// what it asks — a switch here, anything else through `perform` — and
/// answers. It also keeps the Switches widget's file in step with the
/// switches, whoever threw them: the widget, the menu, a shortcut, the
/// licence, a timer running out.
///
/// Main thread only, like the tools. Inert without a widget (`swift run`,
/// `dist/`): nothing is listened for and nothing is written.
final class WidgetSwitchBoard: NSObject {
    /// One switch, as `MenuBarController` wires it up.
    struct Entry {
        let id: WidgetSwitch
        /// As it is now. Cheap: asked several times a second while the menu
        /// is open.
        let item: () -> SwitchesWidgetData.Item
        /// Turn it on or off, opening no dialog. What comes back, if
        /// anything, is run once the widget has its answer: the offer for a
        /// locked Pro switch, a first-use note. A dialog first would leave
        /// the widget waiting on a window the user has yet to deal with.
        /// On the main actor: without it an async closure runs off the main
        /// thread, and every switch here touches AppKit.
        let set: @MainActor (Bool) async -> (() -> Void)?
    }

    static let shared = WidgetSwitchBoard(feed: .shared)

    private let feed: WidgetFeed
    private var entries: [Entry] = []
    /// Every press that is not a switch: the timer, the focus session, the
    /// AI figures. Back once the widget's own file (timer.json, …) says what
    /// the press changed, because the answer goes out next. What it returns
    /// is run after the answer, as for a switch.
    private var perform: (@MainActor (WidgetAction) async -> (() -> Void)?)?
    /// This run of the app, to the widget.
    private let session = UUID().uuidString
    private var received: [String] = []
    private var answered: [String] = []
    /// What the widget was last given to draw.
    private var published: SwitchesWidgetData?
    private var pending: Timer?
    private var listening = false

    /// How long a change waits before it is written. A slider drag (Extra
    /// Dim) arrives as a stream of levels; the widget wants the last.
    static let settle: TimeInterval = 0.6

    init(feed: WidgetFeed) {
        self.feed = feed
    }

    func install(_ entries: [Entry], perform: (@MainActor (WidgetAction) async -> (() -> Void)?)? = nil) {
        self.entries = entries
        self.perform = perform
        guard feed.isActive else { return }
        // Listening before the file says we are up: a widget that started
        // the app asks again the moment it sees the new session.
        if let name = feed.commandName, !listening {
            listening = true
            // .deliverImmediately: delivery is otherwise held back while the
            // app is not the active one, and a menu-bar app never is.
            DistributedNotificationCenter.default().addObserver(
                self, selector: #selector(received(_:)), name: Notification.Name(name), object: nil,
                suspensionBehavior: .deliverImmediately)
        }
        publish()
    }

    /// Something may have changed a switch. Call freely: it costs a look at
    /// each switch, and writes only when one differs from what the widget
    /// shows.
    func noteChange() {
        guard feed.isActive, !entries.isEmpty, pending == nil, current().shown != published else { return }
        let timer = Timer(timeInterval: Self.settle, repeats: false) { [weak self] _ in self?.publish() }
        // .common, so a change made in the open menu isn't held until it closes.
        RunLoop.main.add(timer, forMode: .common)
        pending = timer
    }

    func shutdown() {
        pending?.invalidate()
        pending = nil
        if listening { DistributedNotificationCenter.default().removeObserver(self) }
        listening = false
        entries = []
        perform = nil
    }

    // MARK: A press on the widget

    @objc private func received(_ note: Notification) {
        guard let text = note.object as? String, let command = WidgetCommand(text: text) else { return }
        Task { @MainActor in await self.handle(command) }
    }

    /// Says the press has arrived, does it, answers the widget, and only
    /// then lets whatever was pressed put up what it has to say.
    @MainActor
    func handle(_ command: WidgetCommand) async {
        guard feed.isActive else { return }
        // Heard: the widget now knows the app is running and waits for the
        // answer instead of starting it.
        received = SwitchesWidgetData.noting(command.id, in: received)
        publish()
        let after: (() -> Void)?
        switch command.action {
        case .setSwitch(let control, let on):
            after = await entries.first { $0.id == control }?.set(on)
        default:
            after = await perform?(command.action)
        }
        answered = SwitchesWidgetData.noting(command.id, in: answered)
        publish()
        // From the run loop, not from here. A dialog opened inside a task
        // holds the main actor until it is closed, and every press after it
        // went unheard, Boost off included (seen 2026-12-23 with the Extra
        // Dock's first-use note). `.default`: one dialog at a time, and none
        // while a menu is open.
        if let after { RunLoop.main.perform(inModes: [.default]) { after() } }
    }

    // MARK: The widget's file

    private func current() -> SwitchesWidgetData {
        SwitchesWidgetData(session: session, items: entries.map { $0.item() }, received: received,
                           answered: answered)
    }

    private func publish() {
        pending?.invalidate()
        pending = nil
        let data = current()
        published = data.shown
        feed.setSwitches(data)
    }
}
