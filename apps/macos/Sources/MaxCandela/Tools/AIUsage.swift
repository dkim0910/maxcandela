import Foundation

// The pure half of AI Usage: which providers exist, what each one's usage
// response means, and how it reads in the menu. No networking here, so all of
// it is unit-tested against the example responses in each provider's docs
// (AIUsageTests). The requests live in AIUsageClient; the menu in AIUsageTool.
//
// Every endpoint below is documented by its provider; the doc URL is next to
// each parser. Checked 2026-12-14. A provider that has no documented usage API
// for a key a normal user can create (Groq, Perplexity, Mistral below
// Enterprise, ChatGPT subscription limits) is deliberately absent.
// The one non-API source is Claude Code on this Mac: its own log files, read
// from a folder the user picks (ClaudeCodeUsage.swift) — and, from the same
// folder, the Claude plan's limits as Claude Code's documented status line
// saves them once the user has turned that on (ClaudePlanLimits.swift).

// MARK: - Providers

enum AIProvider: String, CaseIterable {
    case openAI, anthropic, claudeCode, google, ollamaLocal, ollamaCloud, openRouter, deepSeek, moonshot

    /// The row title in the menu.
    var title: String {
        switch self {
        case .openAI: return "OpenAI"
        case .anthropic: return "Claude API"
        case .claudeCode: return "Claude Code"
        case .google: return "Gemini API"
        case .ollamaLocal: return "Ollama on This Mac"
        case .ollamaCloud: return "Ollama Cloud"
        case .openRouter: return "OpenRouter"
        case .deepSeek: return "DeepSeek"
        case .moonshot: return "Kimi"
        }
    }

    /// Prefix for the figure pinned next to the status icon.
    var shortName: String {
        switch self {
        case .openAI: return "OpenAI"
        case .anthropic: return "Claude"
        case .claudeCode: return "Claude Code"
        case .google: return "Gemini"
        case .ollamaLocal: return "Ollama"
        case .ollamaCloud: return "Ollama"
        case .openRouter: return "OpenRouter"
        case .deepSeek: return "DeepSeek"
        case .moonshot: return "Kimi"
        }
    }

    /// The Link menu's row, which says what the user will be asked for.
    var linkTitle: String {
        switch self {
        case .openAI: return "OpenAI (Admin Key)…"
        case .anthropic: return "Claude API (Admin Key)…"
        case .claudeCode: return "Claude Code on This Mac (Choose Folder)…"
        case .google: return "Gemini API (Sign in with Google)…"
        case .ollamaLocal: return "Ollama on This Mac"
        case .ollamaCloud: return "Ollama Cloud (API Key)…"
        case .openRouter: return "OpenRouter (API Key)…"
        case .deepSeek: return "DeepSeek (API Key)…"
        case .moonshot: return "Kimi / Moonshot (API Key)…"
        }
    }

    /// Whether linking means pasting a secret (stored in the Keychain).
    var takesKey: Bool { self != .ollamaLocal && self != .google && self != .claudeCode }

    /// The Keychain account the key is stored under.
    var keychainAccount: String { rawValue }

    /// The only host this provider's key is ever sent to — said in the link
    /// dialog, and enforced by AIUsageClient's redirect guard.
    var apiHost: String {
        switch self {
        case .openAI: return "api.openai.com"
        case .anthropic: return "api.anthropic.com"
        case .claudeCode: return "this Mac"
        case .google: return "monitoring.googleapis.com"
        case .ollamaLocal: return "127.0.0.1"
        case .ollamaCloud: return "ollama.com"
        case .openRouter: return "openrouter.ai"
        case .deepSeek: return "api.deepseek.com"
        case .moonshot: return "api.moonshot.ai or api.moonshot.cn"
        }
    }

    var keyPlaceholder: String {
        switch self {
        case .openAI: return "sk-admin-…"
        case .anthropic: return "sk-ant-admin01-…"
        case .openRouter: return "sk-or-…"
        default: return "API key"
        }
    }

    /// Where the user creates the key (opened from the link dialog). Each is
    /// the page the provider's own docs send you to, checked 2026-12-14 —
    /// except Claude's: its Admin keys page says "Page not found" on an
    /// individual account (most people), and Anthropic's docs make
    /// Settings ▸ Organization the first step there, so the button opens that.
    var keyPage: URL? {
        switch self {
        case .openAI: return URL(string: "https://platform.openai.com/settings/organization/admin-keys")
        case .anthropic: return URL(string: "https://platform.claude.com/settings/organization")
        case .ollamaCloud: return URL(string: "https://ollama.com/settings/keys")
        case .openRouter: return URL(string: "https://openrouter.ai/keys")
        case .deepSeek: return URL(string: "https://platform.deepseek.com/api_keys")
        case .moonshot: return URL(string: "https://platform.kimi.ai/console/api-keys")
        case .google, .ollamaLocal, .claudeCode: return nil
        }
    }

