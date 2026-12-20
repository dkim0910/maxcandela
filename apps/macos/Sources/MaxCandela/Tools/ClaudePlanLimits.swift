import Foundation

// MARK: - Claude plan limits, from Claude Code's status line
//
// Claude Code is the one place a Claude Pro / Max / Ultra plan's limits are
// handed out in a documented way. It runs a "status line" command the user
// configures and passes it JSON on stdin, which for subscribers carries
//   rate_limits.five_hour / .seven_day { used_percentage (0–100), resets_at }
// and, behind a Claude apps gateway with spend limits,
//   rate_limits.spend_limit { used_percentage, resets_at,
//                             used_usd?, limit_usd?, period? }
// with `resets_at` in Unix seconds.
// https://code.claude.com/docs/en/statusline — "Rate limit usage" and "Spend
// limit fields", read 2026-12-19. The object appears only after a session's
// first API response, and each window may be absent on its own.
//
// One click turns it on (Daniel, 2026-12-19: "Let's do one click", over a
// pasted Terminal command): `turnOn(in:)` saves `script` in the .claude folder
// and adds it to Claude Code's settings.json as the status line. From then on
// Claude Code runs the script, which keeps `maxcandela-limits.json` there, and
// the Claude Code row reads it. MaxCandela never runs the script itself (the
// sandbox wouldn't let it reach the real folder anyway); Claude Code does.
// Writing needs the folder's read-write scope: the existing
// `files.user-selected.read-write` entitlement, no new one. `setupCommand` /
// `removalCommand` remain as the fallback when the app can't write there.
//
// Verified 2026-12-19: the script, both commands and turnOn/turnOff against
// mock input (AIUsageTests runs them for real). NOT yet seen with Claude Code
// itself feeding it — the figures' shape is the documentation's.

/// What Claude Code last said about the plan's limits.
struct ClaudePlanLimits: Equatable {
    struct Window: Equatable {
        /// Percent of the limit used: 0–100, and past 100 for a spend limit
        /// that has been exceeded.
        var used: Double
        var resetsAt: Date
        /// When Claude Code reported it; nil if the file doesn't say.
        var seenAt: Date?
        /// A spend limit's dollars and period, which arrive separately from
        /// the percentage and may be missing.
        var usedUSD: Double?
        var limitUSD: Double?
        var period: String?

        func isRunning(at now: Date) -> Bool { resetsAt > now }
    }

    var fiveHour: Window?
    var sevenDay: Window?
    var spend: Window?

    static let fileName = "maxcandela-limits.json"
    static let scriptName = "maxcandela-limits.sh"

    /// From the saved file — or any JSON with Claude Code's `rate_limits` at
    /// its top level, so a status line that simply saves its whole input
    /// works too. `modified` (the file's date) stands in for a missing
    /// `seen_at`. Nil when the data isn't a JSON object at all; an object
    /// with no limits in it is "set up, nothing reported yet".
    init?(file data: Data, modified: Date? = nil) {
        guard let object = JSON.object(data) else { return nil }
        let limits = JSON.dict(object["rate_limits"]) ?? [:]
        func window(_ key: String) -> Window? {
            guard let entry = JSON.dict(limits[key]),
                  let used = JSON.number(entry["used_percentage"]), used >= 0,
                  let resets = JSON.number(entry["resets_at"]), resets > 0 else { return nil }
            let seen = JSON.number(entry["seen_at"]).map { Date(timeIntervalSince1970: $0) } ?? modified
            return Window(used: used, resetsAt: Date(timeIntervalSince1970: resets), seenAt: seen,
                          usedUSD: JSON.number(entry["used_usd"]), limitUSD: JSON.number(entry["limit_usd"]),
                          period: entry["period"] as? String)
        }
        fiveHour = window("five_hour")
        sevenDay = window("seven_day")
        spend = window("spend_limit")
    }

