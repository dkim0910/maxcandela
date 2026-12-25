import SwiftUI
import WidgetKit

// MaxCandela's widgets, for the desktop and Notification Center. Built by
// Xcode only (project.yml, target MaxCandelaWidgets): SwiftPM has no way to
// make an app extension, so `swift build` never compiles this folder. What
// can be tested lives in Sources/MaxCandela/WidgetShared and is compiled
// into both the app and this extension.
//
// Five of the widgets only lay out what they read: four of them a small
// file the app keeps in the app group's container (WidgetFeed), System its
// own figures. A click on any of those opens MaxCandela's menu. Switches is
// the one that acts: its tiles turn tools on and off (SwitchesWidget). None
// asks for a permission or opens a connection.
//
// MAXCANDELA_FANS is set by scripts/local-app.sh only, never for a build
// that goes to the App Store.

@main
struct MaxCandelaWidgets: WidgetBundle {
    var body: some Widget {
        AIUsageWidget()
        SwitchesWidget()
        SwitchIconsWidget()
        TimerWidget()
        WorldClockWidget()
        CurrencyWidget()
        SystemWidget()
        #if MAXCANDELA_FANS
        FansWidget()
        #endif
    }
}