    /// The provider's own usage page, for "Open Usage Page".
    var usagePage: URL? {
        switch self {
        case .openAI: return URL(string: "https://platform.openai.com/usage")
        case .anthropic: return URL(string: "https://platform.claude.com/usage")
        // Where Pro / Max show their session and weekly bars — the same
        // figures this row shows once the status line is set up.
        case .claudeCode: return URL(string: "https://claude.ai/settings/usage")
        case .google: return URL(string: "https://aistudio.google.com/usage")
        case .ollamaLocal: return nil
        case .ollamaCloud: return URL(string: "https://ollama.com/settings")
        case .openRouter: return URL(string: "https://openrouter.ai/activity")
        case .deepSeek: return URL(string: "https://platform.deepseek.com/usage")
        case .moonshot: return URL(string: "https://platform.kimi.ai/console")
        }
    }

    /// Where the user deletes the key so it stops working everywhere — offered
    /// when unlinking. MaxCandela can't delete a key at the provider itself.
    /// Claude's is the Admin keys list: only a team organization can make an
    /// Admin key, and there that page exists (seen 2026-12-14).
    var revokePage: URL? {
        switch self {
        case .anthropic: return URL(string: "https://platform.claude.com/keys/admin-keys")
        default: return takesKey ? keyPage : nil
        }
    }

    /// The Unlink confirmation: what MaxCandela removes, and what it can't.
    var unlinkExplanation: String {
        switch self {
        case .google:
            return "MaxCandela signs out of Google, deletes the sign-in from this Mac's Keychain and asks Google to revoke its access, so it can no longer read your Gemini figures."
        case .claudeCode:
            return "MaxCandela stops reading Claude Code's logs and gives up its access to the .claude folder. Your logs aren't changed."
        case .ollamaLocal:
            return "MaxCandela stops checking Ollama on this Mac. Nothing was stored."
        default:
            return "MaxCandela deletes your \(title) key from this Mac's Keychain and stops reading its usage. The key itself keeps working until you delete it on the \(title) website.\n\nTo delete it there, choose \"Unlink and Open Key Page\", then \(revokeHow)"
        }
    }

    /// What to do on `revokePage`. Claude's is exact (its Admin keys page,
    /// seen 2026-12-14); the others' pages weren't seen signed in, so they
    /// stay general rather than name buttons that may not exist.
    var revokeHow: String {
        switch self {
        case .anthropic:
            return "click ⋯ at the end of the key's row and choose \"Delete admin key\". (\"Disable admin key\" switches it off without deleting it.)"
        default:
            return "find the key in the list and delete it."
        }
    }

    /// The link dialog's button to `keyPage`.
    var keyPageTitle: String {
        switch self {
        case .anthropic: return "Open Claude Console ▸ Settings ▸ Organization ↗"
        default: return "Get a key on the \(title) website ↗"
        }
    }

    /// The link dialog's explanation: which key, who can make one, what it shows.
    var linkExplanation: String {
        switch self {
        case .openAI:
            return "An OpenAI Admin key shows your organization's usage and costs. Only an organization owner can create one. A normal project key (sk-proj-…) can't read usage, and ChatGPT Plus and Pro limits have no public API."
        case .anthropic:
            return "A Claude Console Admin key shows your organization's API usage and cost. Only an organization admin can create one, and an individual account can't until it becomes a team organization. Claude Pro and Max plan limits have no public API."
        case .claudeCode:
            return "Claude Code keeps a log of every reply on this Mac, with its token counts, in the hidden .claude folder in your home folder. MaxCandela adds those up for the last hour, 5 hours and 7 days. It reads the folder, writes there only if you turn on plan limits, and sends nothing anywhere. Your Pro or Max plan's limits aren't in the logs: once linked, choose Claude Code ▸ Show Plan Limits… to add them."
        case .google:
            return "MaxCandela reads your Gemini API request and output-token counts from Google Cloud Monitoring, read-only. Google publishes no spend figure there."
        case .ollamaCloud:
            return "An ollama.com API key shows your cloud plan's balance and the last 30 days of usage."
        case .openRouter:
            return "An OpenRouter API key shows what that key has spent. A management key also shows your account's remaining credits."
        case .deepSeek:
            return "A DeepSeek platform API key shows your balance."
        case .moonshot:
            return "A Kimi (Moonshot) platform API key shows your balance. Keys from platform.kimi.ai and platform.moonshot.cn both work."
        case .ollamaLocal:
            return ""
        }
    }

