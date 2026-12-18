import AppKit

/// One icon on the dock, as the window draws it.
struct DockIcon {
    let source: DockSlot.Source
    let title: String
    let image: NSImage
    let isRunning: Bool
    let isPinned: Bool
    /// A pinned app or file that can't be found any more: drawn faded.
    let isMissing: Bool
}

/// What the dock window asks of its owner. The window only draws, lays out
/// and reports; everything that changes the dock goes through here.
protocol ExtraDockPanelDelegate: AnyObject {
    func dockOpen(_ source: DockSlot.Source)
    func dockMenu(for source: DockSlot.Source) -> NSMenu?
    func dockMovePin(_ id: UUID, toBoundary boundary: Int)
    /// An open app dragged into the pinned part: keep it there.
    func dockKeepApp(_ bundleID: String, atBoundary boundary: Int)
    /// Things dropped on the dock: files, folders, apps, web links.
    func dockDrop(urls: [URL], atBoundary boundary: Int) -> Bool
    /// The user finished dragging the dock somewhere else.
    func dockWasMoved()
    /// The right-click menu for the bar itself (not an icon).
    func dockBackgroundMenu() -> NSMenu?
}

/// A panel that never takes focus: clicking the dock must leave the
/// keyboard with the app the user is typing in, like the real Dock.
private final class DockWindow: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The Extra Dock's window (Pro): a borderless, non-activating floating bar
/// the user drags anywhere by its background. Icons open or switch on click,
/// pinned ones reorder by dragging, and apps, files, folders and web links
/// can be dropped on it. The name of the icon under the pointer floats
/// beside the bar, as on the Dock.
final class ExtraDockPanel: NSObject {
    weak var delegate: ExtraDockPanelDelegate?

    private let window: NSPanel
    private let background = NSVisualEffectView()
    fileprivate let strip = DockStripView()
    private let handle = DockHandleView()
    private let nameLabel = DockNameLabel()
    /// A context menu is open or an icon is held: auto-hide must wait.
    private(set) var isBusy = false

    static let cornerRadius: CGFloat = 14

