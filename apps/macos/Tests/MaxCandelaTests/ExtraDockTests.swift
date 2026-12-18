import XCTest
@testable import MaxCandela

final class ExtraDockTests: XCTestCase {
    private func app(_ id: String, _ title: String) -> DockPin {
        DockPin(kind: .app, title: title, bundleID: id)
    }

    // MARK: - Contents

    func testPinnedFirstThenOpenAppsOnceEach() {
        let safari = app("com.apple.Safari", "Safari")
        let site = DockPin(kind: .website, title: "example.com", address: "https://example.com")
        let running = [DockRunningApp(bundleID: "com.apple.finder", name: "Finder"),
                       DockRunningApp(bundleID: "com.apple.Safari", name: "Safari"),
                       DockRunningApp(bundleID: "com.apple.Notes", name: "Notes"),
                       DockRunningApp(bundleID: "com.apple.finder", name: "Finder")]
        let slots = DockModel.slots(pins: [safari, site], running: running, showOpenApps: true)
        XCTAssertEqual(slots.pinned.map(\.title), ["Safari", "example.com"])
        XCTAssertEqual(slots.pinned.map(\.isRunning), [true, false], "only a running pinned app gets the dot")
        // Safari is pinned, so it isn't repeated; Finder appears once.
        XCTAssertEqual(slots.open.map(\.title), ["Finder", "Notes"])
        XCTAssertTrue(slots.open.allSatisfy(\.isRunning))

        let pinnedOnly = DockModel.slots(pins: [safari], running: running, showOpenApps: false)
        XCTAssertEqual(pinnedOnly.open, [])
    }

    func testWebsiteAddresses() {
        XCTAssertEqual(DockModel.websiteURL(from: "example.com")?.absoluteString, "https://example.com")
        XCTAssertEqual(DockModel.websiteURL(from: "  https://maxcandela.com/support/ ")?.absoluteString,
                       "https://maxcandela.com/support/")
        XCTAssertEqual(DockModel.websiteURL(from: "http://localhost:3000")?.absoluteString, "http://localhost:3000")
        for bad in ["", "not a site", "javascript:alert(1)", "file:///etc/hosts", "ftp://example.com", "intranet",
                    "mailto:me@example.com"] {
            XCTAssertNil(DockModel.websiteURL(from: bad), bad)
        }
        XCTAssertEqual(DockModel.websiteTitle(for: URL(string: "https://www.apple.com/mac/")!), "apple.com")
        XCTAssertEqual(DockModel.websiteTitle(for: URL(string: "https://github.com")!), "github.com")
    }

    func testWebsiteColourIsStable() {
        let first = DockModel.colourIndex(for: "github.com", count: 7)
        XCTAssertEqual(DockModel.colourIndex(for: "GitHub.com", count: 7), first)
        XCTAssertTrue((0..<7).contains(first))
        XCTAssertEqual(DockModel.colourIndex(for: "x", count: 0), 0)
    }

    func testReorder() {
        let pins = ["A", "B", "C", "D"].map { app("id.\($0)", $0) }
        // Dragging A to the gap after C (boundary 3) puts it third.
        let to = DockModel.destination(forBoundary: 3, from: 0)
        XCTAssertEqual(to, 2)
        XCTAssertEqual(DockModel.move(pins, id: pins[0].id, to: to).map(\.title), ["B", "C", "A", "D"])
        // Dragging D to the very front.
        XCTAssertEqual(DockModel.move(pins, id: pins[3].id, to: DockModel.destination(forBoundary: 0, from: 3))
            .map(\.title), ["D", "A", "B", "C"])
        // Out-of-range indices clamp; unknown ids change nothing.
        XCTAssertEqual(DockModel.move(pins, id: pins[1].id, to: 99).map(\.title), ["A", "C", "D", "B"])
        XCTAssertEqual(DockModel.move(pins, id: UUID(), to: 0), pins)
    }

    func testPinsSurviveARoundTrip() throws {
        let pins = [app("com.apple.Safari", "Safari"),
                    DockPin(kind: .file, title: "Projects", bookmark: Data([1, 2, 3])),
                    DockPin(kind: .website, title: "Docs", address: "https://example.com/docs")]
        let decoded = try JSONDecoder().decode([DockPin].self, from: JSONEncoder().encode(pins))
        XCTAssertEqual(decoded, pins)
    }

