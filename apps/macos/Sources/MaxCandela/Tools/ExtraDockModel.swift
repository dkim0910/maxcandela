import Foundation
import CoreGraphics

/// What a pinned item on the Extra Dock is.
enum DockPinKind: String, Codable {
    case app, file, website
}

/// One item the user pinned to the Extra Dock. An app is found again by its
/// bundle ID first — that survives the app being moved or updated — then by
/// its bookmark; a file or folder only by its bookmark (read-only scope, the
/// File Shelf's `ShelfBookmark`); a website is just its address.
struct DockPin: Codable, Equatable {
    var id = UUID()
    var kind: DockPinKind
    var title: String
    var bundleID: String?
    var bookmark: Data?
    var address: String?
}

/// A running app, as the dock needs to know it.
struct DockRunningApp: Equatable {
    var bundleID: String
    var name: String
}

/// One icon's place on the dock.
struct DockSlot: Equatable {
    enum Source: Equatable, Hashable {
        case pin(UUID)
        case running(String)
    }
    var source: Source
    var title: String
    var isRunning: Bool
}

/// The dock's contents. Pure, unit-tested.
enum DockModel {
    /// More would not fit across a laptop screen at the smallest size.
    static let capacity = 40

    /// Pinned items first, in the user's order, each marked running when it
    /// is an app that is; then — after a divider, like the Dock's own — the
    /// running apps that aren't pinned, once each.
    static func slots(pins: [DockPin], running: [DockRunningApp],
                      showOpenApps: Bool) -> (pinned: [DockSlot], open: [DockSlot]) {
        let runningIDs = Set(running.map(\.bundleID))
        let pinned = pins.map { pin in
            DockSlot(source: .pin(pin.id), title: pin.title,
                     isRunning: pin.kind == .app && pin.bundleID.map(runningIDs.contains) == true)
        }
        guard showOpenApps else { return (pinned, []) }
        var seen = Set(pins.compactMap { $0.kind == .app ? $0.bundleID : nil })
        var open: [DockSlot] = []
        for app in running where !seen.contains(app.bundleID) {
            seen.insert(app.bundleID)
            open.append(DockSlot(source: .running(app.bundleID), title: app.name, isRunning: true))
        }
        return (pinned, open)
    }

    /// The address a typed website means: `example.com` gets https, and only
    /// http(s) with a real host is accepted — no `file:`, no `javascript:`.
    static func websiteURL(from text: String) -> URL? {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(" ") else { return nil }
        let isBare = !trimmed.contains("://")
        if isBare { trimmed = "https://" + trimmed }
        guard let components = URLComponents(string: trimmed),
              // "mailto:me@example.com" would otherwise read as a login at example.com.
              !isBare || components.user == nil,
              let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty,
              host.contains(".") || host == "localhost"
        else { return nil }
        return components.url
    }

    /// Pure. A thrown-away file's bookmark follows it into the Trash, where
    /// it can't be used.
    static func isInTrash(_ url: URL) -> Bool {
        url.pathComponents.contains { $0 == ".Trash" || $0 == ".Trashes" }
    }

    /// A website's default name: its host without "www.".
    static func websiteTitle(for url: URL) -> String {
        guard var host = url.host, !host.isEmpty else { return url.absoluteString }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        return host
    }

    /// `pins` with the pin `id` moved to `index` (clamped). Unknown ids
    /// change nothing.
    static func move(_ pins: [DockPin], id: UUID, to index: Int) -> [DockPin] {
        guard let from = pins.firstIndex(where: { $0.id == id }) else { return pins }
        var result = pins
        let pin = result.remove(at: from)
        result.insert(pin, at: max(0, min(index, result.count)))
        return result
    }

    /// Which of `count` colours a website's tile gets: the same one every
    /// launch (`hashValue` is seeded per process, so it can't be used).
    static func colourIndex(for title: String, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let sum = title.lowercased().unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7FFF_FFFF }
        return sum % count
    }

    /// Where an item dragged from `from` ends up when it is let go over
    /// gap `boundary` (0 = before the first item, count = after the last).
    static func destination(forBoundary boundary: Int, from: Int) -> Int {
        boundary > from ? boundary - 1 : boundary
    }
}

/// Which screen edge an auto-hiding dock sits against. No top: the menu bar
/// lives there.
enum DockEdge: String, Codable, CaseIterable {
    case bottom, left, right

    var isVertical: Bool { self != .bottom }
}

/// A display, as the dock needs to know it.
struct DockScreen: Equatable {
    var frame: CGRect
    /// Without the menu bar and the Dock.
    var visible: CGRect

    /// Where the dock may be: anywhere below the menu bar.
    var area: CGRect {
        CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: visible.maxY - frame.minY)
    }
}