    /// How to get the key (or, for Gemini, what the sign-in asks), shown as
    /// numbered steps in the link dialog. Written from each provider's own
    /// docs (checked 2026-12-14) and, for Claude and AI Studio, from their
    /// pages as seen that day. "The button below" is `keyPageTitle`.
    var keySteps: [String] {
        switch self {
        case .openAI:
            return ["Sign in at platform.openai.com as an owner of the organization.",
                    "Open Admin keys (the button below), create an admin key, copy it and paste it here."]
        case .anthropic:
            return ["Open Settings ▸ Organization in the Claude Console (the button below). If it offers \"Convert to team\", do that first: an individual account has no Admin keys.",
                    "Go to Keys ▸ Admin keys and click \"Create admin key\". Name it, pick an expiration, then click Add.",
                    "Copy the key straight away (it starts sk-ant-admin01-): it is shown only once."]
        case .claudeCode:
            return ["Click Choose Folder. The window opens inside .claude: click Choose.",
                    "If it opens somewhere else, go to your home folder, press ⌘⇧. to show hidden folders, select .claude and click Choose."]
        case .google:
            return ["Click Continue and sign in with the Google account your Gemini API key belongs to. Google may first say it hasn't verified MaxCandela yet.",
                    "Allow the one read-only permission MaxCandela asks for.",
                    "Type the project ID of your Gemini API key. Google AI Studio ▸ API Keys shows it under each key's project name."]
        case .ollamaCloud:
            return ["Sign in at ollama.com.",
                    "Open API keys (the button below), create a key and copy it."]
        case .openRouter:
            return ["Open Keys on openrouter.ai (the button below) and create a key. Give it a name; a credit limit is optional.",
                    "Copy the key (it starts sk-or-v1-) and paste it here.",
                    "For your account's remaining credits, paste a management key instead, from the Management API Keys page (openrouter.ai/settings/management-keys)."]
        case .deepSeek:
            return ["Sign in at platform.deepseek.com and open API keys (the button below).",
                    "Create an API key, copy it and paste it here."]
        case .moonshot:
            return ["Sign in to the Kimi platform console and open API Keys (the button below).",
                    "Create an API key, copy it and paste it here."]
        case .ollamaLocal:
            return []
        }
    }

    /// How to stop it again, said up front in the link dialog.
    var stopLaterNote: String? {
        switch self {
        case .google:
            return "To stop it later, unlink it here: MaxCandela then asks Google to revoke its access."
        case .claudeCode:
            return "To stop it later, unlink it here: MaxCandela gives up its access to the folder."
        case .ollamaLocal:
            return nil
        default:
            return "To stop it later, unlink it here, then delete the key on the \(title) website. Until you delete it there, the key still works."
        }
    }

    /// The explanation, the numbered steps and how to stop it again, as the
    /// link dialog shows them.
    var linkGuide: String {
        let steps = keySteps.enumerated().map { "\($0.offset + 1). \($0.element)" }
        return ([linkExplanation] + steps + [stopLaterNote ?? ""]).filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// What a 401/403 most likely means for this provider.
    var rejectedKeyHint: String {
        switch self {
        case .openAI: return "Key rejected — it must be an Admin key with Usage read access"
        case .anthropic: return "Key rejected — it must be an Admin key (sk-ant-admin01-…)"
        case .google: return "Google refused — sign in again, or check the project ID"
        default: return "Key rejected — check it and link it again"
        }
    }
}

// MARK: - What the menu shows

/// One provider's figures, already worded for the menu.
struct AIUsageReport: Equatable {
    /// After the dash in the provider's row: "OpenAI — $12.34 this month".
    var headline: String
    /// The figure pinned next to the status icon: "$12.34".
    var menuBarFigure: String
    /// The provider's submenu, one row each: "Today — $0.42".
    var rows: [String]
    /// A disabled footnote under the rows (how fresh the data is), or nil.
    var note: String? = nil
    /// Claude Code only: the plan's limits were found (the status line is
    /// set up), so the menu offers its removal rather than its setup.
    var hasPlanLimits = false
    /// Claude Code only: those limits as read, for the AI Usage widget,
    /// which draws them and follows each to its reset time by itself. The
    /// rows above are text as of one moment.
    var planLimits: ClaudePlanLimits? = nil
}

enum AIUsageError: Error, Equatable {
    case keyRejected
    /// A 403 that came with the provider's own reason: the key may be real,
    /// but the service says it can't read usage (e.g. Anthropic's
    /// permission_error). Shown verbatim — it says more than our hint can.
    case denied(String)
    case unreachable(host: String)
    case notRunning
    case rateLimited
    case badResponse(status: Int)
    case unreadable
    /// The provider's own explanation (Google sends a readable sentence).
    case refused(String)
    /// Claude Code: the picked folder can't be opened any more (moved, or
    /// its access lapsed).
    case folderUnavailable
    /// Claude Code: the picked folder has no `projects` logs folder.
    case noLogs
    /// A key is saved, but this build of the app may not open it (another
    /// build saved it) — and reading never prompts.
    case keyUnavailable

