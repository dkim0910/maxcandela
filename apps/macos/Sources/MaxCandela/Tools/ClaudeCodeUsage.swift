import Foundation

// MARK: - Claude Code on this Mac
//
// Claude Code writes every reply it receives to a JSON-lines log in the
// `.claude` folder of the user's home folder:
//   projects/<project>/<session>.jsonl
//   projects/<project>/<session>/subagents/<agent>.jsonl
// A reply's line has `"type":"assistant"`, a `timestamp` (ISO 8601, UTC) and
// `message.{id, usage{input_tokens, cache_creation_input_tokens,
// cache_read_input_tokens, output_tokens}}`.
//
// Unlike everything else in AI Usage this is NOT a documented API: it is
// Claude Code's own log, so it is read leniently — a line that doesn't parse,
// or lacks a field, is skipped rather than failing the report. Seen in real
// logs on 2026-12-14: one reply is written as several lines (one per content
// block) carrying the same message id, almost always with identical usage;
// a resumed session repeats earlier replies in a new file; and timestamps are
// not in order within a file. Hence: one count per message id across all
// files (the largest figure seen for each field), and every line is judged
// by its own timestamp.
//
// The logs hold no plan limit: they count tokens and say nothing about a
// percentage. The Pro / Max session and weekly limits come from somewhere
// else — Claude Code's status line, once the user has set that up — and are
// read by ClaudePlanLimits, then shown above the token rows.

/// One reply's tokens.
struct ClaudeCodeReply: Equatable {
    var date: Date
    /// Uncached input, cache writes and cache reads together.
    var input: Double
    var output: Double
}

