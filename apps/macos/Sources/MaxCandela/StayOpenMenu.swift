import AppKit

/// Menu rows that do their job and leave the menu open, so several things can
/// be done in one visit. Esc, a click on the ☀️ or a click anywhere else
/// closes it, as before.
///
/// AppKit has no setting for this: choosing a row closes the menu. The usual
/// way round it, a custom view per row, means drawing the highlight, the tick
/// and the alignment by hand. Instead `MenuApplication` looks at the events an
/// open menu asks for (menus have read them through `NSApplication` since
/// macOS 14) and keeps the click on a row marked `.stayingOpen()` to itself:
/// the row runs, the menu never hears of the click. Every row stays a plain
/// `NSMenuItem`. If a macOS ever reads its menu events another way, the rows
/// close the menu again and nothing else breaks.
///
/// **Which rows are marked:** the ones that switch, choose, start or copy.
/// Never one that opens a window, a dialog, a permission prompt, another app
/// or a website: that has to appear without a menu over it that takes its
/// clicks and keys. A marked row that *sometimes* needs a dialog (the paywall)
/// closes the menu first, with `closeFirst(then:)`.
enum StayOpenMenu {
    /// The menu on screen, the outermost one. nil when none is open.
    private(set) static weak var open: NSMenu?
    private static var observers: [NSObjectProtocol] = []

    /// The row whose press was kept from the menu; its release is ours too.
    private static var isPressed = false
    /// The last row that ran, for the double-click rule in `runs`.
    private static weak var lastRun: NSMenuItem?