    func message(for provider: AIProvider) -> String {
        switch self {
        case .keyRejected: return provider.rejectedKeyHint
        case .unreachable(let host): return "Couldn't reach \(host)"
        case .notRunning: return "Ollama isn't running"
        case .rateLimited: return "Too many requests — trying again later"
        case .badResponse(let status): return "Unexpected answer (HTTP \(status))"
        case .unreadable: return "Couldn't read the answer"
        case .folderUnavailable: return "Can't open the Claude Code folder — unlink it and link it again"
        case .noLogs: return "No Claude Code logs in that folder — choose the .claude folder in your home folder"
        case .keyUnavailable: return "This copy of MaxCandela can't open the saved key — unlink it and link it again"
        case .refused(let message), .denied(let message):
            // The link dialog appends ". Nothing was saved.", so drop a final
            // full stop rather than print two.
            var text = message.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.hasSuffix(".") { text.removeLast() }
            return text.count > 140 ? String(text.prefix(139)) + "…" : text
        }
    }

    /// The key itself was turned down, so the figures it read are not the
    /// account's any more.
    var isRejection: Bool {
        if case .denied = self { return true }
        return self == .keyRejected
    }

    /// The old figures no longer describe anything that can be read: a
    /// rejected key, a stopped Ollama, a folder that can't be opened.
    var clearsFigures: Bool {
        isRejection || self == .notRunning || self == .folderUnavailable || self == .noLogs
            || self == .keyUnavailable
    }

    /// The provider's own error sentence from a failed response, in the shapes
    /// these APIs use: `{"error": {"message": …}}` (OpenAI, Anthropic,
    /// OpenRouter, DeepSeek, Kimi), `{"error": "…"}` (Ollama) or a top-level
    /// `{"message": …}`. Nil for an empty or non-JSON body.
    static func providerMessage(in data: Data) -> String? {
        guard let object = JSON.object(data) else { return nil }
        let candidates: [Any?] = [JSON.dict(object["error"])?["message"], object["error"], object["message"]]
        for case let text as String in candidates.compactMap({ $0 }) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return nil
    }

    /// The short headline for the provider's row.
    var headline: String {
        switch self {
        case .keyRejected, .denied: return "key rejected"
        case .unreachable: return "offline"
        case .notRunning: return "not running"
        case .rateLimited: return "busy"
        case .badResponse, .unreadable: return "error"
        case .refused: return "refused"
        case .folderUnavailable: return "no access"
        case .noLogs: return "no logs"
        case .keyUnavailable: return "key locked"
        }
    }
}

// MARK: - Formatting

enum AIFormat {
    /// "$12.34", "¥110.00", "CN¥…" — two decimals, the currency's own symbol.
    static func money(_ amount: Double, currency: String = "USD") -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: currency.uppercased() == "CNY" ? "zh_CN" : "en_US")
        formatter.currencyCode = currency.uppercased()
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: amount)) ?? String(format: "%.2f %@", amount, currency)
    }

    /// "950", "12.3K", "1.2M", "3.4B".
    static func count(_ value: Double) -> String {
        let magnitude = abs(value)
        func short(_ divided: Double, _ suffix: String) -> String {
            let text = divided < 10 ? String(format: "%.1f", divided) : String(format: "%.0f", divided)
            return (text.hasSuffix(".0") ? String(text.dropLast(2)) : text) + suffix
        }
        if magnitude >= 1_000_000_000 { return short(value / 1_000_000_000, "B") }
        if magnitude >= 1_000_000 { return short(value / 1_000_000, "M") }
        if magnitude >= 1_000 { return short(value / 1_000, "K") }
        return String(format: "%.0f", value)
    }

    /// "1,024" — grouped, for request counts.
    static func grouped(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.0f", value)
    }

    /// "5.3 GB" — decimal units, like Finder and Ollama's own CLI.
    static func bytes(_ value: Double) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(value))
    }

    /// "in 4 min", "in 2 h", "now" — how long until a date.
    static func until(_ date: Date, from now: Date) -> String {
        let minutes = Int((date.timeIntervalSince(now) / 60).rounded(.up))
        if minutes <= 0 { return "now" }
        if minutes < 60 { return "in \(minutes) min" }
        let hours = Int((Double(minutes) / 60).rounded())
        if hours < 48 { return "in \(hours) h" }
        return "in \(Int((Double(hours) / 24).rounded())) days"
    }

    /// "just now", "3 min ago", "2 h ago", "3 days ago".
    static func ago(_ date: Date, from now: Date) -> String {
        let minutes = Int(now.timeIntervalSince(date) / 60)
        if minutes < 1 { return "just now" }
        if minutes < 60 { return "\(minutes) min ago" }
        if minutes < 48 * 60 { return "\(minutes / 60) h ago" }
        return "\(minutes / (24 * 60)) days ago"
    }
}