/// The dock's sizes and places, in global screen coordinates (origin at the
/// bottom left, y up — AppKit's). Pure, unit-tested.
enum DockGeometry {
    /// Around the icons; the running-app dot sits in it.
    static let padding: CGFloat = 8
    static let spacing: CGFloat = 6
    /// The divider between pinned and open apps, with its own room.
    static let dividerSpace: CGFloat = 13
    /// Between a dock at an edge and the edge.
    static let edgeGap: CGFloat = 4
    /// How long an empty dock is, so "drop things here" fits.
    static let emptyLength: CGFloat = 236

    /// Distance from the dock's leading end (left, or top when vertical) to
    /// the start of each icon.
    static func itemOffsets(pinned: Int, open: Int, icon: CGFloat) -> [CGFloat] {
        var offsets: [CGFloat] = []
        var position = padding
        for index in 0..<(pinned + open) {
            if index == pinned, pinned > 0 { position += dividerSpace - spacing }
            offsets.append(position)
            position += icon + spacing
        }
        return offsets
    }

    /// Where the pinned part ends, along the bar: the divider's middle, or —
    /// with nothing pinned yet — the middle of the first icon. An open app
    /// let go before this point is kept, as on the Dock.
    static func pinnedEnd(pinned: Int, open: Int, icon: CGFloat) -> CGFloat {
        let offsets = itemOffsets(pinned: pinned, open: open, icon: icon)
        guard pinned > 0 else { return (offsets.first ?? padding) + icon / 2 }
        guard pinned < offsets.count else { return offsets[pinned - 1] + icon + spacing }
        return (offsets[pinned - 1] + icon + offsets[pinned]) / 2
    }

    /// The dock's size. An empty dock is horizontal whatever the setting,
    /// so its hint can be read.
    static func size(pinned: Int, open: Int, icon: CGFloat, vertical: Bool) -> CGSize {
        let thickness = icon + 2 * padding
        let count = pinned + open
        guard count > 0 else { return CGSize(width: emptyLength, height: thickness) }
        var length = 2 * padding + CGFloat(count) * icon + CGFloat(count - 1) * spacing
        if pinned > 0, open > 0 { length += dividerSpace - spacing }
        return vertical ? CGSize(width: thickness, height: length) : CGSize(width: length, height: thickness)
    }

    /// The gap a drop at `position` (along the dock, from its leading end)
    /// falls into among the pinned items: 0 = before the first, `pinned` =
    /// after the last. Anything past the pinned items appends.
    static func pinnedBoundary(at position: CGFloat, pinned: Int, icon: CGFloat) -> Int {
        let pitch = icon + spacing
        let raw = ((position - padding + spacing / 2) / pitch).rounded()
        return max(0, min(pinned, Int(raw)))
    }

    /// The edges of `screen` that another screen touches: the pointer runs
    /// straight across those, so a dock hidden there could never be called
    /// back.
    static func blockedEdges(of screen: CGRect, others: [CGRect]) -> Set<DockEdge> {
        var blocked = Set<DockEdge>()
        for other in others {
            let verticalOverlap = min(screen.maxY, other.maxY) - max(screen.minY, other.minY) > 0
            let horizontalOverlap = min(screen.maxX, other.maxX) - max(screen.minX, other.minX) > 0
            if abs(other.maxX - screen.minX) < 1, verticalOverlap { blocked.insert(.left) }
            if abs(other.minX - screen.maxX) < 1, verticalOverlap { blocked.insert(.right) }
            if abs(other.maxY - screen.minY) < 1, horizontalOverlap { blocked.insert(.bottom) }
        }
        return blocked
    }

    /// The free edge `frame` is closest to; nil when every edge is blocked.
    static func nearestEdge(of frame: CGRect, in screen: CGRect, blocked: Set<DockEdge>) -> DockEdge? {
        let distances: [(DockEdge, CGFloat)] = [
            (.bottom, frame.minY - screen.minY),
            (.left, frame.minX - screen.minX),
            (.right, screen.maxX - frame.maxX),
        ]
        return distances.filter { !blocked.contains($0.0) }.min { $0.1 < $1.1 }?.0
    }

    /// A dock of `size` against `edge`, centred where `frame` was centred
    /// along that edge, kept inside `visible` (so never under the menu bar).
    static func snapped(size: CGSize, near frame: CGRect, to edge: DockEdge,
                        screen: CGRect, visible: CGRect) -> CGRect {
        switch edge {
        case .bottom:
            let x = clamp(frame.midX - size.width / 2, visible.minX + edgeGap, visible.maxX - edgeGap - size.width)
            return CGRect(x: x, y: screen.minY + edgeGap, width: size.width, height: size.height)
        case .left, .right:
            let y = clamp(frame.midY - size.height / 2, visible.minY + edgeGap, visible.maxY - edgeGap - size.height)
            let x = edge == .left ? screen.minX + edgeGap : screen.maxX - edgeGap - size.width
            return CGRect(x: x, y: y, width: size.width, height: size.height)
        }
    }

