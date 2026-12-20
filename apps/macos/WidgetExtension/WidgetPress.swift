import AppIntents
import AppKit
import SwiftUI
import WidgetKit

// A press on one of our widgets: the Switches tiles, the Timer & Focus
// buttons, AI Usage's refresh. The intent runs in this process, and what it
// changes lives in the app, so it is sent on and the answer waited for
// (WidgetShared/WidgetSwitches.swift says how). The system draws the widget
// again when `perform()` returns; by then the app has written what changed.

/// What a tile or button runs. Not offered in Shortcuts: the boost has its
/// own actions there (BoostIntents), and this one is only a message to the
/// app.
struct WidgetPressIntent: AppIntent {
    static var title: LocalizedStringResource = "Press a MaxCandela Widget Button"
    static var isDiscoverable: Bool = false

    /// `WidgetAction.text`.
    @Parameter(title: "Action") var action: String

    init() {}

    init(_ action: WidgetAction) {
        self.action = action.text
    }

    func perform() async throws -> some IntentResult {
        if let action = WidgetAction(text: action) {
            await PressSender.send(action)
        }
        return .result()
    }
}

/// Sends a press to the app and waits until the app has dealt with it.
enum PressSender {
    /// How long a running app gets to say it has heard: it does so before it
    /// starts on the press, within milliseconds.
    private static let hearWait: TimeInterval = 1.2
    /// How long the app gets to start and hear.
    private static let launchWait: TimeInterval = 8
    /// How long it then gets to finish. Nearly everything is done at once;
    /// the boost may ask the App Store about the licence, and AI Usage's
    /// refresh gives its accounts five seconds.
    private static let answerWait: TimeInterval = 7

    static func send(_ action: WidgetAction) async {
        let before = read()
        let command = WidgetCommand(action: action, id: UUID().uuidString)
        let heard: (SwitchesWidgetData) -> Bool = {
            $0.received.contains(command.id) || $0.answered.contains(command.id)
        }
        post(command)
        if !(await wait(hearWait, until: heard)) {
            // Not heard: the app is not running. Start it — it has no
            // window, so nothing comes to the front — and ask again once it
            // says it is up, which it does with a new session.
            await launchApp()
            var askedAgain = false
            let up = await wait(launchWait) { data in
                if heard(data) { return true }
                if !askedAgain, let session = data.session, session != before?.session {
                    askedAgain = true
                    post(command)
                }
                return false
            }
            guard up else { return }
        }
        _ = await wait(answerWait) { $0.answered.contains(command.id) }
    }

    private static func read() -> SwitchesWidgetData? {
        WidgetShare.read(SwitchesWidgetData.self, kind: .switches, in: WidgetShare.folder)
    }

    private static func post(_ command: WidgetCommand) {
        // No userInfo: a sandboxed process may not send one. Immediately:
        // the app is never the active one, and delivery to an inactive app
        // is otherwise held back.
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name(WidgetCommand.notificationName(group: WidgetShare.appGroup)),
            object: command.text, userInfo: nil, deliverImmediately: true)
    }

    private static func wait(_ seconds: TimeInterval, until done: (SwitchesWidgetData) -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if let data = read(), done(data) { return true }
            try? await Task.sleep(nanoseconds: 60_000_000)
        }
        return false
    }

    /// The app this extension is inside:
    /// MaxCandela.app/Contents/PlugIns/MaxCandelaWidgets.appex.
    private static func launchApp() async {
        let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        guard app.pathExtension == "app" else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.addsToRecentItems = false
        _ = try? await NSWorkspace.shared.openApplication(at: app, configuration: configuration)
    }
}

// MARK: - Buttons

/// A button in a widget: a quiet rounded tile that fills the room it is
/// given. Text or a symbol, sized by the caller.
struct WidgetButton<I: AppIntent, Label: View>: View {
    let intent: I
    var corner: CGFloat = 9
    @ViewBuilder var label: () -> Label

    var body: some View {
        Button(intent: intent) {
            label()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A small round button with a symbol, for where a tile has no room.
struct RoundButton<I: AppIntent>: View {
    let symbol: String
    let label: String
    let intent: I

    var body: some View {
        Button(intent: intent) {
            Image(systemName: symbol).font(.system(size: 10.5, weight: .bold))
                .frame(width: 24, height: 24)
                .background(.quaternary, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

/// The round button in a widget's top right corner (refresh). Drawn over
/// the widget, level with its header, which leaves it room
/// (`WidgetHeader(reserve:)`).
struct CornerButton<I: AppIntent>: View {
    static var room: CGFloat { 28 }

    let symbol: String
    let label: String
    let intent: I

    var body: some View {
        RoundButton(symbol: symbol, label: label, intent: intent)
            .foregroundStyle(.secondary)
            // The header is a line of footnote type, shorter than the button.
            .offset(y: -4)
    }
}