// MARK: - Time ranges

/// Every provider here buckets by UTC day, and bills by UTC calendar month,
/// so "this month" and "today" are UTC too.
enum AIUsagePeriod {
    static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    static func monthStart(of date: Date) -> Date {
        utc.date(from: utc.dateComponents([.year, .month], from: date)) ?? date
    }

    static func dayStart(of date: Date) -> Date {
        utc.startOfDay(for: date)
    }

    /// "2026-12-01T00:00:00Z" — RFC 3339, what Anthropic's `starting_at` takes.
    static func rfc3339(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    /// ISO 8601 with or without fractional seconds ("…31.83753-07:00" or
    /// "…31Z"): Foundation's formatter accepts only one form per setting.
    static func parseDate(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }
}

// MARK: - Lenient JSON

/// Providers send amounts as numbers or as decimal strings (DeepSeek, xAI,
/// Anthropic's cents), and field types drift between API versions. Reading
/// through `Any` with these helpers keeps one changed type from blanking a
/// whole report.
enum JSON {
    static func object(_ data: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    static func number(_ value: Any?) -> Double? {
        let number: Double?
        switch value {
        case let value as NSNumber:
            // JSONSerialization hands booleans over as NSNumber too.
            number = CFGetTypeID(value) == CFBooleanGetTypeID() ? nil : value.doubleValue
        case let text as String:
            number = Double(text.trimmingCharacters(in: .whitespaces))
        default:
            number = nil
        }
        // "nan", "inf" or a figure past Int's range would crash where the menu
        // turns it into an Int (bytes, percentages).
        return number.flatMap { abs($0) < 1e18 ? $0 : nil }
    }

    static func dict(_ value: Any?) -> [String: Any]? { value as? [String: Any] }
    static func array(_ value: Any?) -> [[String: Any]] { value as? [[String: Any]] ?? [] }
}

// MARK: - OpenAI
// Costs: GET /v1/organization/costs — amount.value in dollars, currency "usd".
// Usage: GET /v1/organization/usage/completions — input_tokens, output_tokens,
// num_model_requests per result.
// https://developers.openai.com/api/reference/resources/admin/subresources/organization/subresources/usage

struct OpenAIUsage: Equatable {
    var monthCost: Double = 0
    var todayCost: Double = 0
    var inputTokens: Double = 0
    var outputTokens: Double = 0
    var requests: Double = 0

    /// Adds one page of /costs buckets.
    mutating func addCosts(page: [String: Any], todayStart: Date) {
        for bucket in JSON.array(page["data"]) {
            let start = JSON.number(bucket["start_time"]).map { Date(timeIntervalSince1970: $0) }
            for result in JSON.array(bucket["results"]) {
                guard let value = JSON.number(JSON.dict(result["amount"])?["value"]) else { continue }
                monthCost += value
                if let start, start >= todayStart { todayCost += value }
            }
        }
    }

    /// Adds one page of /usage/completions buckets.
    mutating func addUsage(page: [String: Any]) {
        for bucket in JSON.array(page["data"]) {
            for result in JSON.array(bucket["results"]) {
                inputTokens += JSON.number(result["input_tokens"]) ?? 0
                outputTokens += JSON.number(result["output_tokens"]) ?? 0
                requests += JSON.number(result["num_model_requests"]) ?? 0
            }
        }
    }

    var report: AIUsageReport {
        AIUsageReport(
            headline: "\(AIFormat.money(monthCost)) this month",
            menuBarFigure: AIFormat.money(monthCost),
            rows: [
                "Today — \(AIFormat.money(todayCost))",
                "This month — \(AIFormat.money(monthCost))",
                "Tokens this month — \(AIFormat.count(inputTokens)) in · \(AIFormat.count(outputTokens)) out",
                "Requests this month — \(AIFormat.grouped(requests))",
            ],
            note: "Tokens and requests count text and chat models.")
    }
}

// MARK: - Anthropic
// Cost: GET /v1/organizations/cost_report — `amount` is a decimal STRING in
// cents ("123.45" = $1.23); each UTC day appears only after it ends.
// Usage: GET /v1/organizations/usage_report/messages — uncached_input_tokens,
// cache_read_input_tokens, cache_creation.{ephemeral_5m,ephemeral_1h}_input_tokens,
// output_tokens; a bucket is returned only after it ends (~30 min delay).
// https://platform.claude.com/docs/en/manage-claude/usage-cost-api

struct AnthropicUsage: Equatable {
    var monthCostCents: Double = 0
    var monthInput: Double = 0
    var monthOutput: Double = 0
    var todayInput: Double = 0
    var todayOutput: Double = 0

