import AppKit
import XCTest
@testable import MaxCandela

/// Search Tools: what it finds in the menu, and the order it lists it in.
final class MenuSearchTests: XCTestCase {

    // MARK: - Matching and ranking

    private let paths: [[String]] = [
        ["Turn Boost On"],
        ["Clipboard", "UPPERCASE"],
        ["Clipboard", "Search History… ⌃⌥⌘V"],
        ["Options", "Boost Only In", "Safari"],
        ["World Clock", "Zürich"],
        ["Generate", "Password"],
    ]

    private func titles(_ query: String) -> [String] {
        MenuSearch.search(query, in: paths).map { paths[$0].last ?? "" }
    }

    func testEmptyQueryListsToolRowsInMenuOrder() {
        // Everything but the three-level setting value (Options ▸ Boost Only In ▸ Safari).
        XCTAssertEqual(MenuSearch.search("", in: paths), [0, 1, 2, 4, 5])
        XCTAssertEqual(MenuSearch.search("   ", in: paths), [0, 1, 2, 4, 5])
        // …which typing still finds.
        XCTAssertEqual(titles("safari"), ["Safari"])
    }

    func testCaseAndAccentsAreIgnored() {
        XCTAssertEqual(titles("uppercase"), ["UPPERCASE"])
        XCTAssertEqual(titles("zurich"), ["Zürich"])
        XCTAssertEqual(titles("ZÜR"), ["Zürich"])
    }

    func testEveryWordMustMatchSomewhereInThePath() {
        // "clipboard" is only in the parent, "upper" only in the title.
        XCTAssertEqual(titles("clipboard upper"), ["UPPERCASE"])
        XCTAssertEqual(titles("upper clipboard"), ["UPPERCASE"])
        XCTAssertEqual(titles("clipboard password"), [])
        XCTAssertEqual(titles("nothing like this"), [])
    }

    func testTitleMatchesOutrankPathMatches() {
        // "Turn Boost On" has it in its title; Safari only via its parents.
        XCTAssertEqual(titles("boost"), ["Turn Boost On", "Safari"])
        // Both Clipboard rows match through their parent only; a row whose own
        // title starts with the query beats them, though it comes later.
        let ranked = MenuSearch.search("clipboard", in: paths + [["Clipboard Manager"]])
        XCTAssertEqual(ranked, [paths.count, 1, 2])
    }

    func testRankTiers() {
        XCTAssertEqual(MenuSearch.rank(path: ["Turn Boost On"], query: "turn bo"), 0)
        XCTAssertEqual(MenuSearch.rank(path: ["Turn Boost On"], query: "boost"), 1)
        XCTAssertEqual(MenuSearch.rank(path: ["Turn Boost On"], query: "oost"), 2)
        XCTAssertEqual(MenuSearch.rank(path: ["Options", "Boost Only In", "Safari"], query: "only"), 3)
        XCTAssertNil(MenuSearch.rank(path: ["Turn Boost On"], query: "warmth"))
    }

    func testTiesKeepMenuOrder() {
        let tied: [[String]] = [["Timer", "5 Minutes"], ["Keep Awake", "30 Minutes"], ["Focus", "25 Minutes"]]
        XCTAssertEqual(MenuSearch.search("minutes", in: tied), [0, 1, 2])
    }

    func testDisplayTitleCollapsesPadding() {
        XCTAssertEqual(MenuSearch.displayTitle("Open Scratchpad…   ⌃⌥⌘N"), "Open Scratchpad… ⌃⌥⌘N")
        XCTAssertEqual(MenuSearch.displayTitle("  Quit  "), "Quit")
    }

    // MARK: - Indexing a menu

    private final class Target: NSObject {
        @objc func act(_ sender: Any?) {}
    }

    func testIndexWalksSubmenusAndSkipsWhatCannotBeRun() {
        let target = Target()
        func row(_ title: String) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: #selector(Target.act(_:)), keyEquivalent: "")
            item.target = target
            return item
        }
        let menu = NSMenu()
        menu.addItem(.sectionHeader(title: "Display"))
        menu.addItem(row("Turn Boost On"))
        menu.addItem(NSMenuItem(title: "Info line", action: nil, keyEquivalent: ""))  // no action
        let slider = row("Slider")
        slider.view = NSView()
        menu.addItem(slider)
        menu.addItem(.separator())

        let clipboard = NSMenuItem(title: "Clipboard", action: nil, keyEquivalent: "")
        let clipboardMenu = NSMenu()
        clipboardMenu.addItem(row("UPPERCASE"))
        clipboardMenu.addItem(row("Search History…   ⌃⌥⌘V"))
        clipboard.submenu = clipboardMenu
        menu.addItem(clipboard)

        // A Pro tool hidden while locked, with its "— Pro" stand-in shown.
        let locked = NSMenuItem(title: "Screenshot", action: nil, keyEquivalent: "")
        let lockedMenu = NSMenu()
        lockedMenu.addItem(row("Capture Region"))
        locked.submenu = lockedMenu
        locked.isHidden = true
        menu.addItem(locked)
        menu.addItem(row("Screenshot — Pro"))

        // A hand-enabled submenu: its disabled row is left out.
        let calendar = NSMenuItem(title: "Calendar", action: nil, keyEquivalent: "")
        let calendarMenu = NSMenu()
        calendarMenu.autoenablesItems = false
        let off = row("Show Week Numbers")
        off.isEnabled = false
        calendarMenu.addItem(off)
        calendarMenu.addItem(row("Today"))
        calendar.submenu = calendarMenu
        menu.addItem(calendar)

        let search = row("Search Tools…")
        menu.addItem(search)

        let entries = MenuSearch.index(menu, excluding: [ObjectIdentifier(search)])
        XCTAssertEqual(entries.map(\.path), [
            ["Turn Boost On"],
            ["Clipboard", "UPPERCASE"],
            ["Clipboard", "Search History… ⌃⌥⌘V"],
            ["Screenshot — Pro"],
            ["Calendar", "Today"],
        ])
        XCTAssertTrue(entries[1].item === clipboardMenu.item(at: 0))
    }

    func testAutoEnabledRowNeedsATargetThatResponds() {
        // `target` is weak, so both objects are held here for the duration.
        let stranger = NSObject()  // does not implement act(_:)
        let target = Target()
        let menu = NSMenu()
        let item = NSMenuItem(title: "Orphan", action: #selector(Target.act(_:)), keyEquivalent: "")
        item.target = stranger
        menu.addItem(item)
        XCTAssertFalse(MenuSearch.isEnabled(item))
        item.target = target
        XCTAssertTrue(MenuSearch.isEnabled(item))
        // A hand-enabled menu is taken at its word.
        menu.autoenablesItems = false
        item.isEnabled = false
        XCTAssertFalse(MenuSearch.isEnabled(item))
    }
}
