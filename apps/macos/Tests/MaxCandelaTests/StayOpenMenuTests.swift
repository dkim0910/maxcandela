import AppKit
import XCTest
@testable import MaxCandela

/// Which rows leave the menu open, and when a click runs one. The clicks
/// themselves need a menu on the screen: `docs/notes/testing.md`.
final class StayOpenMenuTests: XCTestCase {
    /// Without an app object a row's action goes nowhere.
    override func setUp() { _ = NSApplication.shared }

    private func rows(of menu: NSMenu?) -> [NSMenuItem] {
        (menu?.items ?? []).flatMap { [$0] + rows(of: $0.submenu) }
    }

    /// A dialog, a window or another app can't be used under an open menu, so
    /// a row that opens one has to close it.
    func testRowsThatOpenSomethingCloseTheMenu() {
        let tools: [MenuTool] = [
            KeepAwakeTool(), TimerTool(), FocusTool(), BreaksTool(), ClipboardTool(), ScratchpadTool(),
            ColorPickerTool(), GeneratorTool(), WorldClockTool(), MonthCalendarTool(), AudioTool(), SystemTool(),
            AIUsageTool(), ScreenshotTool(), ShortcutsTool(), FileShelfTool(), ExtraDockTool(), WindowDimmerTool(),
        ]
        defer { tools.forEach { $0.shutdown() } }
        tools.forEach { $0.menuWillOpen() }
        let all = tools.flatMap { rows(of: $0.menuItem.submenu) }
        XCTAssertGreaterThan(all.filter(\.staysOpen).count, 80)
        for row in all where row.staysOpen {
            XCTAssertNotNil(row.action, row.title)
            XCTAssertNil(row.submenu, row.title)
            // "CPU — …" is a figure that hasn't been read yet.
            XCTAssertFalse(row.title.contains("…") && !row.title.contains(" — "), "\(row.title) opens something")
            XCTAssertFalse(row.title.hasPrefix("Open ") && !row.title.hasPrefix("Open with "), row.title)
        }
        let closing = Set(all.filter { !$0.staysOpen && $0.action != nil }.map(\.title))
        for title in ["Capture Screen", "Show Shelf", "Open the Shortcuts App", "Pick a Color from the Screen…"] {
            XCTAssertTrue(closing.contains(title), title)
        }
    }

    func testASecondClickOnlyCountsOnTheSameRow() {
        XCTAssertTrue(StayOpenMenu.runs(clickCount: 1, sameRowAsLast: false))
        XCTAssertTrue(StayOpenMenu.runs(clickCount: 2, sameRowAsLast: true), "on, and off again")
        XCTAssertFalse(StayOpenMenu.runs(clickCount: 2, sameRowAsLast: false), "another row moved under the pointer")
    }

    func testKeysThatChooseARow() {
        for key: UInt16 in [36, 76, 49] { XCTAssertTrue(StayOpenMenu.isChoosingKey(key, modifiers: [])) }
        XCTAssertFalse(StayOpenMenu.isChoosingKey(53, modifiers: []), "Esc closes the menu")
        XCTAssertFalse(StayOpenMenu.isChoosingKey(36, modifiers: .command))
    }

    /// With no menu open nothing waits and nothing is put off.
    func testDialogsOpenAtOnceWithNoMenu() {
        var ran = 0
        StayOpenMenu.whenClosed { ran += 1 }
        XCTAssertEqual(ran, 1)
        XCTAssertFalse(StayOpenMenu.closeFirst { ran += 1 })
        XCTAssertEqual(ran, 1, "the caller goes on by itself")
    }

    /// "Copied" is only shown: the row keeps its name, or the figure that came
    /// in meanwhile.
    func testCopiedLeavesTheTitleAlone() {
        let row = NSMenuItem(title: "UUID", action: nil, keyEquivalent: "")
        StayOpenMenu.flash("Copied", on: row)
        XCTAssertEqual(row.attributedTitle?.string, "Copied")
        XCTAssertEqual(row.title, "UUID")
        StayOpenMenu.endFlash()
        XCTAssertNil(row.attributedTitle)
        XCTAssertEqual(row.title, "UUID")
        StayOpenMenu.flash("Copied", on: row)
        row.title = "CPU — 9%"
        XCTAssertEqual(row.attributedTitle?.string, "Copied")
        StayOpenMenu.endFlash()
        XCTAssertEqual(row.title, "CPU — 9%")
    }

    /// The row that was clicked is still there afterwards, with its new tick:
    /// the menu it is in is still open.
    func testCitiesAreTickedInPlace() throws {
        let key = "com.maxcandela.worldclock.cities"
        let before = UserDefaults.standard.object(forKey: key)
        defer { UserDefaults.standard.set(before, forKey: key) }
        UserDefaults.standard.set(["London"], forKey: key)

        let tool = WorldClockTool()
        let menu = try XCTUnwrap(tool.menuItem.submenu)
        let cities = try XCTUnwrap(menu.items.last?.submenu)
        func click(_ city: String) throws -> NSMenuItem {
            let row = try XCTUnwrap(cities.items.first { $0.title == city })
            cities.performActionForItem(at: cities.index(of: row))
            return row
        }
        XCTAssertEqual(try click("Seoul").state, .on)
        XCTAssertEqual(menu.items.filter { $0.title.contains(" — ") }.count, 2)
        XCTAssertEqual(try click("London").state, .off)
        XCTAssertEqual(try click("Seoul").state, .off)
        XCTAssertEqual(menu.items.first?.title, "No cities chosen")
        XCTAssertTrue(menu.items.last?.submenu === cities)
    }

    /// "Cancel Timer" is always there, so starting one moves no row.
    func testTimerRowsStayWhereTheyAre() throws {
        let tool = TimerTool()
        defer { tool.cancelTimer(); tool.shutdown() }
        let menu = try XCTUnwrap(tool.menuItem.submenu)
        let rows = menu.items
        XCTAssertFalse(rows[0].isEnabled)
        tool.start(minutes: 5)
        XCTAssertEqual(menu.items, rows)
        XCTAssertTrue(rows[0].isEnabled)
        menu.performActionForItem(at: 0)
        XCTAssertFalse(tool.isRunning)
        XCTAssertFalse(rows[0].isEnabled)
    }
}