    mutating func addCosts(page: [String: Any]) {
        for bucket in JSON.array(page["data"]) {
            for result in JSON.array(bucket["results"]) {
                monthCostCents += JSON.number(result["amount"]) ?? 0
            }
        }
    }

    /// Input tokens of every kind (uncached, cache reads, cache writes) and
    /// output tokens in one page of usage buckets.
    static func tokens(in page: [String: Any]) -> (input: Double, output: Double) {
        var input = 0.0, output = 0.0
        for bucket in JSON.array(page["data"]) {
            for result in JSON.array(bucket["results"]) {
                input += JSON.number(result["uncached_input_tokens"]) ?? 0
                input += JSON.number(result["cache_read_input_tokens"]) ?? 0
                let creation = JSON.dict(result["cache_creation"])
                input += JSON.number(creation?["ephemeral_5m_input_tokens"]) ?? 0
                input += JSON.number(creation?["ephemeral_1h_input_tokens"]) ?? 0
                output += JSON.number(result["output_tokens"]) ?? 0
            }
        }
        return (input, output)
    }

    var report: AIUsageReport {
        let dollars = monthCostCents / 100
        return AIUsageReport(
            headline: "\(AIFormat.money(dollars)) this month",
            menuBarFigure: AIFormat.money(dollars),
            rows: [
                "This month — \(AIFormat.money(dollars))",
                "Tokens today — \(AIFormat.count(todayInput)) in · \(AIFormat.count(todayOutput)) out",
                "Tokens this month — \(AIFormat.count(monthInput + todayInput)) in · \(AIFormat.count(monthOutput + todayOutput)) out",
            ],
            note: "Cost covers finished UTC days; tokens arrive within about 30 minutes.")
    }
}

// MARK: - Ollama on this Mac
// GET http://127.0.0.1:11434/api/ps — models[]: name, size, size_vram, expires_at.
// GET /api/tags — models[]: name, size (bytes on disk).
// https://docs.ollama.com/api/ps · https://docs.ollama.com/api/tags

struct OllamaLocalStatus: Equatable {
    struct Loaded: Equatable {
        var name: String
        var size: Double
        var expiresAt: Date?
    }

    var loaded: [Loaded] = []
    var installedCount = 0
    var installedBytes: Double = 0

    mutating func addRunning(page: [String: Any]) {
        loaded = JSON.array(page["models"]).compactMap { model in
            guard let name = model["name"] as? String ?? model["model"] as? String else { return nil }
            return Loaded(name: name,
                          size: JSON.number(model["size_vram"]) ?? JSON.number(model["size"]) ?? 0,
                          expiresAt: (model["expires_at"] as? String).flatMap(AIUsagePeriod.parseDate))
        }
    }

    mutating func addInstalled(page: [String: Any]) {
        let models = JSON.array(page["models"])
        installedCount = models.count
        installedBytes = models.reduce(0) { $0 + (JSON.number($1["size"]) ?? 0) }
    }

    func report(now: Date) -> AIUsageReport {
        let headline: String
        switch loaded.count {
        case 0: headline = "running, no model loaded"
        case 1: headline = "1 model loaded"
        default: headline = "\(loaded.count) models loaded"
        }
        var rows = loaded.map { model -> String in
            var row = "\(model.name) — \(AIFormat.bytes(model.size)) in memory"
            if let expires = model.expiresAt, expires > now {
                row += ", unloads \(AIFormat.until(expires, from: now))"
            }
            return row
        }
        rows.append("Installed — \(installedCount) model\(installedCount == 1 ? "" : "s"), \(AIFormat.bytes(installedBytes))")
        return AIUsageReport(headline: headline, menuBarFigure: "\(loaded.count)", rows: rows,
                             note: "Ollama keeps no usage history on this Mac — this is what is loaded now.")
    }
}

// MARK: - Ollama Cloud
// GET https://ollama.com/api/balance — included{balance_usd, allowance_usd,
// period{from, until}}, purchased{balance_usd}; legacy plans: session /
// weekly {remaining_percent, resets_at}.
// GET https://ollama.com/api/usage?range=30d — totals{request_count, usage_usd,
// input_tokens, cached_input_tokens, output_tokens}.
// https://docs.ollama.com/api/balance · https://docs.ollama.com/api/cloud-usage

struct OllamaCloudUsage: Equatable {
    var includedBalance: Double?
    var allowance: Double?
    var renews: Date?
    var purchasedBalance: Double?
    var sessionRemaining: Double?
    var sessionResets: Date?
    var weeklyRemaining: Double?
    var weeklyResets: Date?
    var spent30d: Double?
    var requests30d: Double?
    var tokens30d: Double?

