import AppKit

/// What "Search Tools…" searches: every row of the status menu that does
/// something, found by walking the live menu, and the ranking of those rows
/// against what the user typed.
///
/// The menu is the source of truth on purpose. A separate list of commands
/// would drift from it the first time a tool gained a row; walking the menu
/// means whatever the menu can do, search can do — including the "— Pro" rows
/// that open the paywall, which then behave exactly as they do in the menu.
enum MenuSearch {
    /// One runnable row, and where it sits: `["Clipboard", "UPPERCASE"]`.
    struct Entry {
        let item: NSMenuItem
        let path: [String]
        var title: String { path.last ?? "" }
    }

    // MARK: - Indexing the menu

    /// Every enabled, visible row with an action, in menu order, descending
    /// into submenus. Left out: separators, section headers, rows hosting a
    /// view (the sliders, the calendar grid), the submenu rows themselves
    /// (their children are listed instead), anything hidden or under a hidden
    /// row, and the rows in `excluding` (the search row itself).
    ///
    /// Deliberately does not call `NSMenu.update()`: that fires
    /// `menuNeedsUpdate`, which for Bluetooth starts a scan and for the
    /// calendar loads events — work the user asked for by opening *that*
    /// submenu, not by searching. Enablement is worked out the way an
    /// auto-enabling menu does it instead (`isEnabled`).
    static func index(_ menu: NSMenu, excluding: Set<ObjectIdentifier> = [],
                      isEnabled: (NSMenuItem) -> Bool = isEnabled) -> [Entry] {
        var entries: [Entry] = []
        walk(menu, parents: [], excluding: excluding, isEnabled: isEnabled, into: &entries)
        return entries
    }

    private static func walk(_ menu: NSMenu, parents: [String], excluding: Set<ObjectIdentifier>,
                             isEnabled: (NSMenuItem) -> Bool, into entries: inout [Entry]) {
        for item in menu.items {
            guard !item.isSeparatorItem, !item.isSectionHeader, !item.isHidden,
                  !excluding.contains(ObjectIdentifier(item)) else { continue }
            let title = displayTitle(item.title)
            if let submenu = item.submenu {
                // A submenu row opens whenever it is visible, auto-enabled or
                // not — unless its menu enables rows by hand and this one is off.
                guard menu.autoenablesItems || item.isEnabled, !title.isEmpty else { continue }
                walk(submenu, parents: parents + [title], excluding: excluding,
                     isEnabled: isEnabled, into: &entries)
                continue
            }
            guard item.view == nil, item.action != nil, !title.isEmpty, isEnabled(item) else { continue }
            entries.append(Entry(item: item, path: parents + [title]))
        }
    }

    /// Whether the menu would draw this row enabled. A menu that enables its
    /// rows by hand (`autoenablesItems == false`) says so in `isEnabled`;
    /// otherwise AppKit's rule applies: the row's target — or, with no
    /// target, whatever in the responder chain answers the action — must
    /// respond to the action, and may veto it in `validateMenuItem`.
    static func isEnabled(_ item: NSMenuItem) -> Bool {
        if let menu = item.menu, !menu.autoenablesItems { return item.isEnabled }
        guard let action = item.action else { return false }
        let target = item.target
            ?? NSApplication.shared.target(forAction: action, to: nil, from: item) as AnyObject?
        guard let target, target.responds(to: action) else { return false }
        if let validator = target as? NSMenuItemValidation {
            return validator.validateMenuItem(item)
        }
        return true
    }

    /// The title as one line: some rows pad a shortcut onto their title with
    /// runs of spaces ("Open Scratchpad…   ⌃⌥⌘N"), which read as gaps
    /// mid-path. Pure, unit-tested.
    static func displayTitle(_ title: String) -> String {
        title.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    // MARK: - Ranking

    /// Case- and accent-blind form of a string, for comparing only.
    static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
    }

    /// How well a row matches, lower is better, or nil for no match. Every
    /// word typed must appear somewhere in the path; then, best first:
    ///  0 — the row's own title starts with what was typed;
    ///  1 — every word typed starts a word of the title;
    ///  2 — every word typed is inside the title;
    ///  3 — the words only match across the path (e.g. "clipboard upper").
    /// Pure, unit-tested.
    static func rank(path: [String], query: String) -> Int? {
        let words = normalize(query).split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return 3 }
        let parts = path.map(normalize)
        guard let title = parts.last,
              words.allSatisfy({ word in parts.contains { $0.contains(word) } })
        else { return nil }
        if title.hasPrefix(words.joined(separator: " ")) { return 0 }
        let titleWords = title.split { !$0.isLetter && !$0.isNumber }
        if words.allSatisfy({ word in titleWords.contains { $0.hasPrefix(word) } }) { return 1 }
        if words.allSatisfy({ title.contains($0) }) { return 2 }
        return 3
    }

    /// Deepest path an empty query lists. Rows three levels down are setting
    /// values — Warmth Schedule ▸ Starts ▸ 4 PM, Options ▸ Boost Only In ▸
    /// an app — and listed with no query they buried the tools under sixteen
    /// schedule hours (seen on screen, 2026-12-13). Typing still finds them.
    static let emptyQueryMaxDepth = 2

    /// The indices of `paths` that match `query`, best first; ties keep menu
    /// order, so the Display rows lead and a tool's rows stay together. An
    /// empty query lists every row up to `emptyQueryMaxDepth`, in menu order.
    /// Pure, unit-tested.
    static func search(_ query: String, in paths: [[String]]) -> [Int] {
        let browsing = normalize(query).allSatisfy(\.isWhitespace)
        var matches: [(index: Int, rank: Int)] = []
        for (index, path) in paths.enumerated() {
            if browsing && path.count > emptyQueryMaxDepth { continue }
            if let rank = rank(path: path, query: query) { matches.append((index, rank)) }
        }
        matches.sort { $0.rank != $1.rank ? $0.rank < $1.rank : $0.index < $1.index }
        return matches.map(\.index)
    }
}