/// The replies seen so far, one per message id. Pure; unit-tested.
struct ClaudeCodeTally {
    private(set) var replies: [String: ClaudeCodeReply] = [:]
    private let dates: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    /// The byte pattern a reply's line always contains; lines without it are
    /// skipped unparsed (most of the log is request bodies and tool output).
    static let needle = Data(#""output_tokens""#.utf8)

    /// Reads one log line. Anything but an assistant reply with usage is ignored.
    mutating func add(line: Data) {
        guard let fields = ClaudeCodeLine.fields(in: line) else { return }
        record(type: fields.type, timestamp: fields.timestamp, id: fields.id, usage: fields.usage)
    }

    /// The same, from a fully parsed line — the slow reference path the
    /// tests hold `add(line:)` to.
    mutating func add(object: [String: Any]) {
        let message = JSON.dict(object["message"])
        record(type: object["type"] as? String, timestamp: object["timestamp"] as? String,
               id: message?["id"] as? String, usage: JSON.dict(message?["usage"]))
    }

    private mutating func record(type: String?, timestamp: String?, id: String?, usage: [String: Any]?) {
        guard type == "assistant", let id, !id.isEmpty, let usage, let stamp = timestamp,
              let date = Self.utcDate(stamp) ?? dates.date(from: stamp) ?? AIUsagePeriod.parseDate(stamp)
        else { return }
        let input = (JSON.number(usage["input_tokens"]) ?? 0)
            + (JSON.number(usage["cache_creation_input_tokens"]) ?? 0)
            + (JSON.number(usage["cache_read_input_tokens"]) ?? 0)
        let output = JSON.number(usage["output_tokens"]) ?? 0
        if var seen = replies[id] {
            seen.date = min(seen.date, date)
            seen.input = max(seen.input, input)
            seen.output = max(seen.output, output)
            replies[id] = seen
        } else {
            replies[id] = ClaudeCodeReply(date: date, input: input, output: output)
        }
    }

    /// "2026-12-13T08:21:59.364Z" — the shape every Claude Code timestamp has —
    /// read without a formatter: ISO8601DateFormatter took 35 µs a line, 2.8 s
    /// of a first read (measured 2026-12-14). Nil for any other shape, which
    /// then goes to the formatter.
    static func utcDate(_ text: String) -> Date? {
        var text = text
        return text.withUTF8 { bytes -> Date? in
            let count = bytes.count
            guard count >= 20, bytes[4] == 0x2D, bytes[7] == 0x2D, bytes[10] == 0x54,
                  bytes[13] == 0x3A, bytes[16] == 0x3A, bytes[count - 1] == 0x5A else { return nil }
            func number(_ from: Int, _ to: Int) -> Int? {
                var value = 0
                for index in from..<to {
                    let digit = Int(bytes[index]) - 48
                    guard (0...9).contains(digit) else { return nil }
                    value = value * 10 + digit
                }
                return value
            }
            guard let year = number(0, 4), let month = number(5, 7), let day = number(8, 10),
                  let hour = number(11, 13), let minute = number(14, 16), let second = number(17, 19),
                  (1...12).contains(month), (1...31).contains(day), hour < 24, minute < 60, second < 61
            else { return nil }
            var fraction = 0.0
            if count > 20 {
                // More than 18 digits would overflow `number`.
                guard bytes[19] == 0x2E, count > 21, count <= 39, let digits = number(20, count - 1) else { return nil }
                fraction = Double(digits) / pow(10, Double(count - 21))
            } else if bytes[19] != 0x5A {
                return nil
            }
            // Days since 1970-01-01 (Howard Hinnant's days_from_civil).
            let y = month <= 2 ? year - 1 : year
            let era = (y >= 0 ? y : y - 399) / 400
            let yearOfEra = y - era * 400
            let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
            let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
            let days = era * 146_097 + dayOfEra - 719_468
            let seconds = Double(days * 86_400 + hour * 3600 + minute * 60 + second) + fraction
            return Date(timeIntervalSince1970: seconds)
        }
    }

    /// Forgets replies older than `cutoff`, so memory stays bounded.
    mutating func prune(before cutoff: Date) {
        replies = replies.filter { $0.value.date >= cutoff }
    }

    struct Totals: Equatable {
        var input: Double = 0
        var output: Double = 0
        var replies = 0
        var all: Double { input + output }
    }

    func totals(since start: Date) -> Totals {
        var totals = Totals()
        for reply in replies.values where reply.date >= start {
            totals.input += reply.input
            totals.output += reply.output
            totals.replies += 1
        }
        return totals
    }

    /// The token rows from the logs and, when the status line has saved them
    /// (`limits`), the plan's limits above — which then also lead the row
    /// and the menu-bar figure while a window is running.
    func report(now: Date, limits: ClaudePlanLimits? = nil) -> AIUsageReport {
        let hour = totals(since: now.addingTimeInterval(-3600))
        let fiveHours = totals(since: now.addingTimeInterval(-5 * 3600))
        let week = totals(since: now.addingTimeInterval(-ClaudeCodeLogReader.window))
        func tokens(_ totals: Totals) -> String {
            "\(AIFormat.count(totals.input)) in · \(AIFormat.count(totals.output)) out"
        }
        let headline = "\(AIFormat.count(hour.all)) last hour · \(AIFormat.count(week.all)) in 7 days"
        let rows = [
            "Last hour — \(tokens(hour))",
            "Last 5 hours — \(tokens(fiveHours))",
            "Last 7 days — \(tokens(week))",
            "Replies in 7 days — \(AIFormat.grouped(Double(week.replies)))",
        ]
        guard let plan = limits?.summary(now: now) else {
            return AIUsageReport(
                headline: headline, menuBarFigure: AIFormat.count(hour.all), rows: rows,
                note: "Tokens from Claude Code's logs on this Mac; input includes cache reads. Not claude.ai chats or other Macs. For your plan's limits, choose Show Plan Limits below.")
        }
        return AIUsageReport(
            headline: plan.headline ?? headline, menuBarFigure: plan.figure ?? AIFormat.count(hour.all),
            rows: plan.rows + rows, note: plan.note, hasPlanLimits: true, planLimits: limits)
    }

    /// Feeds every complete line in `buffer` that contains `needle` to the
    /// tally, and returns how many bytes it consumed: everything up to and
    /// including the last newline. The rest is a line still being written
    /// (or cut by the read), left for the next call. `buffer` must start at
    /// the beginning of a line.
    mutating func consume(_ buffer: Data) -> Int {
        var lines: [Data] = []
        let consumed = buffer.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Int in
            guard let base = raw.baseAddress, raw.count > 0,
                  let lastNewline = Self.lastNewline(base, from: 0, to: raw.count) else { return 0 }
            let end = lastNewline + 1
            var cursor = 0
            while cursor < end, let hitAt = Self.findNeedle(base, from: cursor, to: end) {
                var lineStart = cursor
                if let before = Self.lastNewline(base, from: cursor, to: hitAt) {
                    lineStart = before + 1
                }
                // A newline at or before `end - 1` exists: the last one.
                guard let after = memchr(base + hitAt, 0x0A, end - hitAt) else { break }
                let lineEnd = base.distance(to: UnsafeRawPointer(after))
                lines.append(Data(bytes: base + lineStart, count: lineEnd - lineStart))
                cursor = lineEnd + 1
            }
            return end
        }
        for line in lines { add(line: line) }
        return consumed
    }