    mutating func addBalance(page: [String: Any]) {
        if let included = JSON.dict(page["included"]) {
            includedBalance = JSON.number(included["balance_usd"])
            allowance = JSON.number(included["allowance_usd"])
            renews = (JSON.dict(included["period"])?["until"] as? String).flatMap(AIUsagePeriod.parseDate)
        }
        purchasedBalance = JSON.number(JSON.dict(page["purchased"])?["balance_usd"])
        if let session = JSON.dict(page["session"]) {
            sessionRemaining = JSON.number(session["remaining_percent"])
            sessionResets = (session["resets_at"] as? String).flatMap(AIUsagePeriod.parseDate)
        }
        if let weekly = JSON.dict(page["weekly"]) {
            weeklyRemaining = JSON.number(weekly["remaining_percent"])
            weeklyResets = (weekly["resets_at"] as? String).flatMap(AIUsagePeriod.parseDate)
        }
    }

    mutating func addUsage(page: [String: Any]) {
        guard let totals = JSON.dict(page["totals"]) else { return }
        spent30d = JSON.number(totals["usage_usd"])
        requests30d = JSON.number(totals["request_count"])
        let tokens = ["input_tokens", "cached_input_tokens", "output_tokens"].compactMap { JSON.number(totals[$0]) }
        tokens30d = tokens.isEmpty ? nil : tokens.reduce(0, +)
    }

    func report(now: Date) -> AIUsageReport {
        var rows: [String] = []
        var headline = "linked"
        var figure = "—"
        if let balance = includedBalance {
            var row = "Plan — \(AIFormat.money(balance))"
            if let allowance { row += " of \(AIFormat.money(allowance))" }
            row += " left"
            if let renews, renews > now { row += ", renews \(AIFormat.until(renews, from: now))" }
            rows.append(row)
            headline = allowance.map { "\(AIFormat.money(balance)) of \(AIFormat.money($0)) left" }
                ?? "\(AIFormat.money(balance)) left"
            figure = AIFormat.money(balance)
        }
        if let purchasedBalance { rows.append("Purchased credit — \(AIFormat.money(purchasedBalance))") }
        if let sessionRemaining {
            var row = "Session — \(Int(sessionRemaining.rounded()))% left"
            if let sessionResets, sessionResets > now { row += ", resets \(AIFormat.until(sessionResets, from: now))" }
            rows.append(row)
            headline = "\(Int(sessionRemaining.rounded()))% of session left"
            figure = "\(Int(sessionRemaining.rounded()))%"
        }
        if let weeklyRemaining {
            var row = "Week — \(Int(weeklyRemaining.rounded()))% left"
            if let weeklyResets, weeklyResets > now { row += ", resets \(AIFormat.until(weeklyResets, from: now))" }
            rows.append(row)
        }
        var last30: [String] = []
        if let spent30d { last30.append(AIFormat.money(spent30d)) }
        if let requests30d { last30.append("\(AIFormat.grouped(requests30d)) requests") }
        if let tokens30d { last30.append("\(AIFormat.count(tokens30d)) tokens") }
        if !last30.isEmpty { rows.append("Last 30 days — " + last30.joined(separator: " · ")) }
        return AIUsageReport(headline: headline, menuBarFigure: figure, rows: rows)
    }
}

// MARK: - OpenRouter
// GET https://openrouter.ai/api/v1/key — data{usage, usage_daily,
// usage_monthly, limit, limit_remaining (null = no limit), is_management_key}.
// GET /api/v1/credits (management key only) — data{total_credits, total_usage}.
// https://openrouter.ai/docs/api/api-reference/api-keys/get-current-api-key

struct OpenRouterUsage: Equatable {
    var today: Double?
    var month: Double?
    var allTime: Double?
    var keyLimitRemaining: Double?
    var isManagementKey = false
    var credits: Double?
    var creditsUsed: Double?

    mutating func addKey(page: [String: Any]) {
        guard let data = JSON.dict(page["data"]) else { return }
        today = JSON.number(data["usage_daily"])
        month = JSON.number(data["usage_monthly"])
        allTime = JSON.number(data["usage"])
        keyLimitRemaining = JSON.number(data["limit_remaining"])
        isManagementKey = data["is_management_key"] as? Bool ?? false
    }

