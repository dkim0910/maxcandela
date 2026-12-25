import AppKit

// Entry point. MaxCandela is a menu-bar-only app (no Dock icon), so we set the
// activation policy to `.accessory` and hand off to AppDelegate for everything
// else. See CLAUDE.md for the architecture overview.

#if SWIFT_PACKAGE
// Started as root by FanControl: only sets the fans, and never returns.
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == FanHelper.argument {
    FanHelper.run(socketPath: CommandLine.arguments[2])
}
#endif

// Not a plain NSApplication: rows that leave the menu open need it (StayOpenMenu).
let app = MenuApplication.shared
StayOpenMenu.start()
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