    // MARK: - Sizes

    func testSizeAndOffsets() {
        let icon: CGFloat = 44
        // 2 pinned + 1 open: padding, icon, gap, icon, divider room, icon, padding.
        XCTAssertEqual(DockGeometry.itemOffsets(pinned: 2, open: 1, icon: icon), [8, 58, 115])
        XCTAssertEqual(DockGeometry.size(pinned: 2, open: 1, icon: icon, vertical: false), CGSize(width: 167, height: 60))
        XCTAssertEqual(DockGeometry.size(pinned: 2, open: 1, icon: icon, vertical: true), CGSize(width: 60, height: 167))
        // No divider without both kinds.
        XCTAssertEqual(DockGeometry.itemOffsets(pinned: 0, open: 2, icon: icon), [8, 58])
        // Padding, three icons, two gaps, padding. Typed and summed on its own line:
        // as one literal expression inside XCTAssertEqual, CI's compiler gave up
        // type-checking it ("unable to type-check this expression in reasonable time").
        let threePinned: CGFloat = 8 + 3 * icon + 2 * 6 + 8
        XCTAssertEqual(DockGeometry.size(pinned: 3, open: 0, icon: icon, vertical: false).width, threePinned)
        // Empty: long enough for the hint, and never upright.
        XCTAssertEqual(DockGeometry.size(pinned: 0, open: 0, icon: icon, vertical: true),
                       CGSize(width: DockGeometry.emptyLength, height: 60))
    }

    func testHowToSaysWhatToAddAndHowToRemoveAndHide() {
        for shortcut in [false, true] {
            let text = ExtraDockTool.helpText(shortcut: shortcut)
            for needed in ["apps, folders, files and websites", "Add App…", "Add Folder or File…", "Add Website…",
                           "Keep in Dock", "Remove from Dock", "handle", "Hide Extra Dock", "Show Extra Dock"] {
                XCTAssertTrue(text.contains(needed), "how-to lacks “\(needed)”")
            }
            XCTAssertEqual(text.contains("⌃⌥⌘D"), shortcut)
        }
    }

    func testWhereThePinnedPartEnds() {
        let icon: CGFloat = 44
        // Offsets 8, 58 | 115: the divider sits between 102 and 115.
        XCTAssertEqual(DockGeometry.pinnedEnd(pinned: 2, open: 1, icon: icon), 108.5)
        // Nothing pinned: the middle of the first icon.
        XCTAssertEqual(DockGeometry.pinnedEnd(pinned: 0, open: 3, icon: icon), 30)
        // Nothing open: just past the last pinned icon.
        XCTAssertEqual(DockGeometry.pinnedEnd(pinned: 2, open: 0, icon: icon), 108)
    }

    func testDropBoundary() {
        let icon: CGFloat = 44
        // Icons start at 8, 58, 108; the gaps sit around 5, 55, 105, 155.
        XCTAssertEqual(DockGeometry.pinnedBoundary(at: 0, pinned: 3, icon: icon), 0)
        XCTAssertEqual(DockGeometry.pinnedBoundary(at: 20, pinned: 3, icon: icon), 0)
        XCTAssertEqual(DockGeometry.pinnedBoundary(at: 40, pinned: 3, icon: icon), 1)
        XCTAssertEqual(DockGeometry.pinnedBoundary(at: 100, pinned: 3, icon: icon), 2)
        XCTAssertEqual(DockGeometry.pinnedBoundary(at: 150, pinned: 3, icon: icon), 3)
        // Over the open apps a drop appends to the pinned ones.
        XCTAssertEqual(DockGeometry.pinnedBoundary(at: 400, pinned: 3, icon: icon), 3)
        XCTAssertEqual(DockGeometry.pinnedBoundary(at: 30, pinned: 0, icon: icon), 0)
    }

    // MARK: - Edges

    private let main = CGRect(x: 0, y: 0, width: 1728, height: 1117)

    func testEdgesTouchingAnotherScreenAreBlocked() {
        let right = CGRect(x: 1728, y: 0, width: 2560, height: 1440)
        let below = CGRect(x: 200, y: -1080, width: 1920, height: 1080)
        XCTAssertEqual(DockGeometry.blockedEdges(of: main, others: [right]), [.right])
        XCTAssertEqual(DockGeometry.blockedEdges(of: main, others: [below]), [.bottom])
        XCTAssertEqual(DockGeometry.blockedEdges(of: right, others: [main]), [.left])
        // A screen beside but not overlapping vertically doesn't block.
        let offset = CGRect(x: 1728, y: 2000, width: 1000, height: 800)
        XCTAssertEqual(DockGeometry.blockedEdges(of: main, others: [offset]), [])
    }