    mutating func addCredits(page: [String: Any]) {
        guard let data = JSON.dict(page["data"]) else { return }
        credits = JSON.number(data["total_credits"])
        creditsUsed = JSON.number(data["total_usage"])
    }

    var creditsLeft: Double? {
        guard let credits, let creditsUsed else { return nil }
        return credits - creditsUsed
    }

    var report: AIUsageReport {
        var rows: [String] = []
        if let creditsLeft, let credits {
            rows.append("Credits — \(AIFormat.money(creditsLeft)) of \(AIFormat.money(credits)) left")
        }
        if let today { rows.append("Today — \(AIFormat.money(today))") }
        if let month { rows.append("This month — \(AIFormat.money(month))") }
        if let allTime { rows.append("All time — \(AIFormat.money(allTime))") }
        if let keyLimitRemaining { rows.append("Key limit — \(AIFormat.money(keyLimitRemaining)) left") }
        if let creditsLeft {
            return AIUsageReport(headline: "\(AIFormat.money(creditsLeft)) left", menuBarFigure: AIFormat.money(creditsLeft),
                                 rows: rows)
        }
        let spent = month ?? allTime ?? 0
        return AIUsageReport(headline: "\(AIFormat.money(spent)) this month", menuBarFigure: AIFormat.money(spent),
                             rows: rows, note: "These are this key's figures. A management key also shows your credits.")
    }
}

// MARK: - DeepSeek
// GET https://api.deepseek.com/user/balance — is_available, balance_infos[]
// {currency (CNY|USD), total_balance, granted_balance, topped_up_balance} as
// decimal strings. https://api-docs.deepseek.com/api/get-user-balance

struct DeepSeekBalance: Equatable {
    struct Entry: Equatable {
        var currency: String
        var total: Double
        var granted: Double
        var toppedUp: Double
    }

    var isAvailable = true
    var entries: [Entry] = []

    init(page: [String: Any]) {
        isAvailable = page["is_available"] as? Bool ?? true
        entries = JSON.array(page["balance_infos"]).compactMap { info in
            guard let currency = info["currency"] as? String, let total = JSON.number(info["total_balance"]) else { return nil }
            return Entry(currency: currency, total: total,
                         granted: JSON.number(info["granted_balance"]) ?? 0,
                         toppedUp: JSON.number(info["topped_up_balance"]) ?? 0)
        }
    }

    var report: AIUsageReport {
        let totals = entries.map { AIFormat.money($0.total, currency: $0.currency) }
        var rows = entries.map {
            "Balance — \(AIFormat.money($0.total, currency: $0.currency)) (topped up \(AIFormat.money($0.toppedUp, currency: $0.currency)), granted \(AIFormat.money($0.granted, currency: $0.currency)))"
        }
        if !isAvailable { rows.append("Balance too low to make API calls") }
        let joined = totals.isEmpty ? "—" : totals.joined(separator: " · ")
        return AIUsageReport(headline: "\(joined) left", menuBarFigure: joined, rows: rows)
    }
}

// MARK: - Kimi (Moonshot)
// GET https://api.moonshot.ai/v1/users/me/balance (api.moonshot.cn for keys
// from the China platform) — code (0 = ok), data{available_balance,
// voucher_balance, cash_balance}; USD on .ai, CNY on .cn.
// https://platform.kimi.ai/docs/api/balance

struct MoonshotBalance: Equatable {
    var available: Double
    var voucher: Double
    var cash: Double
    var currency: String

    init?(page: [String: Any], currency: String) {
        guard let data = JSON.dict(page["data"]), let available = JSON.number(data["available_balance"]) else { return nil }
        self.available = available
        voucher = JSON.number(data["voucher_balance"]) ?? 0
        cash = JSON.number(data["cash_balance"]) ?? 0
        self.currency = currency
    }

    var report: AIUsageReport {
        AIUsageReport(
            headline: "\(AIFormat.money(available, currency: currency)) left",
            menuBarFigure: AIFormat.money(available, currency: currency),
            rows: [
                "Available — \(AIFormat.money(available, currency: currency))",
                "Cash — \(AIFormat.money(cash, currency: currency))",
                "Vouchers — \(AIFormat.money(voucher, currency: currency))",
            ])
    }
}

// MARK: - The menu bar figure

enum AIUsageStatus {
    /// Pure, unit-tested. "OpenAI $12.34  Claude $8.20" for the pinned
    /// providers that have a report, in the order given; nil when none does.
    static func text(pinned: [AIProvider], reports: [AIProvider: AIUsageReport]) -> String? {
        let parts = pinned.compactMap { provider in
            reports[provider].map { "\(provider.shortName) \($0.menuBarFigure)" }
        }
        return parts.isEmpty ? nil : parts.joined(separator: "  ")
    }
}