    /// The file the status-line script keeps, in the folder the user picked
    /// for Claude Code. When that folder is `projects` itself the file sits
    /// one level up, which the sandbox won't open — then there are no limits,
    /// as if it had never been set up.
    static func read(in picked: URL) -> ClaudePlanLimits? {
        var folders = [picked]
        if picked.lastPathComponent == "projects" { folders.append(picked.deletingLastPathComponent()) }
        for folder in folders {
            let file = folder.appendingPathComponent(fileName)
            guard let values = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]),
                  let size = values.fileSize, size < 1 << 20,
                  let data = try? Data(contentsOf: file),
                  let limits = ClaudePlanLimits(file: data, modified: values.contentModificationDate)
            else { continue }
            return limits
        }
        return nil
    }

    // MARK: What the menu shows

    struct Summary: Equatable {
        /// For the Claude Code row; nil when no window is running.
        var headline: String?
        /// Next to the status icon; nil when no window is running.
        var figure: String?
        var rows: [String]
        var note: String
    }

    /// A window whose reset time has passed says only that: what has been
    /// used since isn't known until Claude Code replies again.
    func summary(now: Date) -> Summary {
        func percent(_ window: Window) -> String { "\(Int(max(0, window.used).rounded()))%" }
        func row(_ name: String, _ window: Window?, used: (Window) -> String) -> String? {
            guard let window else { return nil }
            guard window.isRunning(at: now) else {
                return "\(name) — reset \(AIFormat.ago(window.resetsAt, from: now))"
            }
            return "\(name) — \(used(window)) · resets \(AIFormat.until(window.resetsAt, from: now))"
        }
        func spent(_ window: Window) -> String {
            guard let used = window.usedUSD, let limit = window.limitUSD else { return "\(percent(window)) used" }
            let period = ["daily": " today", "weekly": " this week", "monthly": " this month"][window.period ?? ""] ?? ""
            return "\(AIFormat.money(used)) of \(AIFormat.money(limit))\(period)"
        }
        let rows = [
            row("5-hour limit", fiveHour) { "\(percent($0)) used" },
            row("Weekly limit", sevenDay) { "\(percent($0)) used" },
            row("Spend limit", spend, used: spent),
        ].compactMap { $0 }

        let tokens = "Tokens are Claude Code on this Mac only; input includes cache reads."
        guard !rows.isEmpty else {
            return Summary(headline: nil, figure: nil,
                           rows: ["Plan limits — waiting for Claude Code's next reply"],
                           note: "Plan limits come with Claude Pro, Max and Ultra plans. \(tokens)")
        }

        let running: [(label: String, short: String, window: Window)] = [
            ("5-hour", "", fiveHour), ("weekly", "wk ", sevenDay), ("spend", "", spend),
        ].compactMap { entry in
            guard let window = entry.2, window.isRunning(at: now) else { return nil }
            return (entry.0, entry.1, window)
        }
        let seen = [fiveHour, sevenDay, spend].compactMap { $0?.seenAt }.max()
        let when = seen.map { " (\(AIFormat.ago($0, from: now)))" } ?? ""
        return Summary(
            headline: running.isEmpty ? nil : running.map { "\($0.label) \(percent($0.window))" }.joined(separator: " · "),
            figure: running.first.map { $0.short + percent($0.window) },
            rows: rows,
            note: "Limits cover your whole plan, as Claude Code last reported them\(when). \(tokens)")
    }

    // MARK: Setting it up

    /// The status-line script, as `setupCommand` saves it. It merges what one
    /// session reports into the saved file instead of overwriting it, because
    /// every open session runs it with the figures *that session* last
    /// received: an idle session re-run later (Claude Code does that when a
    /// window's reset time or a prompt cache's expiry passes) would otherwise
    /// put hours-old percentages over a busy session's fresh ones. Per
    /// window: a later reset time is a newer window and wins; within the same
    /// window (reset times within a minute) the higher figure wins, since use
    /// only grows until the reset — except that a session's own newer report
    /// always replaces its earlier one, which covers limits being lowered.
    ///
    /// ASCII only and no exclamation mark anywhere: the command is pasted
    /// into an interactive shell, where zsh and bash would try history
    /// expansion on one. It is run as `sh <file>`, so it needs neither a
    /// first line naming the shell nor the executable bit.
    static let script = #"""
        # MaxCandela: saves the plan-limit figures Claude Code hands its status line
        # (code.claude.com/docs/en/statusline), so MaxCandela can show them.
        # Reads Claude Code's JSON on stdin and keeps only rate_limits, in one small
        # file next to this one. Sends nothing anywhere.
        f="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/maxcandela-limits.json"
        in=$(cat)
        /usr/bin/jq -e . "$f" >/dev/null 2>&1 || echo '{}' > "$f"
        printf '%s' "$in" | /usr/bin/jq -c --slurpfile was "$f" '
          def keep($n; $w; $own; $t; $id):
            if $n == null then $w
            elif $w == null or $own or ($n.resets_at // 0) > ($w.resets_at // 0) + 60
              then $n + {seen_at: $t, session_id: $id}
            elif ($n.resets_at // 0) < ($w.resets_at // 0) - 60 then $w
            elif ($n.used_percentage // 0) >= ($w.used_percentage // 0)
              then $n + {seen_at: $t, session_id: $id}
            else $w end;
          now as $t | (.session_id // "") as $id
          | (.rate_limits // {}) as $n | ($was[0].rate_limits // {}) as $w
          | {rate_limits: ([$n, $w] | map(keys) | add | unique | map(. as $k | {
              key: $k,
              value: keep($n[$k]; $w[$k]; ($id | length) > 0 and $w[$k].session_id == $id; $t; $id)
            }) | from_entries)}
        ' > "$f.$$" 2>/dev/null && mv "$f.$$" "$f" || rm -f "$f.$$"
        /usr/bin/jq -r '
          now as $t | [(.rate_limits // {}) | to_entries[] | select(.value.resets_at > $t)
            | ({five_hour: "5h", seven_day: "7d", spend_limit: "spend"}[.key] // .key)
              + " " + ((.value.used_percentage // 0) | round | tostring) + "%"]
          | if length > 0 then join(" | ") else "plan limits: none yet" end
        ' "$f" 2>/dev/null || echo "plan limits: not available"
        """#

    /// The fallback for when the app can't write in the folder (a settings.json
    /// linked in from outside it, say): the same setup as `turnOn(in:)`, as a
    /// command the user pastes into Terminal. It writes the
    /// script, then adds it to Claude Code's settings.json as the status line
    /// — unless there is one already, which is left alone: the user is shown
    /// the one line to add to theirs. settings.json is written through, not
    /// replaced, so one that is a link into a dotfiles folder stays a link;
    /// one that isn't a JSON object is not touched at all.
    ///
    /// Wrapped in `/bin/sh <<…` so it runs the same whatever shell Terminal
    /// starts (zsh by default; fish has no here-documents and can't take it).
    static let setupCommand = wrapped("SETUP", #"""
        d="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
        [ -d "$d" ] || { echo "MaxCandela: there is no Claude Code folder at $d, so nothing was changed."; exit 1; }
        cat > "$d/maxcandela-limits.sh" <<'MAXCANDELA_SCRIPT'
        \#(script)
        MAXCANDELA_SCRIPT
        s="$d/settings.json"
        [ -s "$s" ] || echo '{}' > "$s"
        /usr/bin/jq -e 'type == "object"' "$s" >/dev/null 2>&1 || {
          echo "MaxCandela: $s is not plain JSON, so it was left alone. The script is saved: add it as your status line by hand."
          exit 1
        }
        if /usr/bin/jq -e '.statusLine.command // "" | test("maxcandela-limits")' "$s" >/dev/null 2>&1; then
          echo "MaxCandela: already set up. The script was refreshed."
        elif /usr/bin/jq -e '.statusLine' "$s" >/dev/null 2>&1; then
          echo "MaxCandela: you already have a status line, so settings.json was left alone."
          echo "Add this line to your status line script, after it has read its input into \$input:"
          echo "  printf '%s' \"\$input\" | sh \"$d/maxcandela-limits.sh\" >/dev/null"
        elif /usr/bin/jq --arg c "sh \"$d/maxcandela-limits.sh\"" '.statusLine = {type: "command", command: $c}' "$s" > "$s.maxcandela"; then
          cat "$s.maxcandela" > "$s"; rm -f "$s.maxcandela"
          echo "MaxCandela: done. Your plan limits appear after Claude Code's next reply."
        else
          rm -f "$s.maxcandela"
          echo "MaxCandela: settings.json could not be changed, so it was left alone."
        fi
        """#)

    /// Takes it out again: the status line (only if it is ours), the script
    /// and the saved figures.
    static let removalCommand = wrapped("REMOVE", #"""
        d="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
        s="$d/settings.json"
        if /usr/bin/jq -e '.statusLine.command // "" | test("maxcandela-limits")' "$s" >/dev/null 2>&1; then
          if /usr/bin/jq 'del(.statusLine)' "$s" > "$s.maxcandela"; then
            cat "$s.maxcandela" > "$s"
            echo "MaxCandela: the status line was taken out of Claude Code's settings."
          fi
          rm -f "$s.maxcandela"
        elif /usr/bin/jq -e '.statusLine' "$s" >/dev/null 2>&1; then
          echo "MaxCandela: Claude Code's status line is not MaxCandela's, so settings.json was left alone."
          echo "If you added a line for MaxCandela to a status line of your own, remove that line there."
        fi
        rm -f "$d/maxcandela-limits.sh" "$d/maxcandela-limits.json"
        echo "MaxCandela: the script and the saved figures were deleted."
        """#)

    private static func wrapped(_ name: String, _ body: String) -> String {
        "/bin/sh <<'MAXCANDELA_\(name)'\n\(body)\nMAXCANDELA_\(name)\n"
    }

    // MARK: Turning it on and off from the app

    /// What `turnOn(in:)` did.
    enum TurnOn: Equatable {
        /// Claude Code's status line runs the script now (just added, or it
        /// already did).
        case done
        /// The user has a status line of their own, which was left alone. The
        /// script is saved; `line` is what to add to theirs.
        case theirs(line: String)
        /// settings.json isn't a plain JSON object (comments, a trailing
        /// comma), so it was left alone. The script is saved; `entry` is the
        /// status line to add by hand.
        case settingsNotPlainJSON(entry: String)
    }

    /// What `turnOff(in:)` did. The script and the saved figures go either way.
    enum TurnOff: Equatable {
        case done
        /// The status line is the user's own, so settings.json was left alone.
        case theirsLeft
    }

    /// settings.json read back after an edit wasn't what the edit meant to
    /// make, so it was not written.
    struct SettingsUnchanged: Error {}

    static let settingsName = "settings.json"

    /// The status line command for the script in `folder`. Single-quoted, so
    /// a path with spaces, `$` or quotes reaches `sh` as it is.
    static func statusLineCommand(in folder: URL) -> String {
        let path = folder.appendingPathComponent(scriptName).path
        return "sh '" + path.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
    }

    /// The one line for a status line script of the user's own, after it
    /// has read its input into $input.
    static func lineForTheirs(in folder: URL) -> String {
        "printf '%s' \"$input\" | \(statusLineCommand(in: folder)) >/dev/null"
    }

    /// Saves the script in Claude Code's `folder` and makes it the status
    /// line — the in-app twin of `setupCommand`, with the same rules: a
    /// status line that is already there is never replaced, a settings.json
    /// that isn't a plain JSON object is never touched, and settings.json is
    /// edited in place (`JSONObjectText`): only the `statusLine` member is
    /// added, every other byte stays as written, and a symlinked file stays a
    /// link. Also saves an empty figures file, so the menu says "waiting for
    /// Claude Code's next reply" straight away. Throws on a refused write —
    /// in the sandbox, a link that only allows reading.
    static func turnOn(in folder: URL) throws -> TurnOn {
        let settingsFile = folder.appendingPathComponent(settingsName)
        let existing = try readSettings(settingsFile)
        try Data((script + "\n").utf8).write(to: folder.appendingPathComponent(scriptName), options: .atomic)

        let ours = statusLineCommand(in: folder)
        let value = #"{"type": "command", "command": \#(JSONObjectText.quoted(ours))}"#
        let text = existing.flatMap(JSONObjectText.init)
        if existing != nil, text == nil || JSON.object(existing ?? Data()) == nil {
            return .settingsNotPlainJSON(entry: #""statusLine": \#(value)"#)
        }
        let current = existing.flatMap(JSON.object)?["statusLine"]
        if let current, !(current is NSNull) {
            guard isOurs(current) else { return .theirs(line: lineForTheirs(in: folder)) }
        } else {
            let before = JSON.object(existing ?? Data("{}".utf8)) ?? [:]
            guard let updated = (text ?? JSONObjectText(Data("{}".utf8)))?.setting("statusLine", to: value),
                  let after = JSON.object(updated),
                  (JSON.dict(after["statusLine"])?["command"] as? String) == ours,
                  Set(after.keys) == Set(before.keys).union(["statusLine"])
            else { throw SettingsUnchanged() }
            // Written through, not replaced: a settings.json that is a link
            // into a dotfiles folder stays a link (like `setupCommand`).
            try updated.write(to: settingsFile)
        }
        let saved = folder.appendingPathComponent(fileName)
        if !FileManager.default.fileExists(atPath: saved.path) {
            try Data("{}\n".utf8).write(to: saved, options: .atomic)
        }
        return .done
    }

    /// Takes it out again: the status line (only if it is ours), the script
    /// and the saved figures — the in-app twin of `removalCommand`.
    static func turnOff(in folder: URL) throws -> TurnOff {
        let settingsFile = folder.appendingPathComponent(settingsName)
        var outcome = TurnOff.done
        if let existing = try readSettings(settingsFile), let object = JSON.object(existing),
           let current = object["statusLine"], !(current is NSNull) {
            if isOurs(current) {
                guard let updated = JSONObjectText(existing)?.removing("statusLine"),
                      let after = JSON.object(updated), after["statusLine"] == nil,
                      Set(after.keys) == Set(object.keys).subtracting(["statusLine"])
                else { throw SettingsUnchanged() }
                try updated.write(to: settingsFile)
            } else {
                outcome = .theirsLeft
            }
        }
        for name in [scriptName, fileName] {
            let file = folder.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        }
        return outcome
    }

    /// The same test as the shell commands': a status line whose command
    /// names our script.
    private static func isOurs(_ statusLine: Any) -> Bool {
        (JSON.dict(statusLine)?["command"] as? String)?.contains("maxcandela-limits") == true
    }

    /// settings.json's bytes; nil when there is none, or it is blank.
    private static func readSettings(_ file: URL) throws -> Data? {
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        let data = try Data(contentsOf: file)
        let blank = data.allSatisfy { [0x20, 0x09, 0x0A, 0x0D].contains($0) }
        return blank ? nil : data
    }

    /// Whether `error` is a write the sandbox (or the file's permissions)
    /// refused — the sign that the folder must be chosen again with write
    /// access.
    static func isPermissionError(_ error: Error) -> Bool {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain,
           [NSFileWriteNoPermissionError, NSFileReadNoPermissionError].contains(error.code) { return true }
        if error.domain == NSPOSIXErrorDomain, [Int(EPERM), Int(EACCES)].contains(error.code) { return true }
        return (error.userInfo[NSUnderlyingErrorKey] as? Error).map(isPermissionError) ?? false
    }

    // MARK: Wording

    /// The dialog behind "Show Plan Limits…".
    static let turnOnGuide = """
        Claude Code knows how much of your plan's 5-hour and weekly limits is used, and it hands those figures to a status line command.

        Turn On makes MaxCandela that command: it saves a small script in your .claude folder and sets it as Claude Code's status line. Your other Claude Code settings stay as they are, and a status line you already have is left alone (you're shown the one line to add to it).

        The limits show here after Claude Code's next reply and update with every reply. For Claude Pro, Max and Ultra plans. Nothing is sent anywhere.

        To stop it later, choose Turn Off Plan Limits… here.
        """

    /// The dialog behind "Turn Off Plan Limits…".
    static let turnOffGuide = """
        MaxCandela reads these figures from \(fileName) in your .claude folder. Claude Code's status line updates that file with every reply.

        Turn Off takes the status line out of Claude Code's settings and deletes the script and the file. If you added a line for MaxCandela to a status line of your own, remove that line there.
        """

    /// Added to the Unlink dialog while the figures are showing.
    static let unlinkNote = "Your plan limits come from Claude Code's status line, which keeps running after you unlink. To take it out too, choose \"Unlink and Turn Off Plan Limits\"."

    /// Asks for the folder again when the link only allows reading.
    static let writeAccessMessage = "To change Claude Code's status line, MaxCandela needs to write in your .claude folder. Choose .claude and click Allow."
}

/// A JSON object's text, as far as setting or taking out one top-level member
/// goes — so Claude Code's settings.json keeps every other byte as the user
/// (or Claude Code) wrote it: key order, spacing, escapes. JSONSerialization
/// would hand the keys back in another order and re-escape every "/".
/// Callers check the result by parsing it (`turnOn` / `turnOff`).
struct JSONObjectText {
    struct Member {
        var key: String
        /// From the key's opening quote to the end of its value.
        var range: Range<Int>
        var value: Range<Int>
    }

    let bytes: [UInt8]
    /// Where the object's `{` and `}` are.
    let open: Int
    let close: Int
    let members: [Member]

    /// Nil unless `data` is one JSON object (a UTF-8 byte-order mark and
    /// surrounding whitespace allowed).
    init?(_ data: Data) {
        let b = [UInt8](data)
        let n = b.count
        var i = b.starts(with: [0xEF, 0xBB, 0xBF]) ? 3 : 0
        let quote = UInt8(ascii: "\""), backslash = UInt8(ascii: "\\")
        func skipSpace() { while i < n, [0x20, 0x09, 0x0A, 0x0D].contains(b[i]) { i += 1 } }
        func string() -> Bool {
            guard i < n, b[i] == quote else { return false }
            i += 1
            while i < n {
                if b[i] == backslash { i += 2; continue }
                i += 1
                if b[i - 1] == quote { return true }
            }
            return false
        }
        func value() -> Bool {
            guard i < n else { return false }
            switch b[i] {
            case quote:
                return string()
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                var depth = 0
                while i < n {
                    switch b[i] {
                    case quote:
                        guard string() else { return false }
                        continue
                    case UInt8(ascii: "{"), UInt8(ascii: "["):
                        depth += 1
                    case UInt8(ascii: "}"), UInt8(ascii: "]"):
                        depth -= 1
                        if depth == 0 {
                            i += 1
                            return true
                        }
                    default:
                        break
                    }
                    i += 1
                }
                return false
            default: // a number, true, false or null
                let start = i
                while i < n, !",}] \t\r\n".utf8.contains(b[i]) { i += 1 }
                return i > start
            }
        }

        skipSpace()
        guard i < n, b[i] == UInt8(ascii: "{") else { return nil }
        let open = i
        i += 1
        var members: [Member] = []
        skipSpace()
        if i < n, b[i] == UInt8(ascii: "}") {
            close = i
        } else {
            while true {
                let keyStart = i
                guard string(),
                      let key = (try? JSONSerialization.jsonObject(with: Data(b[keyStart..<i]), options: .fragmentsAllowed)) as? String
                else { return nil }
                skipSpace()
                guard i < n, b[i] == UInt8(ascii: ":") else { return nil }
                i += 1
                skipSpace()
                let valueStart = i
                guard value() else { return nil }
                members.append(Member(key: key, range: keyStart..<i, value: valueStart..<i))
                skipSpace()
                guard i < n else { return nil }
                if b[i] == UInt8(ascii: ",") {
                    i += 1
                    skipSpace()
                    continue
                }
                guard b[i] == UInt8(ascii: "}") else { return nil }
                break
            }
            close = i
        }
        i = close + 1
        skipSpace()
        guard i == n else { return nil }
        self.bytes = b
        self.open = open
        self.members = members
    }

    /// `key` set to `json` (a value's JSON text): its value replaced when the
    /// key is there once; otherwise added after the last member, spaced like
    /// it. Nil when the key appears more than once.
    func setting(_ key: String, to json: String) -> Data? {
        let found = members.filter { $0.key == key }
        var out = bytes
        if let only = found.first {
            guard found.count == 1 else { return nil }
            out.replaceSubrange(only.value, with: Array(json.utf8))
        } else if let last = members.last {
            var start = last.range.lowerBound
            while start > open + 1, [0x20, 0x09, 0x0A, 0x0D].contains(bytes[start - 1]) { start -= 1 }
            let spacing = Array(bytes[start..<last.range.lowerBound])
            out.insert(contentsOf: Array(",".utf8) + spacing + Array("\(Self.quoted(key)): \(json)".utf8),
                       at: last.range.upperBound)
        } else {
            out.replaceSubrange(open + 1..<close, with: Array("\n  \(Self.quoted(key)): \(json)\n".utf8))
        }
        return Data(out)
    }

    /// The object without `key`, and without the comma that went with it.
    /// Nil unless the key is there exactly once.
    func removing(_ key: String) -> Data? {
        let found = members.indices.filter { members[$0].key == key }
        guard found.count == 1, let index = found.first else { return nil }
        var out = bytes
        if members.count == 1 {
            out.removeSubrange(open + 1..<close)
        } else if index > 0 {
            out.removeSubrange(members[index - 1].range.upperBound..<members[index].range.upperBound)
        } else {
            out.removeSubrange(members[0].range.lowerBound..<members[1].range.lowerBound)
        }
        return Data(out)
    }

    /// A string as JSON text, without escaping "/".
    static func quoted(_ text: String) -> String {
        let data = try? JSONSerialization.data(withJSONObject: text, options: [.fragmentsAllowed, .withoutEscapingSlashes])
        return data.map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
    }
}