    /// The needle's bytes, kept for the life of the app.
    private static let needleBytes: UnsafeMutableRawPointer = {
        let pointer = UnsafeMutableRawPointer.allocate(byteCount: needle.count, alignment: 1)
        needle.copyBytes(to: pointer.assumingMemoryBound(to: UInt8.self), count: needle.count)
        return pointer
    }()
    /// `_` is the needle's rarest byte in real logs (one in ~220 bytes,
    /// measured 2026-12-14), so memchr hops between underscores and the whole
    /// needle is compared only there. memmem over the same 1.7 GB took 1.8 s.
    private static let anchor = 7

    /// Where `needle` starts in `[from, to)`, or nil.
    private static func findNeedle(_ base: UnsafeRawPointer, from: Int, to: Int) -> Int? {
        let length = needle.count
        var position = from + anchor
        while position < to {
            guard let found = memchr(base + position, 0x5F, to - position) else { return nil }
            let at = base.distance(to: UnsafeRawPointer(found))
            let start = at - anchor
            if start + length <= to, memcmp(base + start, needleBytes, length) == 0 { return start }
            position = at + 1
        }
        return nil
    }

    /// The offset of the last newline in `[from, to)`. (macOS has no memrchr.)
    private static func lastNewline(_ base: UnsafeRawPointer, from: Int, to: Int) -> Int? {
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        var index = to - 1
        while index >= from {
            if bytes[index] == 0x0A { return index }
            index -= 1
        }
        return nil
    }
}

/// Reads the logs incrementally: a file is read once, and afterwards only the
/// bytes appended since. Claude Code's folder runs to gigabytes, and a pinned
/// figure is re-read every minute, so this matters. All state lives on one
/// serial queue, which is what makes `@unchecked Sendable` true: touch `tally`
/// and `offsets` only there.
final class ClaudeCodeLogReader: @unchecked Sendable {
    /// How far back the report looks — and how old a log file may be (by its
    /// modification date) and still be read.
    static let window: TimeInterval = 7 * 24 * 3600

    private static let bookmarkKey = "com.maxcandela.aiusage.claudeCodeFolder"
    private let queue = DispatchQueue(label: "com.maxcandela.claude-code-logs", qos: .utility)
    private var tally = ClaudeCodeTally()
    /// Log file path → bytes read so far (always the end of a whole line).
    private var offsets: [String: UInt64] = [:]
    private static let chunkSize = 8 << 20

    /// The security-scoped bookmark to the folder the user picked.
    var bookmark: Data? {
        get { UserDefaults.standard.data(forKey: Self.bookmarkKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.bookmarkKey) }
    }