    override init() {
        window = DockWindow(contentRect: NSRect(x: 0, y: 0, width: DockGeometry.emptyLength, height: 60),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        super.init()
        window.isFloatingPanel = true
        window.level = .floating
        // An accessory app is almost never the active one; without this the
        // dock would vanish whenever the user clicked anywhere else.
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        // Not isMovableByWindowBackground: with it, macOS took any press that
        // began to move — on an icon too — as a window drag before the icon
        // saw it, so icons could never be dragged to reorder (seen
        // 2026-12-14; a still click got through). The bar moves itself
        // instead (DockStripView.mouseDown).
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.maskImage = Self.roundedMask(radius: Self.cornerRadius)
        background.autoresizingMask = [.width, .height]
        strip.panel = self
        handle.panel = self
        handle.isHidden = true
        background.addSubview(strip)
        background.addSubview(handle)
        window.contentView = background
        window.acceptsMouseMovedEvents = true
        background.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved,
                                                                         .activeAlways, .inVisibleRect],
                                                  owner: self, userInfo: nil))
        layoutContent()
    }

    /// The bar's frame, without the grab handle: everything outside this
    /// class places and measures the dock by this.
    var frame: CGRect { handleSide.map { Self.removing($0, from: window.frame) } ?? window.frame }
    /// The window as it is on screen, the handle included.
    var outerFrame: CGRect { window.frame }
    var isVisible: Bool { window.isVisible }

    /// The screen the dock is on, by its centre.
    var screen: NSScreen? {
        let centre = CGPoint(x: window.frame.midX, y: window.frame.midY)
        return NSScreen.screens.first { $0.frame.contains(centre) } ?? window.screen
    }

    func load(pinned: [DockIcon], open: [DockIcon], iconSize: CGFloat, vertical: Bool, dotEdge: DockEdge?) {
        // The handle's side depends on the orientation: when that changes,
        // put it away, and the next pointer move brings it back on the right
        // side. Otherwise it stays — after a drag the pointer is still on it.
        if vertical && !(pinned.isEmpty && open.isEmpty) != strip.vertical { retractHandle() }
        strip.load(pinned: pinned, open: open, iconSize: iconSize, vertical: vertical, dotEdge: dotEdge)
        nameLabel.hide()
    }

    /// `frame` is the bar's frame without the handle; an open handle stays
    /// out, on the same side.
    func setFrame(_ frame: CGRect, animated: Bool, completion: (() -> Void)? = nil) {
        let target = handleSide.map { Self.adding($0, to: frame) } ?? frame
        let finish = { [weak self] in
            guard let self else { return }
            self.animating = false
            self.window.invalidateShadow()
            completion?()
        }
        guard animated, window.isVisible else {
            window.setFrame(target, display: true)
            finish()
            return
        }
        animating = true
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().setFrame(target, display: true)
        }, completionHandler: finish)
    }

    func show() {
        window.orderFrontRegardless()
    }

    func hide() {
        nameLabel.hide()
        retractHandle()
        window.orderOut(nil)
    }

    // MARK: - The grab handle

    /// A grip that grows out of one end of the bar while the pointer is over
    /// it, so there is something wide to take hold of — around the icons
    /// there are only 8 pt (Daniel, 2026-12-14: "hard to move around"). It
    /// grows outwards, so no icon moves under the pointer, and `frame` never
    /// includes it, so placing, snapping and saving are unchanged.
    static let handleLength: CGFloat = 18

    enum HandleSide { case left, right, top, bottom }

    private var handleSide: HandleSide?
    /// Polls the pointer while the handle is out — mouseExited alone is not
    /// enough: one that arrives during a modal alert or an open menu is never
    /// delivered, and the handle stayed out (seen 2026-12-14).
    private var handleWatch: Timer?
    private var pointerAwaySince: Date?
    /// A slide is under way: growing the window now would fight it.
    private var animating = false

    // The tracking area's owner gets the plain AppKit selectors. A bare
    // @objc on an NSObject would export these as "mouseEnteredWith:", and
    // the first hover crashed the app with an unrecognized selector
    // (seen 2026-12-14).
    @objc(mouseEntered:) func mouseEntered(with event: NSEvent) { extendHandle() }
    @objc(mouseMoved:) func mouseMoved(with event: NSEvent) { extendHandle() }
    // Required by the tracking area; `handleWatch` does the retracting.
    @objc(mouseExited:) func mouseExited(with event: NSEvent) {}

    private func extendHandle() {
        pointerAwaySince = nil
        guard handleSide == nil, !animating, window.isVisible, let screen else { return }
        let bar = window.frame
        let side: HandleSide
        if strip.vertical {
            side = bar.maxY + Self.handleLength <= screen.visibleFrame.maxY ? .top : .bottom
        } else {
            side = bar.minX - Self.handleLength >= screen.frame.minX ? .left : .right
        }
        handleSide = side
        layoutContent()
        window.setFrame(Self.adding(side, to: bar), display: true)
        window.invalidateShadow()
        watchHandle()
    }

    /// Away once the pointer has been off the dock for half a second — never
    /// while it is being dragged, a menu is open or it is sliding.
    private func watchHandle() {
        handleWatch?.invalidate()
        pointerAwaySince = nil
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] timer in
            guard let self, self.handleSide != nil else { return timer.invalidate() }
            guard self.window.isVisible else { return self.retractHandle() }
            if self.isBusy || self.animating
                || self.window.frame.insetBy(dx: -2, dy: -2).contains(NSEvent.mouseLocation) {
                self.pointerAwaySince = nil
            } else if let since = self.pointerAwaySince {
                if Date().timeIntervalSince(since) >= 0.5 { self.retractHandle() }
            } else {
                self.pointerAwaySince = Date()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        handleWatch = timer
    }

    private func retractHandle() {
        handleWatch?.invalidate()
        handleWatch = nil
        guard handleSide != nil else { return }
        let bar = frame
        handleSide = nil
        layoutContent()
        window.setFrame(bar, display: true)
        window.invalidateShadow()
    }

    /// The strip fills the window; the handle, when out, takes its end.
    private func layoutContent() {
        let bounds = background.bounds
        let length = Self.handleLength
        handle.isHidden = handleSide == nil
        switch handleSide {
        case nil:
            strip.frame = bounds
        case .left:
            handle.frame = NSRect(x: 0, y: 0, width: length, height: bounds.height)
            strip.frame = NSRect(x: length, y: 0, width: bounds.width - length, height: bounds.height)
        case .right:
            handle.frame = NSRect(x: bounds.width - length, y: 0, width: length, height: bounds.height)
            strip.frame = NSRect(x: 0, y: 0, width: bounds.width - length, height: bounds.height)
        case .top:
            handle.frame = NSRect(x: 0, y: bounds.height - length, width: bounds.width, height: length)
            strip.frame = NSRect(x: 0, y: 0, width: bounds.width, height: bounds.height - length)
        case .bottom:
            handle.frame = NSRect(x: 0, y: 0, width: bounds.width, height: length)
            strip.frame = NSRect(x: 0, y: length, width: bounds.width, height: bounds.height - length)
        }
        handle.vertical = handleSide == .top || handleSide == .bottom
        // Both follow the window as it resizes, the handle pinned to its end.
        strip.autoresizingMask = [.width, .height]
        switch handleSide {
        case .left, nil: handle.autoresizingMask = [.height, .maxXMargin]
        case .right: handle.autoresizingMask = [.height, .minXMargin]
        case .top: handle.autoresizingMask = [.width, .minYMargin]
        case .bottom: handle.autoresizingMask = [.width, .maxYMargin]
        }
    }

    private static func adding(_ side: HandleSide, to bar: CGRect) -> CGRect {
        let length = handleLength
        switch side {
        case .left: return CGRect(x: bar.minX - length, y: bar.minY, width: bar.width + length, height: bar.height)
        case .right: return CGRect(x: bar.minX, y: bar.minY, width: bar.width + length, height: bar.height)
        case .top: return CGRect(x: bar.minX, y: bar.minY, width: bar.width, height: bar.height + length)
        case .bottom: return CGRect(x: bar.minX, y: bar.minY - length, width: bar.width, height: bar.height + length)
        }
    }

    private static func removing(_ side: HandleSide, from window: CGRect) -> CGRect {
        let length = handleLength
        switch side {
        case .left: return CGRect(x: window.minX + length, y: window.minY, width: window.width - length, height: window.height)
        case .right: return CGRect(x: window.minX, y: window.minY, width: window.width - length, height: window.height)
        case .top: return CGRect(x: window.minX, y: window.minY, width: window.width, height: window.height - length)
        case .bottom: return CGRect(x: window.minX, y: window.minY + length, width: window.width, height: window.height - length)
        }
    }

    // MARK: - From the strip

    fileprivate func setBusy(_ busy: Bool) {
        isBusy = busy
        if busy { nameLabel.hide() }
    }

    fileprivate func showName(of item: DockItemView) {
        guard !isBusy, let screen else { return }
        let rect = window.convertToScreen(item.convert(item.bounds, to: nil))
        nameLabel.show(item.icon.title, beside: rect, dock: window.frame,
                       vertical: strip.vertical, screen: screen.frame)
        watchPointer(leaving: rect)
    }

    fileprivate func hideName() {
        nameLabel.hide()
    }

    /// Tracking areas alone left a name on screen once (seen 2026-12-14,
    /// after a right-click menu changed the pins): the icons are rebuilt
    /// under a still pointer and an exit can go missing. So while a name is
    /// up, the pointer is also checked directly.
    private var nameWatch: Timer?

    private func watchPointer(leaving rect: CGRect) {
        nameWatch?.invalidate()
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] timer in
            guard let self else { return timer.invalidate() }
            if !self.nameLabel.isVisible {
                timer.invalidate()
            } else if !self.window.isVisible || !rect.insetBy(dx: -2, dy: -2).contains(NSEvent.mouseLocation) {
                self.nameLabel.hide()
                timer.invalidate()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        nameWatch = timer
    }

    fileprivate func showBackgroundMenu(event: NSEvent, in view: NSView) {
        guard let menu = delegate?.dockBackgroundMenu() else { return }
        setBusy(true)
        // Blocks until the menu closes.
        NSMenu.popUpContextMenu(menu, with: event, for: view)
        setBusy(false)
    }

    fileprivate func showMenu(for source: DockSlot.Source, event: NSEvent, in view: NSView) {
        guard let menu = delegate?.dockMenu(for: source) else { return }
        setBusy(true)
        // Blocks until the menu closes.
        NSMenu.popUpContextMenu(menu, with: event, for: view)
        setBusy(false)
    }

    // MARK: - The user dragging the dock

    /// Moves the bar with the pointer from a press on its background until
    /// the release, then reports the move once.
    fileprivate func trackMove(from event: NSEvent) {
        let startPointer = NSEvent.mouseLocation
        let startOrigin = window.frame.origin
        var moved = false
        setBusy(true)
        defer { setBusy(false) }
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if next.type == .leftMouseUp { break }
            let pointer = NSEvent.mouseLocation
            window.setFrameOrigin(NSPoint(x: startOrigin.x + pointer.x - startPointer.x,
                                          y: startOrigin.y + pointer.y - startPointer.y))
            moved = true
        }
        if moved { delegate?.dockWasMoved() }
    }

    static func roundedMask(radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

// MARK: - The bar

/// Lays out the icons along the bar and draws what isn't an icon: the
/// divider, the running dots, the hairline edge and the drop marker. A press
/// on its background moves the window; a press on an icon doesn't.
fileprivate final class DockStripView: NSView {
    weak var panel: ExtraDockPanel?
    private(set) var vertical = false
    private var items: [DockItemView] = []
    private var pinnedCount = 0
    private var iconSize: CGFloat = 44
    private var dotEdge: DockEdge?
    /// The gap a drop or a reorder would land in, while one is under way.
    private var insertion: Int? { didSet { if insertion != oldValue { needsDisplay = true } } }
    private let hint = NSTextField(labelWithString: "Drop apps, files or links here")

    override init(frame: NSRect) {
        super.init(frame: frame)
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = .secondaryLabelColor
        hint.alignment = .center
        addSubview(hint)
        registerForDraggedTypes([.fileURL, .URL])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { return rightMouseDown(with: event) }
        panel?.trackMove(from: event)
    }

    override func rightMouseDown(with event: NSEvent) {
        panel?.showBackgroundMenu(event: event, in: self)
    }

    func load(pinned: [DockIcon], open: [DockIcon], iconSize: CGFloat, vertical: Bool, dotEdge: DockEdge?) {
        items.forEach { $0.removeFromSuperview() }
        items = (pinned + open).map { icon in
            let view = DockItemView(icon: icon)
            view.strip = self
            addSubview(view)
            return view
        }
        pinnedCount = pinned.count
        self.iconSize = iconSize
        self.vertical = vertical && !items.isEmpty
        self.dotEdge = dotEdge
        hint.isHidden = !items.isEmpty
        needsLayout = true
        needsDisplay = true
    }

    private var offsets: [CGFloat] {
        DockGeometry.itemOffsets(pinned: pinnedCount, open: items.count - pinnedCount, icon: iconSize)
    }

    override func layout() {
        super.layout()
        let pad = DockGeometry.padding
        for (item, offset) in zip(items, offsets) {
            item.frame = vertical
                ? NSRect(x: pad, y: offset, width: iconSize, height: iconSize)
                : NSRect(x: offset, y: pad, width: iconSize, height: iconSize)
        }
        hint.sizeToFit()
        hint.frame.origin = NSPoint(x: (bounds.width - hint.frame.width) / 2,
                                    y: (bounds.height - hint.frame.height) / 2)
    }

    override func draw(_ dirtyRect: NSRect) {
        let radius = ExtraDockPanel.cornerRadius
        NSColor.white.withAlphaComponent(0.14).setStroke()
        let edge = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: radius - 0.5, yRadius: radius - 0.5)
        edge.lineWidth = 1
        edge.stroke()

        let pad = DockGeometry.padding
        let offsets = self.offsets
        let thickness = vertical ? bounds.width : bounds.height

        if pinnedCount > 0, pinnedCount < items.count {
            let at = (offsets[pinnedCount - 1] + iconSize + offsets[pinnedCount]) / 2
            // separatorColor drew solid black on the HUD material.
            NSColor.labelColor.withAlphaComponent(0.28).setFill()
            let line = vertical
                ? NSRect(x: pad + 2, y: at - 0.5, width: thickness - 2 * pad - 4, height: 1)
                : NSRect(x: at - 0.5, y: pad + 2, width: 1, height: thickness - 2 * pad - 4)
            line.fill()
        }

        NSColor.labelColor.withAlphaComponent(0.75).setFill()
        for (item, offset) in zip(items, offsets) where item.icon.isRunning {
            let along = offset + iconSize / 2
            let across: CGFloat
            if vertical {
                across = dotEdge == .right ? bounds.width - pad / 2 : pad / 2
            } else {
                across = bounds.height - pad / 2
            }
            let centre = vertical ? NSPoint(x: across, y: along) : NSPoint(x: along, y: across)
            NSBezierPath(ovalIn: NSRect(x: centre.x - 2, y: centre.y - 2, width: 4, height: 4)).fill()
        }

        if let insertion {
            let at: CGFloat
            if pinnedCount == 0 {
                at = pad / 2
            } else if insertion >= pinnedCount {
                at = offsets[pinnedCount - 1] + iconSize + DockGeometry.spacing / 2
            } else {
                at = offsets[insertion] - DockGeometry.spacing / 2
            }
            NSColor.controlAccentColor.setFill()
            let marker = vertical
                ? NSRect(x: pad, y: at - 1, width: thickness - 2 * pad, height: 2)
                : NSRect(x: at - 1, y: pad, width: 2, height: thickness - 2 * pad)
            NSBezierPath(roundedRect: marker, xRadius: 1, yRadius: 1).fill()
        }
    }

    /// Along the bar, from its leading end (left, or top when vertical).
    private func along(_ point: NSPoint) -> CGFloat { vertical ? point.y : point.x }

    private func boundary(at point: NSPoint) -> Int {
        DockGeometry.pinnedBoundary(at: along(point), pinned: pinnedCount, icon: iconSize)
    }

    // MARK: Dragging icons

    /// A pinned icon reorders anywhere; an open app only once it is over
    /// the pinned part, where letting go keeps it.
    func reorderMoved(_ item: DockItemView, to point: NSPoint) {
        let end = DockGeometry.pinnedEnd(pinned: pinnedCount, open: items.count - pinnedCount, icon: iconSize)
        insertion = item.icon.isPinned || along(point) < end ? boundary(at: point) : nil
    }

    func reorderEnded(_ item: DockItemView) {
        defer { insertion = nil }
        guard let target = insertion else { return }
        switch item.icon.source {
        case .pin(let id): panel?.delegate?.dockMovePin(id, toBoundary: target)
        case .running(let bundleID): panel?.delegate?.dockKeepApp(bundleID, atBoundary: target)
        }
    }

    // MARK: Drops

    private func droppedURLs(_ info: NSDraggingInfo) -> [URL] {
        let urls = info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL] ?? []
        return urls.filter { $0.isFileURL || DockModel.websiteURL(from: $0.absoluteString) != nil }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        draggingUpdated(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !droppedURLs(sender).isEmpty else {
            insertion = nil
            return []
        }
        insertion = boundary(at: convert(sender.draggingLocation, from: nil))
        return .link
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        insertion = nil
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = droppedURLs(sender)
        let at = boundary(at: convert(sender.draggingLocation, from: nil))
        insertion = nil
        guard !urls.isEmpty else { return false }
        return panel?.delegate?.dockDrop(urls: urls, atBoundary: at) ?? false
    }

    fileprivate func setBusy(_ busy: Bool) { panel?.setBusy(busy) }
}