    static func start() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        // queue: nil, so these arrive in step with the menu, not after it.
        observers = [
            center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { note in
                open = note.object as? NSMenu
                isPressed = false
                lastRun = nil
            },
            center.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: nil) { note in
                if open === note.object as? NSMenu { open = nil }
            },
        ]
    }

    // MARK: - Dialogs

    /// For anything that needs the screen to itself. With a menu open: closes
    /// it, runs `action` once it has gone, and returns true. With none open it
    /// returns false and the caller carries on:
    ///
    ///     if StayOpenMenu.closeFirst(then: { self.showAlert() }) { return }
    static func closeFirst(then action: @escaping () -> Void) -> Bool {
        guard let menu = open else { return false }
        whenClosed(action)
        menu.cancelTracking()
        return true
    }

    /// Runs `action` now, or once the open menu has been closed by the user.
    static func whenClosed(_ action: @escaping () -> Void) {
        guard open != nil else { return action() }
        // An open menu runs the run loop in event-tracking mode only, so a
        // block for the default mode waits until it has closed.
        RunLoop.main.perform(inModes: [.default], block: action)
    }

    // MARK: - Events

    /// True when the event was a click (or Return) on a row that stays open,
    /// and has been dealt with.
    fileprivate static func takes(_ event: NSEvent) -> Bool {
        guard let open else { return false }
        switch event.type {
        case .leftMouseDown, .rightMouseDown:
            isPressed = row(under: event, in: open) != nil
            return isPressed
        case .leftMouseUp, .rightMouseUp:
            // A press that began elsewhere (a slider, another row) is the menu's.
            guard isPressed else { return false }
            isPressed = false
            guard let row = row(under: event, in: open) else { return false }
            if runs(clickCount: event.clickCount, sameRowAsLast: row === lastRun) { run(row) }
            lookAgain(at: event)
            return true
        case .keyDown:
            guard isChoosingKey(event.keyCode, modifiers: event.modifierFlags),
                  let row = highlightedRow(in: open), row.staysOpen else { return false }
            if !event.isARepeat { run(row) }
            return true
        default:
            return false
        }
    }

    /// Return, Enter and Space choose the highlighted row. Pure, unit-tested.
    static func isChoosingKey(_ keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        [36, 76, 49].contains(keyCode) && modifiers.isDisjoint(with: [.command, .control, .option])
    }

    /// Whether a click runs the row it landed on. The second half of a
    /// double-click only counts on the row the first half ran: a row that
    /// adds or removes others (Focus, Add Open App) moves a different one
    /// under the pointer. Pure, unit-tested.
    static func runs(clickCount: Int, sameRowAsLast: Bool) -> Bool {
        clickCount <= 1 || sameRowAsLast
    }

    /// The row the menu has highlighted, in whichever submenu is open.
    private static func highlightedRow(in menu: NSMenu) -> NSMenuItem? {
        var row = menu.highlightedItem
        while let inner = row?.submenu?.highlightedItem { row = inner }
        return row
    }

    /// The marked row the event is on, by its place on the screen. The
    /// highlight can't say: it is a moment behind when rows have just moved,
    /// and stays on a row chosen from the keyboard while the click is
    /// somewhere else.
    private static func row(under event: NSEvent, in menu: NSMenu) -> NSMenuItem? {
        guard let window = event.window, window.level == .popUpMenu else { return nil }
        let point = window.convertPoint(toScreen: event.locationInWindow)
        // The open menus, innermost first: a submenu overlaps its parent.
        var menus = [menu]
        while let inner = menus[0].highlightedItem?.submenu { menus.insert(inner, at: 0) }
        for menu in menus {
            guard let hit = menu.items.first(where: { !$0.isHidden && $0.accessibilityFrame().contains(point) })
            else { continue }
            return hit.staysOpen && hit.isEnabled ? hit : nil
        }
        return nil
    }

    private static func run(_ row: NSMenuItem) {
        guard let menu = row.menu else { return }
        lastRun = row
        let copies = NSPasteboard.general.changeCount
        // What a click does: the action, sent by the row, and the
        // notification the rating prompt counts days with.
        menu.performActionForItem(at: menu.index(of: row))
        makeRoom(in: menu)
        // The menu used to close as the sign that a copy had worked.
        if NSPasteboard.general.changeCount != copies, row.menu != nil { flash("Copied", on: row) }
    }

    /// The first tick in a menu adds a column for ticks, and AppKit doesn't
    /// widen a menu that is already open for it: the longest row lost its
    /// middle ("Based on ECB…tes of Dec 24"). Asked for the width, it does.
    private static func makeRoom(in menu: NSMenu) {
        let width = menu.size.width
        guard open != nil, menu.minimumWidth < width else { return }
        menu.minimumWidth = width
        whenClosed { menu.minimumWidth = 0 }
    }

    /// The rows may have moved under a pointer that hasn't. Told that it has,
    /// the menu highlights the one that is there now.
    private static func lookAgain(at event: NSEvent) {
        let look = Timer(timeInterval: 0.05, repeats: false) { _ in
            guard open != nil, let window = event.window, window.isVisible else { return }
            guard let move = NSEvent.mouseEvent(
                with: .mouseMoved, location: window.mouseLocationOutsideOfEventStream, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 0, pressure: 0) else { return }
            NSApp.postEvent(move, atStart: false)
        }
        RunLoop.main.add(look, forMode: .common)
    }

    // MARK: - "Copied"

    private static var flashing: (row: NSMenuItem, timer: Timer)?

    /// Shows `text` in the row's place for a moment. The title underneath is
    /// kept, and a live figure goes on being updated.
    static func flash(_ text: String, on row: NSMenuItem) {
        endFlash()
        let title = row.title
        row.attributedTitle = NSAttributedString(string: text, attributes: [.font: NSFont.menuFont(ofSize: 0)])
        // AppKit has just put `text` into the title too, where it would stay.
        row.title = title
        let timer = Timer(timeInterval: 0.9, repeats: false) { _ in endFlash() }
        RunLoop.main.add(timer, forMode: .common)
        flashing = (row, timer)
    }

    static func endFlash() {
        flashing?.timer.invalidate()
        flashing?.row.attributedTitle = nil
        flashing = nil
    }
}

extension NSMenuItem {
    private static var staysOpenKey: UInt8 = 0

    /// A click on this row leaves the menu open (`StayOpenMenu`).
    var staysOpen: Bool { objc_getAssociatedObject(self, &Self.staysOpenKey) as? Bool ?? false }

    /// Marks the row. See `StayOpenMenu` for which rows may be.
    @discardableResult
    func stayingOpen() -> NSMenuItem {
        objc_setAssociatedObject(self, &Self.staysOpenKey, true, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return self
    }
}

/// The app object (`main.swift`). Everything but a click on a row that stays
/// open goes on as it came.
final class MenuApplication: NSApplication {
    override func nextEvent(matching mask: NSEvent.EventTypeMask, until expiration: Date?,
                            inMode mode: RunLoop.Mode, dequeue: Bool) -> NSEvent? {
        while true {
            let event = super.nextEvent(matching: mask, until: expiration, inMode: mode, dequeue: dequeue)
            guard let event, dequeue, mode == .eventTracking, StayOpenMenu.takes(event) else { return event }
        }
    }
}