    /// Where the folder picker starts: `.claude` in the real home folder (in
    /// the sandbox, NSHomeDirectory() is the app's container instead).
    static var defaultFolder: URL {
        let home = getpwuid(getuid()).flatMap { $0.pointee.pw_dir }.map { String(cString: $0) } ?? NSHomeDirectory()
        return URL(fileURLWithPath: home, isDirectory: true).appendingPathComponent(".claude", isDirectory: true)
    }

    /// The logs inside the folder the user picked: `.claude` (or a custom
    /// CLAUDE_CONFIG_DIR) holds them in `projects`; picking `projects`
    /// itself works too. Nil when neither is there.
    static func logsFolder(in picked: URL) -> URL? {
        var isDirectory: ObjCBool = false
        let projects = picked.appendingPathComponent("projects", isDirectory: true)
        if FileManager.default.fileExists(atPath: projects.path, isDirectory: &isDirectory), isDirectory.boolValue {
            return projects
        }
        return picked.lastPathComponent == "projects" ? picked : nil
    }

    /// Reads whatever was appended since the last call and reports.
    func read(now: Date) async throws -> AIUsageReport {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result { try self.scanPickedFolder(now: now) })
            }
        }
    }

    /// Claude Code's own folder — where settings.json and the plan-limit
    /// files live — for the folder the user picked: that folder, or the one
    /// above it when they picked `projects`.
    static func configFolder(for picked: URL) -> URL {
        picked.lastPathComponent == "projects" ? picked.deletingLastPathComponent() : picked
    }

    /// Runs `body` on Claude Code's folder with the link's security scope
    /// open. A link saved read-only (before plan limits could be turned on
    /// from the app) makes any write in `body` fail with a permission error;
    /// the caller then asks for the folder again (`relink`).
    func withConfigFolder<T>(_ body: (URL) throws -> T) throws -> T {
        guard let data = bookmark, let resolved = ShelfBookmark.resolve(data) else {
            throw AIUsageError.folderUnavailable
        }
        let root = resolved.url
        let started = root.startAccessingSecurityScopedResource()
        defer { if started { root.stopAccessingSecurityScopedResource() } }
        return try body(Self.configFolder(for: root))
    }

    /// Replaces the link with `fresh` (a folder the user just chose again,
    /// this time with write access). What was read so far is kept when it is
    /// the same folder, and dropped when it isn't.
    func relink(to fresh: Data, folder: URL) {
        let old = bookmark.flatMap(ShelfBookmark.resolve).map { Self.configFolder(for: $0.url).standardizedFileURL.path }
        bookmark = fresh
        guard old != Self.configFolder(for: folder).standardizedFileURL.path else { return }
        queue.async {
            self.tally = ClaudeCodeTally()
            self.offsets = [:]
        }
    }

    /// Forgets the folder and everything read from it (Unlink).
    func forget() {
        bookmark = nil
        queue.async {
            self.tally = ClaudeCodeTally()
            self.offsets = [:]
        }
    }

    private func scanPickedFolder(now: Date) throws -> AIUsageReport {
        guard let data = bookmark, let resolved = ShelfBookmark.resolve(data) else {
            throw AIUsageError.folderUnavailable
        }
        let root = resolved.url
        let started = root.startAccessingSecurityScopedResource()
        defer { if started { root.stopAccessingSecurityScopedResource() } }
        if resolved.isStale, let fresh = ShelfBookmark.make(for: root, readOnly: false) { bookmark = fresh }
        guard (try? FileManager.default.contentsOfDirectory(atPath: root.path)) != nil else {
            throw AIUsageError.folderUnavailable
        }
        guard let logs = Self.logsFolder(in: root) else { throw AIUsageError.noLogs }
        return scan(logs: logs, now: now, limits: ClaudePlanLimits.read(in: root))
    }

    /// The incremental read itself, given the logs folder (tests call this).
    func scan(logs: URL, now: Date, limits: ClaudePlanLimits? = nil) -> AIUsageReport {
        let cutoff = now.addingTimeInterval(-Self.window)
        let keys: [URLResourceKey] = [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey]
        var present = Set<String>()
        if let files = FileManager.default.enumerator(at: logs, includingPropertiesForKeys: keys,
                                                     options: [.skipsHiddenFiles]) {
            for case let url as URL in files where url.pathExtension == "jsonl" {
                guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isRegularFile == true,
                      let modified = values.contentModificationDate, modified >= cutoff,
                      let size = values.fileSize else { continue }
                let path = url.path
                present.insert(path)
                var offset = offsets[path] ?? 0
                if UInt64(size) < offset { offset = 0 } // rewritten: start over (ids dedupe)
                if UInt64(size) > offset { offset = readAppended(url, from: offset) }
                offsets[path] = offset
            }
        }
        offsets = offsets.filter { present.contains($0.key) }
        tally.prune(before: cutoff)
        return tally.report(now: now, limits: limits)
    }

    /// Reads `url` from `offset` to its end and returns the new offset: the end
    /// of its last complete line.
    private func readAppended(_ url: URL, from offset: UInt64) -> UInt64 {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return offset }
        defer { try? handle.close() }
        var position = offset
        do {
            try handle.seek(toOffset: offset)
            var pending = Data()
            var atEnd = false
            while !atEnd {
                // A pool per chunk: FileHandle's chunks are autoreleased, and
                // without one the first read held a week of logs in memory at
                // once (measured 2026-12-18: 1.2 GB for 1.1 GB of logs).
                try autoreleasepool {
                    guard let chunk = try handle.read(upToCount: Self.chunkSize), !chunk.isEmpty else {
                        atEnd = true
                        return
                    }
                    pending.append(chunk)
                    let used = tally.consume(pending)
                    if used > 0 {
                        position += UInt64(used)
                        pending = pending.count == used ? Data() : Data(pending.suffix(from: pending.startIndex + used))
                    }
                }
            }
        } catch {
            // Keep what was read; the next pass resumes from `position`.
        }
        return position
    }
}

