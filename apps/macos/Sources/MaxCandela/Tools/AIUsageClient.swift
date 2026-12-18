import Foundation

/// The network half of AI Usage: one documented read-only request (or a few)
/// per provider, turned into an `AIUsageReport` by the parsers in AIUsage.
///
/// Keys go only to their provider's own API host. Two things hold that line:
/// every URL here is a hard-coded `https://` provider endpoint (Ollama on this
/// Mac is the one `http://127.0.0.1` exception), and `SameHostRedirects`
/// refuses any redirect to a different host, so a key can't be forwarded.
/// The session is ephemeral: no cookies, no cache, nothing written to disk.
final class AIUsageClient {
    /// Fills in Gemini's figures; set by AIUsageTool once Google sign-in is
    /// wired up (GoogleUsage). Nil → Gemini reports `unreadable`.
    var googleFetcher: ((Date) async throws -> AIUsageReport)?

    /// Claude Code's logs on this Mac — files, not a request.
    let claudeCode = ClaudeCodeLogReader()

    private let session: URLSession
    /// Which Moonshot platform the key belongs to, learnt from the first
    /// answer: keys from platform.kimi.ai and platform.moonshot.cn don't cross.
    private var moonshotHost = "api.moonshot.ai"

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.httpAdditionalHeaders = ["Accept": "application/json"]
        session = URLSession(configuration: configuration, delegate: SameHostRedirects(), delegateQueue: nil)
    }

    func fetch(_ provider: AIProvider, key: String?, now: Date = Date()) async throws -> AIUsageReport {
        let key = key ?? ""
        let monthStart = AIUsagePeriod.monthStart(of: now)
        let todayStart = AIUsagePeriod.dayStart(of: now)
        let bearer = ["Authorization": "Bearer \(key)"]

        switch provider {
        case .openAI:
            var usage = OpenAIUsage()
            let since = "\(Int(monthStart.timeIntervalSince1970))"
            for page in try await pages("https://api.openai.com/v1/organization/costs",
                                        query: ["start_time": since, "bucket_width": "1d", "limit": "31"],
                                        headers: bearer) {
                usage.addCosts(page: page, todayStart: todayStart)
            }
            for page in try await pages("https://api.openai.com/v1/organization/usage/completions",
                                        query: ["start_time": since, "bucket_width": "1d", "limit": "31"],
                                        headers: bearer) {
                usage.addUsage(page: page)
            }
            return usage.report

        case .anthropic:
            // The version every example in the Usage & Cost API docs sends.
            let headers = ["x-api-key": key, "anthropic-version": "2026-10-21"]
            var usage = AnthropicUsage()
            for page in try await pages("https://api.anthropic.com/v1/organizations/cost_report",
                                        query: ["starting_at": AIUsagePeriod.rfc3339(monthStart), "limit": "31"],
                                        headers: headers) {
                usage.addCosts(page: page)
            }
            // Finished days this month in daily buckets, then today's finished
            // hours — a daily bucket appears only once its day has ended.
            for page in try await pages("https://api.anthropic.com/v1/organizations/usage_report/messages",
                                        query: ["starting_at": AIUsagePeriod.rfc3339(monthStart),
                                                "bucket_width": "1d", "limit": "31"],
                                        headers: headers) {
                let tokens = AnthropicUsage.tokens(in: page)
                usage.monthInput += tokens.input
                usage.monthOutput += tokens.output
            }
            for page in try await pages("https://api.anthropic.com/v1/organizations/usage_report/messages",
                                        query: ["starting_at": AIUsagePeriod.rfc3339(todayStart),
                                                "bucket_width": "1h", "limit": "24"],
                                        headers: headers) {
                let tokens = AnthropicUsage.tokens(in: page)
                usage.todayInput += tokens.input
                usage.todayOutput += tokens.output
            }
            return usage.report

        case .claudeCode:
            return try await claudeCode.read(now: now)

        case .google:
            guard let googleFetcher else { throw AIUsageError.unreadable }
            return try await googleFetcher(now)

        case .ollamaLocal:
            var status = OllamaLocalStatus()
            do {
                status.addRunning(page: try await get("http://127.0.0.1:11434/api/ps"))
                status.addInstalled(page: try await get("http://127.0.0.1:11434/api/tags"))
            } catch AIUsageError.unreachable {
                throw AIUsageError.notRunning
            }
            return status.report(now: now)

        case .ollamaCloud:
            var usage = OllamaCloudUsage()
            usage.addBalance(page: try await get("https://ollama.com/api/balance", headers: bearer))
            // Usage is the extra; the balance alone is still worth showing.
            if let page = try? await get("https://ollama.com/api/usage", query: ["range": "30d"], headers: bearer) {
                usage.addUsage(page: page)
            }
            return usage.report(now: now)

        case .openRouter:
            var usage = OpenRouterUsage()
            do {
                let page = try await get("https://openrouter.ai/api/v1/key", headers: bearer)
                guard JSON.dict(page["data"]) != nil else { throw AIUsageError.unreadable }
                usage.addKey(page: page)
                if usage.isManagementKey {
                    usage.addCredits(page: try await get("https://openrouter.ai/api/v1/credits", headers: bearer))
                }
            } catch let error as AIUsageError where error.isRejection {
                // A management key that /key won't describe still reads credits.
                usage.addCredits(page: try await get("https://openrouter.ai/api/v1/credits", headers: bearer))
            }
            return usage.report

        case .deepSeek:
            return DeepSeekBalance(page: try await get("https://api.deepseek.com/user/balance", headers: bearer)).report

        case .moonshot:
            let hosts = [moonshotHost] + ["api.moonshot.ai", "api.moonshot.cn"].filter { $0 != moonshotHost }
            var lastError: Error = AIUsageError.keyRejected
            for host in hosts {
                do {
                    let page = try await get("https://\(host)/v1/users/me/balance", headers: bearer)
                    guard let balance = MoonshotBalance(page: page, currency: host.hasSuffix(".cn") ? "CNY" : "USD")
                    else { throw AIUsageError.unreadable }
                    moonshotHost = host
                    return balance.report
                } catch let error as AIUsageError where error.isRejection {
                    lastError = error
                }
            }
            throw lastError
        }
    }

    // MARK: Requests

    /// One GET, decoded as a JSON object, with HTTP and network failures
    /// mapped to the few cases the menu can explain.
    func get(_ base: String, query: [String: String] = [:], headers: [String: String] = [:]) async throws -> [String: Any] {
        guard var components = URLComponents(string: base) else { throw AIUsageError.unreadable }
        if !query.isEmpty {
            components.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else { throw AIUsageError.unreadable }
        var request = URLRequest(url: url)
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AIUsageError.unreachable(host: url.host ?? base)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200..<300: break
        case 401: throw AIUsageError.keyRejected
        case 403:
            // Forbidden usually means "real key, wrong kind" — say why in the
            // provider's words when it gives them.
            if let message = AIUsageError.providerMessage(in: data) { throw AIUsageError.denied(message) }
            throw AIUsageError.keyRejected
        case 429: throw AIUsageError.rateLimited
        default:
            if let message = AIUsageError.providerMessage(in: data) { throw AIUsageError.refused(message) }
            throw AIUsageError.badResponse(status: status)
        }
        guard let object = JSON.object(data) else { throw AIUsageError.unreadable }
        return object
    }

    /// Follows `has_more` / `next_page` (OpenAI and Anthropic paginate the same
    /// way), at most a few pages — a month of daily buckets is one page.
    private func pages(_ base: String, query: [String: String], headers: [String: String]) async throws -> [[String: Any]] {
        var results: [[String: Any]] = []
        var query = query
        for _ in 0..<6 {
            let page = try await get(base, query: query, headers: headers)
            // Without its list of buckets an answer would add up to "$0.00".
            guard page["data"] is [Any] else { throw AIUsageError.unreadable }
            results.append(page)
            guard page["has_more"] as? Bool == true, let next = page["next_page"] as? String, !next.isEmpty else { break }
            query["page"] = next
        }
        return results
    }
}

/// Refuses a redirect to any other host or scheme, so a provider key is never
/// sent anywhere but where it was meant to go. (The refused 3xx then surfaces
/// as `badResponse`.)
final class SameHostRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        let original = task.originalRequest?.url
        let sameHost = original?.host != nil && original?.host == request.url?.host
            && original?.scheme == request.url?.scheme
        completionHandler(sameHost ? request : nil)
    }
}