    func testNearestFreeEdge() {
        let nearLeft = CGRect(x: 30, y: 500, width: 60, height: 300)
        XCTAssertEqual(DockGeometry.nearestEdge(of: nearLeft, in: main, blocked: []), .left)
        XCTAssertEqual(DockGeometry.nearestEdge(of: nearLeft, in: main, blocked: [.left]), .bottom)
        let nearRight = CGRect(x: 1600, y: 600, width: 60, height: 300)
        XCTAssertEqual(DockGeometry.nearestEdge(of: nearRight, in: main, blocked: []), .right)
        let low = CGRect(x: 800, y: 10, width: 300, height: 60)
        XCTAssertEqual(DockGeometry.nearestEdge(of: low, in: main, blocked: []), .bottom)
        XCTAssertNil(DockGeometry.nearestEdge(of: low, in: main, blocked: [.bottom, .left, .right]))
    }

    func testSnappingHidingAndTheRevealStrip() {
        let visible = CGRect(x: 0, y: 70, width: 1728, height: 1010) // above the Dock, below the menu bar
        let size = CGSize(width: 300, height: 60)
        let bottom = DockGeometry.snapped(size: size, near: CGRect(x: 700, y: 400, width: 300, height: 60),
                                          to: .bottom, screen: main, visible: visible)
        XCTAssertEqual(bottom, CGRect(x: 700, y: 4, width: 300, height: 60))
        // Kept inside the screen along the edge.
        let farRight = DockGeometry.snapped(size: size, near: CGRect(x: 1700, y: 400, width: 300, height: 60),
                                            to: .bottom, screen: main, visible: visible)
        XCTAssertEqual(farRight.maxX, 1728 - DockGeometry.edgeGap)
        // Upright at the right, never under the menu bar.
        let upright = CGSize(width: 60, height: 300)
        let right = DockGeometry.snapped(size: upright, near: CGRect(x: 1600, y: 1000, width: 60, height: 300),
                                         to: .right, screen: main, visible: visible)
        XCTAssertEqual(right.maxX, 1728 - DockGeometry.edgeGap)
        XCTAssertLessThanOrEqual(right.maxY, visible.maxY)

        // Hidden: entirely past the edge.
        XCTAssertLessThan(DockGeometry.hidden(bottom, edge: .bottom).maxY, main.minY)
        XCTAssertGreaterThan(DockGeometry.hidden(right, edge: .right).minX, main.maxX)
        let left = DockGeometry.snapped(size: upright, near: right, to: .left, screen: main, visible: visible)
        XCTAssertLessThan(DockGeometry.hidden(left, edge: .left).maxX, main.minX)

        // The pointer pressed against the bottom edge under the dock calls it
        // back; beside the dock, or a little above the edge, it doesn't.
        let zone = DockGeometry.revealZone(for: bottom, edge: .bottom, screen: main)
        XCTAssertTrue(zone.contains(CGPoint(x: 850, y: 0)))
        XCTAssertFalse(zone.contains(CGPoint(x: 600, y: 0)))
        XCTAssertFalse(zone.contains(CGPoint(x: 850, y: 10)))
        let rightZone = DockGeometry.revealZone(for: right, edge: .right, screen: main)
        XCTAssertTrue(rightZone.contains(CGPoint(x: 1727, y: right.midY)))
    }

    func testResizing() {
        let frame = CGRect(x: 100, y: 100, width: 200, height: 60)
        XCTAssertEqual(DockGeometry.resized(frame, to: CGSize(width: 300, height: 60), vertical: false),
                       CGRect(x: 50, y: 100, width: 300, height: 60))
        let upright = CGRect(x: 100, y: 100, width: 60, height: 200)
        XCTAssertEqual(DockGeometry.resized(upright, to: CGSize(width: 60, height: 300), vertical: true),
                       CGRect(x: 100, y: 50, width: 60, height: 300))
    }

    // MARK: - Where it lives