/// Pulls a reply's four fields out of one log line without building the rest
/// of it. Most of a reply's line is its text and tool input; parsing every
/// line whole with JSONSerialization made a first read of a week of logs take
/// 8.6 s (measured 2026-12-14: 81,000 reply lines, 312 MB). This walks the
/// line instead, skipping every other value — strings by memchr to the next
/// unescaped quote — and parses only the small `usage` object. Only top-level
/// `type` / `timestamp` and `message.id` / `message.usage` are read, so a
/// reply quoted inside another line's tool result can't be mistaken for one.
enum ClaudeCodeLine {
    struct Fields {
        var type: String?
        var timestamp: String?
        var id: String?
        var usage: [String: Any]?
    }

    /// Nil when the line isn't a JSON object.
    static func fields(in line: Data) -> Fields? {
        line.withUnsafeBytes { raw -> Fields? in
            guard let base = raw.baseAddress?.assumingMemoryBound(to: UInt8.self), raw.count > 0 else { return nil }
            var reader = Reader(bytes: base, count: raw.count)
            return reader.topLevel()
        }
    }

    private struct Reader {
        let bytes: UnsafePointer<UInt8>
        let count: Int
        var index = 0

        static let quote = UInt8(ascii: "\""), backslash = UInt8(ascii: "\\")
        static let openBrace = UInt8(ascii: "{"), closeBrace = UInt8(ascii: "}")
        static let openBracket = UInt8(ascii: "["), closeBracket = UInt8(ascii: "]")
        static let colon = UInt8(ascii: ":"), comma = UInt8(ascii: ",")

