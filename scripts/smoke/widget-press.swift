// What a button on one of MaxCandela's widgets sends, from the shell: a way
// to press them without placing a widget or touching the pointer (CLAUDE.md,
// "Widgets" ▸ Switches, and "Buttons on the other widgets").
//
//   swiftc -O -o /tmp/widget-press scripts/smoke/widget-press.swift
//   /tmp/widget-press <notification name> <what> <how> <id>
//
// <notification name> is the app's bundle ID and ".widget.press":
//   com.maxcandela.MaxCandela.widgettest.widget.press   the test copy
//   com.maxcandela.MaxCandela.dev.widget.press          a debug run with MAXCANDELA_WIDGET_DIR
//   com.maxcandela.MaxCandela.widget.press              the installed app: Daniel's own, don't
// <what> <how>:
//   boost | keepAwake | extraDim | desktopIcons | dimWindows | extraDock    on | off
//   timer    start-15 | cancel               (minutes, 1 to 600)
//   focus    start-0 | pause | resume | skip | stop      (start-N: the Nth rhythm of the menu)
//   usage    refresh
//   fans     set-50 | refresh       (0 to 100; repo builds only. The first
//                                    one above 0 asks for the password)
// <id>: letters, digits and "-"; the app repeats it as `received`, then as
// `answered`, in switches.json (the group container's
// Library/Application Support/Widgets). What the press changed is in that
// folder too: timer.json, ai-usage.json.
//
// Check the effect outside the app as well: `pmset -g assertions` (Keep
// Awake), scripts/smoke/gamma.swift (boost, Extra Dim), the app's windows.
import Foundation

let a = CommandLine.arguments
guard a.count == 5 else { print("usage: widget-press <notification name> <what> <how> <id>"); exit(2) }
DistributedNotificationCenter.default().postNotificationName(
    Notification.Name(a[1]), object: "\(a[2])|\(a[3])|\(a[4])", userInfo: nil, deliverImmediately: true)
// Let the notification leave before the process ends.
RunLoop.current.run(until: Date().addingTimeInterval(0.3))