// MARK: - One icon

fileprivate final class DockItemView: NSView {
    let icon: DockIcon
    weak var strip: DockStripView?
    private var pressed = false { didSet { needsDisplay = true } }

    init(icon: DockIcon) {
        self.icon = icon
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(icon.title)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func accessibilityPerformPress() -> Bool {
        strip?.panel?.delegate?.dockOpen(icon.source)
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        let fraction: CGFloat = icon.isMissing ? 0.35 : (pressed ? 0.55 : 1)
        icon.image.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: fraction,
                        respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) {
        strip?.panel?.showName(of: self)
    }

    override func mouseExited(with event: NSEvent) {
        strip?.panel?.hideName()
    }

    /// Follows the press to its release in one loop (`nextEvent`). A press
    /// that moves more than 4 pt drags the icon (a pinned one reorders, an
    /// open app can be kept); anything else is a click if it ends on the icon.
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            rightMouseDown(with: event)
            return
        }
        guard let strip, let window else { return }
        let start = event.locationInWindow
        var reordering = false
        pressed = true
        strip.setBusy(true)
        defer {
            pressed = false
            strip.setBusy(false)
        }
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if next.type == .leftMouseUp {
                if reordering {
                    strip.reorderEnded(self)
                } else if bounds.contains(convert(next.locationInWindow, from: nil)) {
                    strip.panel?.delegate?.dockOpen(icon.source)
                }
                return
            }
            let moved = hypot(next.locationInWindow.x - start.x, next.locationInWindow.y - start.y)
            if !reordering, moved > 4 {
                reordering = true
                pressed = false
            }
            if reordering { strip.reorderMoved(self, to: strip.convert(next.locationInWindow, from: nil)) }
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        strip?.panel?.showMenu(for: icon.source, event: event, in: self)
    }
}

