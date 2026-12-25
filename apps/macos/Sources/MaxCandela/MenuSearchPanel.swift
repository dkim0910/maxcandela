import AppKit
import Carbon.HIToolbox

/// The "Search Tools…" window: type to filter every action in the menu,
/// ↑/↓ to move, Return to run, Escape to close.
///
/// It sits *beside* the menu, never instead of it. With 29 tools the flat
/// menu is ~1,020 pt and scrolls even on a 16″ screen; search reaches any row in a
/// few keystrokes without changing what the menu looks like — and the menu
/// stays the one path App Review has seen to Quit and Restore Purchases.
///
/// The chosen row is run only after this window has gone, so a row that
/// opens a dialog (the paywall, Change Shortcut…) never opens it underneath a
/// floating panel.
final class MenuSearchPanel: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSWindowDelegate {
    /// Opt-in global shortcut, like every other one in the app: a chord that
    /// is on out of the box can shadow the same chord in the front app.
    static let shortcut = Shortcut(keyCode: UInt32(kVK_Space),
                                   carbonModifiers: Shortcut.standard.carbonModifiers,
                                   display: "⌃⌥⌘Space")

    private let panel: NSPanel
    private let search = NSSearchField()
    private let table = NSTableView()
    private var entries: [MenuSearch.Entry] = []
    private var rows: [Int] = []

    private let index: () -> [MenuSearch.Entry]
    private let onRun: (MenuSearch.Entry) -> Void

    /// `index` is called each time the window opens, after the caller has
    /// brought the menu up to date; `onRun` gets the chosen row once the
    /// window is closed.
    init(index: @escaping () -> [MenuSearch.Entry], onRun: @escaping (MenuSearch.Entry) -> Void) {
        self.index = index
        self.onRun = onRun
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 500, height: 420),
                        styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                        backing: .buffered, defer: false)
        super.init()

        panel.title = "Search Tools"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.minSize = NSSize(width: 360, height: 240)

        search.placeholderString = "Search every tool and setting"
        search.delegate = self
        search.translatesAutoresizingMaskIntoConstraints = false

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("entry"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.rowHeight = 26
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(runSelected)
        table.style = .inset

        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(search)
        content.addSubview(scroll)
        NSLayoutConstraint.activate([
            search.topAnchor.constraint(equalTo: content.safeAreaLayoutGuide.topAnchor, constant: 10),
            search.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 12),
            search.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -12),
            scroll.topAnchor.constraint(equalTo: search.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        panel.contentView = content
    }

    var isKey: Bool { panel.isKeyWindow }

    func show() {
        entries = index()
        search.stringValue = ""
        reload()
        panel.center()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(search)
    }

    func close() { panel.orderOut(nil) }

    #if DEBUG
    /// Above the backdrop of the App Store preview (`PreviewFilm`).
    func raiseForFilm(_ level: NSWindow.Level) { panel.level = level }
    #endif

    private func reload() {
        rows = MenuSearch.search(search.stringValue, in: entries.map(\.path))
        table.reloadData()
        if !rows.isEmpty {
            table.selectRowIndexes([0], byExtendingSelection: false)
            table.scrollRowToVisible(0)
        }
    }

    // MARK: - Actions

    @objc private func runSelected() {
        guard rows.indices.contains(table.selectedRow) else { return }
        let entry = entries[rows[table.selectedRow]]
        close()
        // Next turn of the run loop: the window is gone before the row runs.
        DispatchQueue.main.async { [onRun] in onRun(entry) }
    }

    /// A launcher that lingers after the user clicks elsewhere is in the way.
    func windowDidResignKey(_ notification: Notification) { close() }

    // MARK: - Table

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("cell")
        let cell = tableView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView ?? Self.makeCell(id)
        let entry = entries[rows[row]]
        cell.imageView?.image = entry.item.image
        cell.textField?.attributedStringValue = Self.pathText(entry.path)
        cell.toolTip = entry.item.toolTip
        return cell
    }

    private static func makeCell(_ id: NSUserInterfaceItemIdentifier) -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = id
        let image = NSImageView()
        image.translatesAutoresizingMaskIntoConstraints = false
        image.contentTintColor = .secondaryLabelColor
        let text = NSTextField(labelWithString: "")
        text.translatesAutoresizingMaskIntoConstraints = false
        text.lineBreakMode = .byTruncatingHead
        cell.addSubview(image)
        cell.addSubview(text)
        cell.imageView = image
        cell.textField = text
        NSLayoutConstraint.activate([
            image.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
            image.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            image.widthAnchor.constraint(equalToConstant: 16),
            image.heightAnchor.constraint(equalToConstant: 16),
            text.leadingAnchor.constraint(equalTo: image.trailingAnchor, constant: 8),
            text.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
            text.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    /// "Clipboard ▸ UPPERCASE", with where-it-lives in secondary colour so
    /// the row's own title reads first. Truncated from the head, so a long
    /// path loses its parents before it loses the title.
    private static func pathText(_ path: [String]) -> NSAttributedString {
        let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let text = NSMutableAttributedString()
        for parent in path.dropLast() {
            text.append(NSAttributedString(string: "\(parent) ▸ ", attributes: [
                .font: font, .foregroundColor: NSColor.secondaryLabelColor]))
        }
        text.append(NSAttributedString(string: path.last ?? "", attributes: [
            .font: font, .foregroundColor: NSColor.labelColor]))
        return text
    }

    // MARK: - Search field

    func controlTextDidChange(_ obj: Notification) { reload() }

    /// The search field keeps the keyboard focus, so the arrow keys, Return
    /// and Escape are handed to the list from here.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveDown(_:)):
            move(by: 1)
        case #selector(NSResponder.moveUp(_:)):
            move(by: -1)
        case #selector(NSResponder.insertNewline(_:)):
            runSelected()
        case #selector(NSResponder.cancelOperation(_:)):
            close()
        default:
            return false
        }
        return true
    }

    private func move(by delta: Int) {
        guard !rows.isEmpty else { return }
        let index = max(0, min(rows.count - 1, table.selectedRow + delta))
        table.selectRowIndexes([index], byExtendingSelection: false)
        table.scrollRowToVisible(index)
    }
}