    /// Where a shown dock goes to hide: just past its edge.
    static func hidden(_ shown: CGRect, edge: DockEdge) -> CGRect {
        switch edge {
        case .bottom: return shown.offsetBy(dx: 0, dy: -(shown.maxY - shown.minY) - edgeGap - 1)
        case .left: return shown.offsetBy(dx: -shown.width - edgeGap - 1, dy: 0)
        case .right: return shown.offsetBy(dx: shown.width + edgeGap + 1, dy: 0)
        }
    }

    /// The strip along the edge that calls a hidden dock back: the pointer
    /// pressed against the edge, within the dock's span.
    static func revealZone(for shown: CGRect, edge: DockEdge, screen: CGRect) -> CGRect {
        switch edge {
        case .bottom: return CGRect(x: shown.minX, y: screen.minY - 1, width: shown.width, height: 3)
        case .left: return CGRect(x: screen.minX - 1, y: shown.minY, width: 3, height: shown.height)
        case .right: return CGRect(x: screen.maxX - 2, y: shown.minY, width: 3, height: shown.height)
        }
    }

    /// The frame for a dock of `size` resized in place: a horizontal dock
    /// keeps its centre and bottom, a vertical one its centre and left side.
    static func resized(_ frame: CGRect, to size: CGSize, vertical: Bool) -> CGRect {
        vertical
            ? CGRect(x: frame.minX, y: frame.midY - size.height / 2, width: size.width, height: size.height)
            : CGRect(x: frame.midX - size.width / 2, y: frame.minY, width: size.width, height: size.height)
    }

    /// `frame` moved (not resized) to lie inside `area` as far as it fits.
    static func clamped(_ frame: CGRect, into area: CGRect) -> CGRect {
        CGRect(x: clamp(frame.minX, area.minX, area.maxX - frame.width),
               y: clamp(frame.minY, area.minY, area.maxY - frame.height),
               width: frame.width, height: frame.height)
    }

    /// The screen the dock belongs on: the one `home` (the frame the user
    /// last gave it) is on, by its centre, or the nearest one — while that
    /// display is unplugged, say. No home yet: the first, the main display.
    static func screen(for home: CGRect?, screens: [DockScreen]) -> DockScreen? {
        guard let home else { return screens.first }
        let centre = CGPoint(x: home.midX, y: home.midY)
        func distance(_ rect: CGRect) -> CGFloat {
            hypot(max(rect.minX - centre.x, 0, centre.x - rect.maxX), max(rect.minY - centre.y, 0, centre.y - rect.maxY))
        }
        return screens.first { $0.frame.contains(centre) }
            ?? screens.min { distance($0.frame) < distance($1.frame) }
    }

    /// A dock of `size` around its `home` (about the same centre once it is
    /// turned), kept inside `screen`; with no home yet, centred at the
    /// bottom, above the Dock. Always worked out from the home, never from
    /// the last result: sized again from its own last place, the dock crept
    /// along the screen as apps opened and closed, and stayed on the main
    /// display once its own had been unplugged for a moment.
    static func placed(size: CGSize, vertical: Bool, home: CGRect?, screen: DockScreen) -> CGRect {
        guard let home else {
            return CGRect(x: screen.visible.midX - size.width / 2, y: screen.visible.minY + edgeGap,
                          width: size.width, height: size.height)
        }
        let frame = (home.height > home.width) == vertical
            ? resized(home, to: size, vertical: vertical)
            : CGRect(x: home.midX - size.width / 2, y: home.midY - size.height / 2, width: size.width, height: size.height)
        return clamped(frame, into: screen.area)
    }

    /// The edge of `screen` (the dock's own, from `screen(for:screens:)`) it
    /// hides at: the `saved` one while that is free there, otherwise the free
    /// one nearest its home. Nil when every edge touches another display.
    static func hidingEdge(saved: DockEdge?, home: CGRect?, screen: DockScreen, screens: [DockScreen]) -> DockEdge? {
        let blocked = blockedEdges(of: screen.frame, others: screens.filter { $0 != screen }.map(\.frame))
        if let saved, !blocked.contains(saved) { return saved }
        let spot = home.map { clamped($0, into: screen.area) }
            ?? CGRect(x: screen.frame.midX, y: screen.frame.minY, width: 0, height: 0)
        return nearestEdge(of: spot, in: screen.frame, blocked: blocked)
    }

    private static func clamp(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
        high < low ? low : min(max(value, low), high)
    }
}