// MARK: - The floating name

/// The icon's name beside the bar while the pointer is over it. Its own
/// small window, because the name sits outside the bar.
// MARK: - The grab handle

/// The grip at one end of the bar while the pointer is over it: drag it to
/// move the dock, right-click it for the dock's menu.
private final class DockHandleView: NSView {
    weak var panel: ExtraDockPanel?
    /// Across the top or bottom of an upright dock.
    var vertical = false { didSet { if vertical != oldValue { needsDisplay = true } } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        toolTip = "Drag to move the dock"
        setAccessibilityElement(true)
        setAccessibilityRole(.handle)
        setAccessibilityLabel("Move Extra Dock")
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { return rightMouseDown(with: event) }
        NSCursor.closedHand.push()
        defer { NSCursor.pop() }
        panel?.trackMove(from: event)
    }

    override func rightMouseDown(with event: NSEvent) {
        panel?.showBackgroundMenu(event: event, in: self)
    }

    /// Six dots: two columns of three, or three columns of two when upright.
    override func draw(_ dirtyRect: NSRect) {
        NSColor.secondaryLabelColor.setFill()
        let (columns, rows) = vertical ? (3, 2) : (2, 3)
        let step: CGFloat = 5, dot: CGFloat = 3
        let width = CGFloat(columns - 1) * step + dot, height = CGFloat(rows - 1) * step + dot
        let origin = NSPoint(x: bounds.midX - width / 2, y: bounds.midY - height / 2)
        for column in 0..<columns {
            for row in 0..<rows {
                NSBezierPath(ovalIn: NSRect(x: origin.x + CGFloat(column) * step,
                                            y: origin.y + CGFloat(row) * step, width: dot, height: dot)).fill()
            }
        }
    }
}