        mutating func topLevel() -> Fields? {
            var fields = Fields()
            let ok = object { reader, key in
                if reader.matches(key, "type") { return reader.stringValue(&fields.type) }
                if reader.matches(key, "timestamp") { return reader.stringValue(&fields.timestamp) }
                if reader.matches(key, "message"), reader.peek == Self.openBrace {
                    return reader.object { reader, key in
                        if reader.matches(key, "id") { return reader.stringValue(&fields.id) }
                        if reader.matches(key, "usage"), reader.peek == Self.openBrace {
                            let start = reader.index
                            guard reader.skipValue() else { return false }
                            fields.usage = JSON.object(Data(bytes: reader.bytes + start, count: reader.index - start))
                            return true
                        }
                        return reader.skipValue()
                    }
                }
                return reader.skipValue()
            }
            return ok ? fields : nil
        }

        var peek: UInt8? { index < count ? bytes[index] : nil }

        mutating func skipSpace() {
            while index < count {
                switch bytes[index] {
                case 0x20, 0x09, 0x0A, 0x0D: index += 1
                default: return
                }
            }
        }

        func matches(_ key: Range<Int>, _ literal: StaticString) -> Bool {
            key.count == literal.utf8CodeUnitCount
                && memcmp(bytes + key.lowerBound, literal.utf8Start, key.count) == 0
        }

        /// At an opening quote: moves past the closing one and returns the
        /// contents' range (escapes left as they are).
        mutating func string() -> Range<Int>? {
            guard peek == Self.quote else { return nil }
            let start = index + 1
            var from = start
            while from < count {
                guard let found = memchr(bytes + from, Int32(Self.quote), count - from) else { return nil }
                let at = UnsafeRawPointer(bytes).distance(to: UnsafeRawPointer(found))
                var slashes = 0
                var back = at - 1
                while back >= start, bytes[back] == Self.backslash {
                    slashes += 1
                    back -= 1
                }
                if slashes % 2 == 0 {
                    index = at + 1
                    return start..<at
                }
                from = at + 1
            }
            return nil
        }

        /// A string value into `target`; any other value is skipped (nil).
        mutating func stringValue(_ target: inout String?) -> Bool {
            guard peek == Self.quote else { return skipValue() }
            guard let range = string() else { return false }
            target = String(decoding: UnsafeBufferPointer(start: bytes + range.lowerBound, count: range.count), as: UTF8.self)
            return true
        }

        mutating func skipValue() -> Bool {
            guard let first = peek else { return false }
            switch first {
            case Self.quote:
                return string() != nil
            case Self.openBrace, Self.openBracket:
                var depth = 0
                while index < count {
                    switch bytes[index] {
                    case Self.quote:
                        guard string() != nil else { return false }
                        continue
                    case Self.openBrace, Self.openBracket:
                        depth += 1
                    case Self.closeBrace, Self.closeBracket:
                        depth -= 1
                        if depth == 0 {
                            index += 1
                            return true
                        }
                    default:
                        break
                    }
                    index += 1
                }
                return false
            default:
                // A number, true, false or null.
                while index < count {
                    switch bytes[index] {
                    case Self.comma, Self.closeBrace, Self.closeBracket, 0x20, 0x09, 0x0A, 0x0D: return true
                    default: index += 1
                    }
                }
                return true
            }
        }

        /// Walks one object, handing each key (as a range) to `visit` with the
        /// reader at its value; `visit` must consume the value.
        mutating func object(_ visit: (inout Reader, Range<Int>) -> Bool) -> Bool {
            skipSpace()
            guard peek == Self.openBrace else { return false }
            index += 1
            while true {
                skipSpace()
                guard let next = peek else { return false }
                if next == Self.closeBrace {
                    index += 1
                    return true
                }
                guard let key = string() else { return false }
                skipSpace()
                guard peek == Self.colon else { return false }
                index += 1
                skipSpace()
                guard visit(&self, key) else { return false }
                skipSpace()
                switch peek {
                case Self.comma: index += 1
                case Self.closeBrace:
                    index += 1
                    return true
                default: return false
                }
            }
        }
    }
}