    /// Above the Dock, below the menu bar.
    private var laptop: DockScreen {
        DockScreen(frame: main, visible: CGRect(x: 0, y: 70, width: 1728, height: 1010))
    }
    /// A display to the right of it.
    private var second: DockScreen {
        DockScreen(frame: CGRect(x: 1728, y: 0, width: 2560, height: 1440),
                   visible: CGRect(x: 1728, y: 0, width: 2560, height: 1415))
    }

    func testPlacedWithoutAHomeOrHangingOffTheEdge() {
        let size = CGSize(width: 200, height: 60)
        XCTAssertEqual(DockGeometry.placed(size: size, vertical: false, home: nil, screen: laptop),
                       CGRect(x: 764, y: 74, width: 200, height: 60), "centred above the Dock")
        let pulled = DockGeometry.placed(size: size, vertical: false,
                                         home: CGRect(x: 1600, y: 500, width: 200, height: 60), screen: laptop)
        XCTAssertEqual(pulled.maxX, 1728)
        // Beside the Dock, below the visible area: dragging allows it, so it stays.
        let corner = CGRect(x: 10, y: 4, width: 200, height: 60)
        XCTAssertEqual(DockGeometry.placed(size: size, vertical: false, home: corner, screen: laptop), corner)
    }

    func testTheDockComesBackToItsPlaceHoweverManyAppsAreOpen() {
        // Put by the user with twenty icons on it; three open right after login.
        for home in [CGRect(x: 355, y: 300, width: 1017, height: 60), CGRect(x: 0, y: 4, width: 1017, height: 60)] {
            let small = DockGeometry.placed(size: CGSize(width: 467, height: 60), vertical: false, home: home, screen: laptop)
            XCTAssertEqual(small.midX, home.midX)
            XCTAssertEqual(DockGeometry.placed(size: home.size, vertical: false, home: home, screen: laptop), home)
        }
    }

    func testADockOnAnUnpluggedDisplayReturnsWithIt() {
        let home = CGRect(x: 3000, y: 900, width: 300, height: 60)
        XCTAssertEqual(DockGeometry.screen(for: home, screens: [laptop, second]), second)
        // Unplugged: on the display that is left, wholly inside it.
        XCTAssertEqual(DockGeometry.screen(for: home, screens: [laptop]), laptop)
        let away = DockGeometry.placed(size: home.size, vertical: false, home: home, screen: laptop)
        XCTAssertTrue(laptop.area.contains(away))
        // Back: where it was.
        XCTAssertEqual(DockGeometry.placed(size: home.size, vertical: false, home: home, screen: second), home)
        XCTAssertEqual(DockGeometry.screen(for: nil, screens: [laptop, second]), laptop)
        XCTAssertNil(DockGeometry.screen(for: home, screens: []))
    }

    func testTheHidingEdgeIsJudgedOnTheDocksOwnDisplay() {
        // Hidden at the far side of the second display. That side of the main
        // display touches the second one, which must not count.
        let home = CGRect(x: 4224, y: 600, width: 60, height: 300)
        let screens = [laptop, second]
        XCTAssertEqual(DockGeometry.hidingEdge(saved: .right, home: home, screen: second, screens: screens), .right)
        XCTAssertEqual(DockGeometry.hidingEdge(saved: .right, home: nil, screen: laptop, screens: screens), .bottom)
        // Unplugged, the saved edge is free on the display that is left.
        XCTAssertEqual(DockGeometry.hidingEdge(saved: .right, home: home, screen: laptop, screens: [laptop]), .right)
        XCTAssertEqual(DockGeometry.hidingEdge(saved: nil, home: home, screen: second, screens: screens), .right)
    }

    func testThingsInTheTrashCountAsGone() {
        XCTAssertTrue(DockModel.isInTrash(URL(fileURLWithPath: "/Users/me/.Trash/Plans")))
        XCTAssertTrue(DockModel.isInTrash(URL(fileURLWithPath: "/Volumes/Disk/.Trashes/501/Plans")))
        XCTAssertFalse(DockModel.isInTrash(URL(fileURLWithPath: "/Users/me/Trash/Plans")))
    }

    func testExtraDockIsGroupedAndPro() {
        XCTAssertEqual(MenuGroup.group(forToolNamed: "ExtraDockTool"), .windows)
        XCTAssertTrue(ExtraDockTool().isPro)
    }
}