private final class DockNameLabel {
    private let window: NSPanel
    private let field = NSTextField(labelWithString: "")
    private let box = NSVisualEffectView()

    init() {
        window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                         backing: .buffered, defer: true)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.ignoresMouseEvents = true
        window.level = .floating
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        box.material = .toolTip
        box.state = .active
        box.maskImage = ExtraDockPanel.roundedMask(radius: 6)
        field.font = .systemFont(ofSize: 12, weight: .medium)
        field.textColor = .labelColor
        field.lineBreakMode = .byTruncatingMiddle
        box.addSubview(field)
        window.contentView = box
    }

    func show(_ text: String, beside item: CGRect, dock: CGRect, vertical: Bool, screen: CGRect) {
        field.stringValue = text
        field.sizeToFit()
        let width = min(field.frame.width, 320) + 20
        let height = field.frame.height + 8
        field.frame = NSRect(x: 10, y: 4, width: width - 20, height: field.frame.height)
        var origin: CGPoint
        if vertical {
            let y = item.midY - height / 2
            origin = dock.midX < screen.midX
                ? CGPoint(x: dock.maxX + 8, y: y)
                : CGPoint(x: dock.minX - 8 - width, y: y)
        } else {
            let x = item.midX - width / 2
            origin = dock.maxY + 8 + height < screen.maxY - 30
                ? CGPoint(x: x, y: dock.maxY + 8)
                : CGPoint(x: x, y: dock.minY - 8 - height)
        }
        origin.x = min(max(origin.x, screen.minX + 4), screen.maxX - 4 - width)
        window.setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)), display: true)
        window.orderFrontRegardless()
    }

    var isVisible: Bool { window.isVisible }

    func hide() {
        window.orderOut(nil)
    }
}

#if DEBUG
extension ExtraDockPanel {
    /// Screenshot mode: above the backdrop, which sits just under menus.
    func setLevelForScreenshot(_ level: NSWindow.Level) { window.level = level }
}
#endif
