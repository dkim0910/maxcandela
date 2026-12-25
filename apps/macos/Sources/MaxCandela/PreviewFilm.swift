#if DEBUG
import AppKit

/// The App Store preview is filmed from the real app (`MAXCANDELA_SHOT=film`,
/// scripts/make-app-preview.sh): Apple takes screen captures of the app and
/// nothing drawn. This is the hand on the mouse. It moves the real pointer and
/// presses real keys on a fixed timeline, over a backdrop that hides everything
/// else on the screen, while `screencapture` records.
///
/// Nothing it clicks copies anything, opens a dialog or leaves the app.
final class PreviewFilm {
    /// The drawn menu bar's ☀️, from the right edge of the screen.
    static let sunFromRight: CGFloat = 208

    private let screen: NSScreen
    private var cues: [(time: TimeInterval, run: () -> Void)] = []
    private var move: (from: CGPoint, to: CGPoint, start: TimeInterval, length: TimeInterval)?
    private var pointer: CGPoint
    private var startedAt: TimeInterval = 0
    private var timer: Timer?

    init(screen: NSScreen) {
        self.screen = screen
        pointer = CGPoint(x: screen.frame.maxX - 560, y: screen.frame.maxY - 420)
    }

    // MARK: - Writing the timeline

    func at(_ time: TimeInterval, _ run: @escaping () -> Void) { cues.append((time, run)) }

    /// `target` is asked when the move starts: a row has no place before its menu is open.
    func glide(at time: TimeInterval, _ length: TimeInterval, to target: @escaping () -> CGPoint?) {
        at(time) { [unowned self] in
            guard let point = target() else { return NSLog("film: nothing to move to at %.1f", time) }
            move = (pointer, point, time, length)
        }
    }

    func click(at time: TimeInterval) {
        at(time) { [unowned self] in post(.leftMouseDown) }
        at(time + 0.09) { [unowned self] in post(.leftMouseUp) }
    }

    func type(_ text: String, at time: TimeInterval, every gap: TimeInterval) {
        for (index, character) in text.enumerated() {
            at(time + Double(index) * gap) {
                for isDown in [true, false] {
                    let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: isDown)
                    var unit = Array(String(character).utf16)
                    event?.keyboardSetUnicodeString(stringLength: unit.count, unicodeString: &unit)
                    event?.post(tap: .cghidEventTap)
                }
            }
        }
    }

    // MARK: - Running it

    func start() {
        cues.sort { $0.time < $1.time }
        startedAt = ProcessInfo.processInfo.systemUptime
        // .common: most of the film happens inside a menu's tracking loop.
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime - startedAt
        while let cue = cues.first, cue.time <= now {
            cues.removeFirst()
            cue.run()
        }
        guard let move else { return }
        let part = min(1, max(0, (now - move.start) / move.length))
        let eased = part < 0.5 ? 4 * pow(part, 3) : 1 - pow(-2 * part + 2, 3) / 2
        pointer = CGPoint(x: move.from.x + (move.to.x - move.from.x) * eased,
                          y: move.from.y + (move.to.y - move.from.y) * eased)
        if part >= 1 { self.move = nil }
        post(.mouseMoved)
    }

    /// Points are AppKit's, from the bottom left; events count from the top left.
    private func post(_ type: CGEventType) {
        let place = CGPoint(x: pointer.x, y: NSScreen.screens[0].frame.maxY - pointer.y)
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: place, mouseButton: .left)?
            .post(tap: .cghidEventTap)
    }

    // MARK: - The desktop

    /// Covers the screen: the picture, the ☀️'s highlight while its menu is
    /// open, and in the bottom left corner, outside the film's frame, a square
    /// that turns white when the timeline starts.
    final class Desktop: NSView {
        var image: NSImage?
        var onSunClick: (() -> Void)?
        var isMenuOpen = false { didSet { needsDisplay = true } }
        var isRolling = false { didSet { needsDisplay = true } }

        private var sun: NSRect {
            NSRect(x: bounds.maxX - PreviewFilm.sunFromRight - 19, y: bounds.maxY - 29, width: 38, height: 25)
        }

        override func draw(_ dirtyRect: NSRect) {
            image?.draw(in: bounds)
            if isMenuOpen {
                NSColor.white.withAlphaComponent(0.2).setFill()
                NSBezierPath(roundedRect: sun, xRadius: 6, yRadius: 6).fill()
            }
            (isRolling ? NSColor.white : .black).setFill()
            NSRect(x: 0, y: 0, width: 20, height: 20).fill()
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseUp(with event: NSEvent) {
            if sun.insetBy(dx: -8, dy: -8).contains(convert(event.locationInWindow, from: nil)) { onSunClick?() }
        }
    }
}
#endif
