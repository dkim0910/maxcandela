import Foundation

// Everything in WidgetShared/ is compiled twice: into the app and into its
// widget extension (WidgetExtension/, built by Xcode only — project.yml).
// So it may use Foundation and nothing of the app's: no AppKit, no tool
// classes.

/// Where the app leaves what its widgets show, and the names both sides use.
///
/// A widget runs in its own sandboxed process, which the system starts now
/// and then to ask for a timeline. It can reach neither the app's memory nor
/// the app's container, and the app can't reach the widget's. The one place
/// both can open is the app group's container, and that is the only thing
/// the app-groups entitlement is here for: small JSON files, written by the
/// app (WidgetFeed) and read by the widgets. Nothing in them leaves the Mac.
enum WidgetShare {
    /// macOS-style group: the team ID, then a name. Apple: "You don't need to
    /// register app groups that use this format", and macOS checks that a
    /// process opening the container is signed by that team
    /// (developer.apple.com/documentation/bundleresources/entitlements/
    /// com.apple.security.application-groups, read 2026-12-19). Written out
    /// rather than as $(TeamIdentifierPrefix): the entitlements files are
    /// also handed to codesign directly, which expands nothing.
    static let storeGroup = teamPrefix + storeBundleID
    static let teamPrefix = "YU66583SCF."
    static let storeBundleID = "com.maxcandela.MaxCandela"

    /// The group this build uses. Always the store's in a release build.
    /// A DEBUG test copy, which is given its own bundle ID so that it gets
    /// its own sandbox container, gets its own group by the same rule, so
    /// its sample figures never reach the folder the real app's widgets read
    /// (the copy's entitlements must name that group: see CLAUDE.md).
    static var appGroup: String {
        #if DEBUG
        return group(forBundleID: Bundle.main.bundleIdentifier)
        #else
        return storeGroup
        #endif
    }

    /// The group for a build with this bundle ID: the app's, or its widget
    /// extension's ("<app's>.Widgets"). Anything that isn't a renamed copy
    /// of ours gets the store's.
    static func group(forBundleID bundleID: String?) -> String {
        guard var id = bundleID, id.hasPrefix(storeBundleID + ".") else { return storeGroup }
        if id.hasSuffix(".Widgets") { id.removeLast(".Widgets".count) }
        return id == storeBundleID ? storeGroup : teamPrefix + id
    }

    /// The extension's product name: "<name>.appex" inside the app's PlugIns.
    static let extensionName = "MaxCandelaWidgets"

    /// One per widget. The raw value is WidgetKit's `kind`, which is how the
    /// system remembers a widget someone placed: never rename one.
    enum Kind: String, CaseIterable {
        case aiUsage = "com.maxcandela.widget.ai-usage"
        case system = "com.maxcandela.widget.system"
        case worldClock = "com.maxcandela.widget.world-clock"
        case timer = "com.maxcandela.widget.timer"
        case switches = "com.maxcandela.widget.switches"
        /// Switches again, as icons without names: its own entry in the
        /// widget gallery, the same switches from the same file.
        case switchIcons = "com.maxcandela.widget.switch-icons"
        case currency = "com.maxcandela.widget.currency"
        #if SWIFT_PACKAGE || MAXCANDELA_FANS
        /// Never in the App Store build (WidgetFans.swift).
        case fans = "com.maxcandela.widget.fans"
        #endif

        /// "ai-usage": the last part of the widget's link, and the name of
        /// its file.
        var shortName: String { String(rawValue.dropFirst("com.maxcandela.widget.".count)) }
        /// The kind whose file this widget reads: itself, but for the
        /// icons-only Switches.
        var source: Kind { self == .switchIcons ? .switches : self }
        var fileName: String { source.shortName + ".json" }
    }

    /// The folder in the group container. macOS returns a URL of this form
    /// for any process, entitled or not, so a value here promises nothing:
    /// reads and writes simply fail where the sandbox says no.
    static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("Library/Application Support/Widgets", isDirectory: true)
    }

    /// Stable bytes for equal values (sorted keys), so "did it change?" is a
    /// comparison of two Datas.
    static func encode<T: Encodable>(_ value: T) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .secondsSince1970
        return try? encoder.encode(value)
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) -> T? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(type, from: data)
    }

    /// False when the file couldn't be written. Atomic, so a widget never
    /// reads half a file.
    @discardableResult
    static func write(_ data: Data, kind: Kind, in folder: URL) -> Bool {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: folder.appendingPathComponent(kind.fileName), options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Nil when there is no file yet, or it isn't one of ours (an older or
    /// newer build's): the widget then shows its empty state.
    static func read<T: Decodable>(_ type: T.Type, kind: Kind, in folder: URL?) -> T? {
        guard let folder, let data = try? Data(contentsOf: folder.appendingPathComponent(kind.fileName)),
              data.count < 1 << 20 else { return nil }
        return decode(type, from: data)
    }

    // MARK: Links

    /// What a click on a widget opens: the app, with this link, which opens
    /// the MaxCandela menu. Without one the click would only "activate" a
    /// menu-bar app that has no window, and look like nothing happened.
    static func link(for kind: Kind) -> URL {
        URL(string: "maxcandela://widget/\(kind.shortName)")!
    }

    /// Pure, unit-tested. `maxcandela://widget/<anything>`.
    static func isWidgetLink(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "maxcandela" && url.host?.lowercased() == "widget"
    }
}
