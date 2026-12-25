import Foundation

/// How to add the app's widgets: the one thing about them the menu cannot do
/// for the user, because a widget is placed from the system's widget gallery
/// and never from inside an app (there is no public call that opens the
/// gallery). Until 2026-12-20 nothing in the app said the widgets existed.
///
/// Kept out of the UI layer so the text is unit-testable, like
/// `SupportMessages`: `WidgetHelpTests` checks it against the names the
/// widget extension gives the gallery.
///
/// The steps are Apple's own ("Add and customize widgets on Mac", Mac User
/// Guide, read 2026-12-20, the same text for macOS 15, 26 and 27):
/// Control-click the wallpaper ▸ Edit Widgets; click a widget or drag it;
/// Done. Notification Center: the date and time in the menu bar ▸ Edit
/// Widgets at the bottom. Control-click a widget ▸ Remove Widget.
enum WidgetHelp {
    /// The row under "Search Tools…" in the Tools section.
    static let menuTitle = "Add Desktop Widgets…"
    static let title = "MaxCandela Widgets"

    #if SWIFT_PACKAGE
    /// Only scripts/local-app.sh makes a build with this one.
    private static let fans = "\n• Fans: how fast they run, with buttons to set it."
    #else
    private static let fans = ""
    #endif

    static let text = """
    MaxCandela has widgets for your desktop and Notification Center:

    • Switches: turn the boost, Keep Awake, Extra Dim and other tools on and off. Also as Switches (Icons Only).
    • Timer & Focus: start, pause and stop from the widget.
    • AI Usage, System, World Clock and Currency, at a glance.\(fans)

    To add one to the desktop, Control-click the wallpaper and choose Edit Widgets. Find MaxCandela in the list at the left, then click a widget, or drag it to where you want it. Click Done.

    For Notification Center, click the date and time in the menu bar, then Edit Widgets at the bottom.

    To remove a widget, Control-click it and choose Remove Widget.
    """

    /// One sentence for the first-run welcome: it points at the row, which
    /// has the steps.
    static let welcomeLine = "There are widgets for your desktop too: choose "
        + "Add Desktop Widgets under Tools to see how to add them."

    /// Whether this build has widgets to add: only an Xcode build carries
    /// the extension (`swift run` and the CLI bundle don't), and the row and
    /// the welcome's sentence must never point at widgets that aren't there.
    /// DEBUG: `MAXCANDELA_FORCE_WIDGETS=1` says yes in a bare run, so the
    /// menu captures (scripts/make-app-screenshots.sh) show the row the App
    /// Store build has.
    static var isAvailable: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["MAXCANDELA_FORCE_WIDGETS"] == "1" { return true }
        #endif
        return WidgetFeed.shared.hasWidgets
    }
}
