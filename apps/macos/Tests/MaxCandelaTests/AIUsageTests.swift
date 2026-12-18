import XCTest
@testable import MaxCandela

/// AI Usage's pure half: each provider's documented example response, read
/// into the figures the menu shows. The payloads are the examples from the
/// provider docs cited in AIUsage.swift (trimmed to the fields we read), so a
/// failure here means the parser disagrees with the documentation.
final class AIUsageTests: XCTestCase {

    private func page(_ json: String) -> [String: Any] {
        JSON.object(Data(json.utf8)) ?? [:]
    }

    private func date(_ text: String) -> Date {
        AIUsagePeriod.parseDate(text)!
    }

    // MARK: - OpenAI

    func testOpenAICostsSumTheMonthAndPickOutToday() {
        var usage = OpenAIUsage()
        let today = date("2026-12-14T00:00:00Z")
        // Two daily buckets: Dec 13 ($0.06 + $1.00) and Dec 14 ($0.50).
        usage.addCosts(page: page("""
        {"object":"page","data":[
          {"object":"bucket","start_time":\(Int(date("2026-12-13T00:00:00Z").timeIntervalSince1970)),"end_time":0,
           "results":[{"object":"organization.costs.result","amount":{"value":0.06,"currency":"usd"},"line_item":null,"project_id":null},
                      {"object":"organization.costs.result","amount":{"value":1.0,"currency":"usd"}}]},
          {"object":"bucket","start_time":\(Int(today.timeIntervalSince1970)),"end_time":0,
           "results":[{"object":"organization.costs.result","amount":{"value":0.5,"currency":"usd"}}]}
        ],"has_more":false,"next_page":null}
        """), todayStart: today)
        XCTAssertEqual(usage.monthCost, 1.56, accuracy: 0.0001)
        XCTAssertEqual(usage.todayCost, 0.5, accuracy: 0.0001)
    }

    func testOpenAIUsageAddsTokensAndRequests() {
        var usage = OpenAIUsage()
        let bucket = """
        {"object":"page","data":[{"object":"bucket","start_time":1,"end_time":2,"results":[
          {"object":"organization.usage.completions.result","input_tokens":1000,"output_tokens":500,
           "input_cached_tokens":800,"num_model_requests":5}]}],"has_more":true,"next_page":"page_AAAA"}
        """
        usage.addUsage(page: page(bucket))
        usage.addUsage(page: page(bucket))
        XCTAssertEqual(usage.inputTokens, 2000)
        XCTAssertEqual(usage.outputTokens, 1000)
        XCTAssertEqual(usage.requests, 10)
        usage.monthCost = 12.3
        XCTAssertEqual(usage.report.headline, "$12.30 this month")
        XCTAssertEqual(usage.report.rows[2], "Tokens this month — 2K in · 1K out")
    }

    // MARK: - Anthropic

    func testAnthropicCostIsCentsAsAString() {
        var usage = AnthropicUsage()
        // Docs: "123.45" in "USD" represents $1.23.
        usage.addCosts(page: page("""
        {"data":[{"starting_at":"2026-12-01T00:00:00Z","ending_at":"2026-12-02T00:00:00Z",
          "results":[{"currency":"USD","amount":"123.78912","workspace_id":null,"description":null}]},
         {"starting_at":"2026-12-02T00:00:00Z","ending_at":"2026-12-03T00:00:00Z",
          "results":[{"currency":"USD","amount":"76.21088"}]}],
         "has_more":false,"next_page":null}
        """))
        XCTAssertEqual(usage.monthCostCents, 200, accuracy: 0.0001)
        XCTAssertEqual(usage.report.headline, "$2.00 this month")
    }

    func testAnthropicTokensCountEveryKindOfInput() {
        let tokens = AnthropicUsage.tokens(in: page("""
        {"data":[{"starting_at":"2026-12-14T00:00:00Z","ending_at":"2026-12-14T01:00:00Z","results":[
          {"uncached_input_tokens":100,"cache_read_input_tokens":50,
           "cache_creation":{"ephemeral_1h_input_tokens":5,"ephemeral_5m_input_tokens":10},
           "output_tokens":200,"server_tool_use":{"web_search_requests":10},"model":"claude-opus-5-5"}]}],
         "has_more":false,"next_page":null}
        """))
        XCTAssertEqual(tokens.input, 165)
        XCTAssertEqual(tokens.output, 200)
    }

    // MARK: - Ollama

    func testOllamaLocalReadsLoadedAndInstalledModels() {
        var status = OllamaLocalStatus()
        status.addRunning(page: page("""
        {"models":[{"name":"mistral:latest","model":"mistral:latest","size":5137025024,
          "digest":"2ae6f6dd","details":{"family":"llama"},
          "expires_at":"2024-06-04T14:38:31.83753-07:00","size_vram":5137025024}]}
        """))
        status.addInstalled(page: page("""
        {"models":[{"name":"mistral:latest","size":4109865159},{"name":"llama3.2:latest","size":2019393189}]}
        """))
        XCTAssertEqual(status.loaded.count, 1)
        XCTAssertEqual(status.loaded[0].name, "mistral:latest")
        XCTAssertEqual(status.installedCount, 2)
        let report = status.report(now: date("2024-06-04T21:34:31Z"))
        XCTAssertEqual(report.headline, "1 model loaded")
        XCTAssertEqual(report.menuBarFigure, "1")
        XCTAssertTrue(report.rows[0].hasSuffix("unloads in 5 min"), report.rows[0])
        XCTAssertTrue(report.rows[1].hasPrefix("Installed — 2 models"), report.rows[1])
    }

    func testOllamaCloudBalanceAndLegacyLimits() {
        var current = OllamaCloudUsage()
        current.addBalance(page: page("""
        {"included":{"balance_usd":3.2,"allowance_usd":20,
          "period":{"from":"2026-12-01T00:00:00Z","until":"2026-12-31T00:00:00Z"}},
         "purchased":{"balance_usd":5}}
        """))
        current.addUsage(page: page("""
        {"totals":{"request_count":1234,"usage_usd":4.1,"input_tokens":1000000,"cached_input_tokens":0,
          "output_tokens":100000,"partial":false},"buckets":[]}
        """))
        let report = current.report(now: date("2026-12-14T00:00:00Z"))
        XCTAssertEqual(report.headline, "$3.20 of $20.00 left")
        XCTAssertEqual(report.menuBarFigure, "$3.20")
        XCTAssertTrue(report.rows.contains("Purchased credit — $5.00"))
        XCTAssertTrue(report.rows.contains("Last 30 days — $4.10 · 1,234 requests · 1.1M tokens"))

        var legacy = OllamaCloudUsage()
        legacy.addBalance(page: page("""
        {"session":{"remaining_percent":80,"resets_at":"2026-12-14T05:00:00Z"},
         "weekly":{"remaining_percent":55.4,"resets_at":"2026-12-16T00:00:00Z"}}
        """))
        let legacyReport = legacy.report(now: date("2026-12-14T03:00:00Z"))
        XCTAssertEqual(legacyReport.headline, "80% of session left")
        XCTAssertEqual(legacyReport.rows, ["Session — 80% left, resets in 2 h", "Week — 55% left, resets in 45 h"])
    }

    // MARK: - OpenRouter

    func testOpenRouterKeyAndManagementCredits() {
        var key = OpenRouterUsage()
        key.addKey(page: page("""
        {"data":{"label":"sk-or-v1-abc","usage":12.5,"usage_daily":0.4,"usage_weekly":2,"usage_monthly":4.2,
          "limit":null,"limit_remaining":null,"is_free_tier":false,"is_management_key":false}}
        """))
        XCTAssertFalse(key.isManagementKey)
        XCTAssertNil(key.keyLimitRemaining)
        XCTAssertEqual(key.report.headline, "$4.20 this month")
        XCTAssertEqual(key.report.rows, ["Today — $0.40", "This month — $4.20", "All time — $12.50"])

        var management = OpenRouterUsage()
        management.addCredits(page: page(#"{"data":{"total_credits":20,"total_usage":7.5}}"#))
        XCTAssertEqual(management.report.headline, "$12.50 left")
        XCTAssertEqual(management.report.rows.first, "Credits — $12.50 of $20.00 left")
    }

    // MARK: - DeepSeek and Kimi

    func testDeepSeekBalanceStringsAndCurrency() {
        let balance = DeepSeekBalance(page: page("""
        {"is_available":true,"balance_infos":[{"currency":"CNY","total_balance":"110.00",
          "granted_balance":"10.00","topped_up_balance":"100.00"}]}
        """))
        XCTAssertEqual(balance.entries, [.init(currency: "CNY", total: 110, granted: 10, toppedUp: 100)])
        XCTAssertEqual(balance.report.headline, "¥110.00 left")
        XCTAssertFalse(balance.report.rows.contains("Balance too low to make API calls"))

        let empty = DeepSeekBalance(page: page(#"{"is_available":false,"balance_infos":[{"currency":"USD","total_balance":"0.00","granted_balance":"0.00","topped_up_balance":"0.00"}]}"#))
        XCTAssertTrue(empty.report.rows.contains("Balance too low to make API calls"))
    }

    func testMoonshotBalance() {
        let json = page(#"{"code":0,"data":{"available_balance":49.58894,"voucher_balance":46.58893,"cash_balance":3.00001},"scode":"0x0","status":true}"#)
        let balance = MoonshotBalance(page: json, currency: "USD")
        XCTAssertEqual(balance?.report.headline, "$49.59 left")
        XCTAssertEqual(balance?.report.rows.last, "Vouchers — $46.59")
        XCTAssertNil(MoonshotBalance(page: page(#"{"code":1,"error":"x"}"#), currency: "USD"))
    }

    // MARK: - Shared helpers

    func testLenientNumbers() {
        XCTAssertEqual(JSON.number("110.00"), 110)
        XCTAssertEqual(JSON.number(NSNumber(value: 3)), 3)
        XCTAssertNil(JSON.number(true), "a JSON boolean is not an amount")
        XCTAssertNil(JSON.number("n/a"))
        for wild in ["nan", "inf", "-inf", "1e300"] {
            XCTAssertNil(JSON.number(wild), "\(wild) would crash where the menu makes it an Int")
        }
        XCTAssertNil(JSON.number(nil))
    }

    func testFormatting() {
        XCTAssertEqual(AIFormat.money(12.3), "$12.30")
        XCTAssertEqual(AIFormat.money(0), "$0.00")
        XCTAssertEqual(AIFormat.count(950), "950")
        XCTAssertEqual(AIFormat.count(12_345), "12K")
        XCTAssertEqual(AIFormat.count(1_234_567), "1.2M")
        XCTAssertEqual(AIFormat.count(1_000_000), "1M")
        XCTAssertEqual(AIFormat.grouped(1234), "1,234")
        let now = date("2026-12-14T12:00:00Z")
        XCTAssertEqual(AIFormat.until(now.addingTimeInterval(4 * 60), from: now), "in 4 min")
        XCTAssertEqual(AIFormat.until(now.addingTimeInterval(-60), from: now), "now")
        XCTAssertEqual(AIFormat.ago(now.addingTimeInterval(-30), from: now), "just now")
        XCTAssertEqual(AIFormat.ago(now.addingTimeInterval(-3 * 60), from: now), "3 min ago")
    }

    func testPeriodsAreUTC() {
        let now = date("2026-12-14T23:30:00-08:00") // already Dec 15 in UTC
        XCTAssertEqual(AIUsagePeriod.rfc3339(AIUsagePeriod.monthStart(of: now)), "2026-12-01T00:00:00Z")
        XCTAssertEqual(AIUsagePeriod.rfc3339(AIUsagePeriod.dayStart(of: now)), "2026-12-15T00:00:00Z")
        XCTAssertNotNil(AIUsagePeriod.parseDate("2024-06-04T14:38:31.83753-07:00"))
        XCTAssertNotNil(AIUsagePeriod.parseDate("2024-06-04T14:38:31Z"))
    }

    func testMenuBarTextFollowsThePinnedOrder() {
        let reports: [AIProvider: AIUsageReport] = [
            .openAI: AIUsageReport(headline: "", menuBarFigure: "$12.34", rows: []),
            .anthropic: AIUsageReport(headline: "", menuBarFigure: "$8.20", rows: []),
        ]
        XCTAssertEqual(AIUsageStatus.text(pinned: [.anthropic, .openAI], reports: reports), "Claude $8.20  OpenAI $12.34")
        // Pinned but not fetched yet: left out, not shown as a dash.
        XCTAssertEqual(AIUsageStatus.text(pinned: [.deepSeek, .openAI], reports: reports), "OpenAI $12.34")
        XCTAssertNil(AIUsageStatus.text(pinned: [], reports: reports))
    }

    // MARK: - Google

    func testGoogleRedirectSchemeIsTheReversedClientID() {
        XCTAssertEqual(GoogleAuth.redirectScheme(for: "123-abc.apps.googleusercontent.com"),
                       "com.googleusercontent.apps.123-abc")
        XCTAssertNil(GoogleAuth.redirectScheme(for: ""))
        XCTAssertNil(GoogleAuth.redirectScheme(for: "not-a-client-id"))
        XCTAssertNil(GoogleAuth.redirectScheme(for: ".apps.googleusercontent.com"))
    }

    func testPKCEChallengeMatchesRFC7636() {
        // RFC 7636, Appendix B.
        XCTAssertEqual(GoogleAuth.challenge(for: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"),
                       "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        let verifier = GoogleAuth.makeVerifier()
        XCTAssertTrue((43...128).contains(verifier.count))
        XCTAssertNil(verifier.rangeOfCharacter(from: CharacterSet(charactersIn: "+/=")))
    }

    func testAuthorizationURLAsksForMonitoringReadWithS256() throws {
        let url = try XCTUnwrap(GoogleAuth.authorizationURL(
            clientID: "123-abc.apps.googleusercontent.com",
            redirectURI: "com.googleusercontent.apps.123-abc:/oauthredirect", challenge: "CH", state: "ST"))
        let items = Dictionary(uniqueKeysWithValues: (URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(url.host, "accounts.google.com")
        XCTAssertEqual(items["scope"], "https://www.googleapis.com/auth/monitoring.read")
        XCTAssertEqual(items["code_challenge_method"], "S256")
        XCTAssertEqual(items["response_type"], "code")
        XCTAssertNil(items["client_secret"])
    }

    func testCallbackRefusesAMismatchedState() throws {
        let good = try XCTUnwrap(URL(string: "com.googleusercontent.apps.1:/oauthredirect?state=ST&code=4/abc"))
        XCTAssertEqual(GoogleAuth.code(from: good, expectedState: "ST"), .success("4/abc"))
        XCTAssertNotEqual(GoogleAuth.code(from: good, expectedState: "OTHER"), .success("4/abc"))
        let denied = try XCTUnwrap(URL(string: "com.googleusercontent.apps.1:/oauthredirect?error=access_denied&state=ST"))
        XCTAssertEqual(GoogleAuth.code(from: denied, expectedState: "ST"), .failure(.denied))
    }

    func testFormBodyEncodesReservedCharacters() {
        let body = String(data: GoogleAuth.formBody([("code", "4/a+b c"), ("grant_type", "authorization_code")]), encoding: .utf8)
        XCTAssertEqual(body, "code=4%2Fa%2Bb%20c&grant_type=authorization_code")
    }

    func testGoogleProjectIDRules() {
        XCTAssertEqual(GoogleUsage.validProjectID("  My-Project-123 "), "my-project-123")
        XCTAssertNil(GoogleUsage.validProjectID("short"))
        XCTAssertNil(GoogleUsage.validProjectID("1starts-with-digit"))
        XCTAssertNil(GoogleUsage.validProjectID("ends-with-hyphen-"))
        XCTAssertNil(GoogleUsage.validProjectID("has spaces inside"))
        XCTAssertNil(GoogleUsage.validProjectID(String(repeating: "a", count: 31)))
    }

    func testTimeSeriesSumReadsInt64StringsAndDoubles() {
        let total = GeminiUsage.sum(page("""
        {"timeSeries":[{"metric":{"type":"serviceruntime.googleapis.com/api/request_count"},
          "points":[{"interval":{"startTime":"2026-12-01T00:00:00Z","endTime":"2026-12-14T12:00:00Z"},
                     "value":{"int64Value":"1204"}},
                    {"interval":{},"value":{"int64Value":"6"}}]},
         {"points":[{"value":{"doubleValue":0.5}}]}]}
        """))
        XCTAssertEqual(total, 1210.5)
        XCTAssertEqual(GeminiUsage.sum([:]), 0, "no series (no traffic yet) is zero, not an error")
        let report = GeminiUsage(requestsToday: 6, requestsMonth: 1204, outputToday: nil, outputMonth: 2_500_000).report
        XCTAssertEqual(report.headline, "1,204 requests this month")
        XCTAssertEqual(report.rows.last, "Output tokens this month — 2.5M")
    }

    func testEveryKeyedProviderSaysWhereItsKeyGoes() {
        for provider in AIProvider.allCases where provider.takesKey {
            XCTAssertFalse(provider.linkExplanation.isEmpty, "\(provider)")
            XCTAssertNotNil(provider.keyPage, "\(provider)")
            XCTAssertFalse(provider.apiHost.isEmpty, "\(provider)")
        }
    }

    func testProviderErrorSentencesAreShown() {
        func data(_ json: String) -> Data { Data(json.utf8) }
        // Anthropic and OpenAI wrap the sentence in an error object.
        XCTAssertEqual(AIUsageError.providerMessage(in: data("""
            {"type":"error","error":{"type":"permission_error","message":"This key can't read usage."}}
            """)), "This key can't read usage.")
        // Ollama sends a bare string.
        XCTAssertEqual(AIUsageError.providerMessage(in: data(#"{"error":"unauthorized"}"#)), "unauthorized")
        XCTAssertNil(AIUsageError.providerMessage(in: data("<html>Forbidden</html>")))
        XCTAssertNil(AIUsageError.providerMessage(in: data(#"{"error":{"message":"  "}}"#)))

        let denied = AIUsageError.denied("This key can't read usage.")
        XCTAssertEqual(denied.message(for: .anthropic), "This key can't read usage",
                       "the dialog adds its own full stop")
        XCTAssertEqual(denied.headline, "key rejected")
        XCTAssertTrue(denied.isRejection)
        XCTAssertTrue(AIUsageError.keyRejected.isRejection)
        XCTAssertFalse(AIUsageError.rateLimited.isRejection)

        // A key another build saved: reported, never prompted for.
        XCTAssertEqual(AIUsageError.keyUnavailable.headline, "key locked")
        XCTAssertTrue(AIUsageError.keyUnavailable.clearsFigures)
        XCTAssertTrue(AIUsageError.keyUnavailable.message(for: .openAI).contains("link it again"))
        XCTAssertFalse(AIUsageError.unreachable(host: "x").clearsFigures, "a network hiccup keeps the last figures")
    }

    func testEveryLinkDialogHasNumberedSteps() {
        for provider in AIProvider.allCases where provider != .ollamaLocal {
            XCTAssertGreaterThanOrEqual(provider.keySteps.count, 2, "\(provider)")
            XCTAssertTrue(provider.linkGuide.hasPrefix(provider.linkExplanation), "\(provider)")
            XCTAssertTrue(provider.linkGuide.contains("\n\n1. "), "\(provider)")
            XCTAssertTrue(provider.linkGuide.contains("\n\n\(provider.keySteps.count). "), "\(provider)")
        }
        XCTAssertEqual(AIProvider.ollamaLocal.linkGuide, "", "nothing to paste, no dialog")
    }

    // MARK: Claude Code on this Mac

    private func reply(_ id: String, at date: Date, input: Int = 10, cacheWrite: Int = 100,
                       cacheRead: Int = 1000, output: Int = 50) -> String {
        let stamp = ISO8601DateFormatter.string(from: date, timeZone: TimeZone(identifier: "UTC")!,
                                                formatOptions: [.withInternetDateTime, .withFractionalSeconds])
        return #"{"parentUuid":"x","type":"assistant","timestamp":"\#(stamp)","message":{"id":"\#(id)","model":"claude-opus-5-5","usage":{"input_tokens":\#(input),"cache_creation_input_tokens":\#(cacheWrite),"cache_read_input_tokens":\#(cacheRead),"output_tokens":\#(output),"service_tier":"standard"}}}"#
    }

    func testClaudeCodeCountsEachReplyOnce() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var tally = ClaudeCodeTally()
        // One reply is logged once per content block, with the same id.
        tally.add(line: Data(reply("msg_a", at: now.addingTimeInterval(-60)).utf8))
        tally.add(line: Data(reply("msg_a", at: now.addingTimeInterval(-59)).utf8))
        // A later line for the same reply with a larger figure wins that field.
        tally.add(line: Data(reply("msg_a", at: now.addingTimeInterval(-58), output: 80).utf8))
        tally.add(line: Data(reply("msg_b", at: now.addingTimeInterval(-30), input: 1, cacheWrite: 0, cacheRead: 0, output: 2).utf8))
        // Not replies: a user line quoting usage, garbage, an assistant line without usage.
        tally.add(line: Data(#"{"type":"user","timestamp":"2027-01-15T08:00:00Z","message":{"id":"msg_c","usage":{"output_tokens":5}}}"#.utf8))
        tally.add(line: Data("not json".utf8))
        tally.add(line: Data(#"{"type":"assistant","timestamp":"2027-01-15T08:00:00Z","message":{"id":"msg_d"}}"#.utf8))

        XCTAssertEqual(tally.replies.count, 2)
        let totals = tally.totals(since: now.addingTimeInterval(-3600))
        XCTAssertEqual(totals.input, 1110 + 1, "uncached + cache writes + cache reads")
        XCTAssertEqual(totals.output, 80 + 2)
        XCTAssertEqual(totals.replies, 2)
    }

    func testClaudeCodeTimestampsMatchTheFormatter() {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        for text in ["2026-12-13T08:21:59.364Z", "2026-01-01T00:00:00.000Z", "2028-02-29T23:59:59.999Z",
                     "1999-12-31T12:00:00.5Z", "2026-03-01T00:00:00.123456Z"] {
            let fast = try! XCTUnwrap(ClaudeCodeTally.utcDate(text), text)
            let slow = try! XCTUnwrap(formatter.date(from: text), text)
            XCTAssertEqual(fast.timeIntervalSince1970, slow.timeIntervalSince1970, accuracy: 0.001, text)
        }
        XCTAssertEqual(ClaudeCodeTally.utcDate("2026-12-13T08:21:59Z")?.timeIntervalSince1970,
                       AIUsagePeriod.parseDate("2026-12-13T08:21:59Z")?.timeIntervalSince1970)
        // Any other shape is left to the formatter.
        XCTAssertNil(ClaudeCodeTally.utcDate("2026-12-13T08:21:59.364+09:00"))
        XCTAssertNil(ClaudeCodeTally.utcDate("2026-13-13T08:21:59.364Z"))
        XCTAssertNil(ClaudeCodeTally.utcDate("yesterday"))
        XCTAssertNil(ClaudeCodeTally.utcDate("2026-12-13T08:21:59.\(String(repeating: "9", count: 40))Z"),
                     "a damaged line is skipped, not a crash")
    }

    func testClaudeCodeFieldReaderAgreesWithFullParsing() {
        // Values that trip a naive reader: escaped quotes and braces in text,
        // a nested "usage" inside the content, keys in another order.
        let lines = [
            #"{"type":"assistant","message":{"content":[{"type":"text","text":"a \"quoted\" {brace} \\"}],"id":"msg_1","usage":{"input_tokens":3,"output_tokens":4}},"timestamp":"2026-12-13T08:21:59.364Z"}"#,
            #"{"timestamp":"2026-12-13T08:22:00.000Z","message":{"id":"msg_2","content":[{"type":"tool_result","content":{"usage":{"output_tokens":999}}}],"usage":{"cache_read_input_tokens":7,"output_tokens":1}},"type":"assistant"}"#,
            #"{"type":"user","toolUseResult":{"type":"assistant","message":{"id":"msg_3","usage":{"output_tokens":5}}},"timestamp":"2026-12-13T08:23:00.000Z"}"#,
            #"{ "type" : "assistant" , "timestamp" : "2026-12-13T08:24:00Z" , "message" : { "id" : "msg_4" , "usage" : { "output_tokens" : 2 } } }"#,
        ]
        var fast = ClaudeCodeTally(), slow = ClaudeCodeTally()
        for line in lines {
            fast.add(line: Data(line.utf8))
            slow.add(object: JSON.object(Data(line.utf8))!)
        }
        XCTAssertEqual(fast.replies, slow.replies)
        XCTAssertEqual(Set(fast.replies.keys), ["msg_1", "msg_2", "msg_4"])
        XCTAssertEqual(fast.replies["msg_2"]?.output, 1, "the reply's own usage, not one quoted in its content")
    }

    func testClaudeCodeWindowsAndReport() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var tally = ClaudeCodeTally()
        tally.add(line: Data(reply("h", at: now.addingTimeInterval(-10 * 60), input: 1_000_000, cacheWrite: 0, cacheRead: 0, output: 200_000).utf8))
        tally.add(line: Data(reply("five", at: now.addingTimeInterval(-2 * 3600), input: 2_000_000, cacheWrite: 0, cacheRead: 0, output: 0).utf8))
        tally.add(line: Data(reply("week", at: now.addingTimeInterval(-3 * 86400), input: 4_000_000, cacheWrite: 0, cacheRead: 0, output: 0).utf8))
        tally.add(line: Data(reply("old", at: now.addingTimeInterval(-8 * 86400)).utf8))

        let report = tally.report(now: now)
        XCTAssertEqual(report.headline, "1.2M last hour · 7.2M in 7 days")
        XCTAssertEqual(report.menuBarFigure, "1.2M")
        XCTAssertEqual(report.rows, [
            "Last hour — 1M in · 200K out",
            "Last 5 hours — 3M in · 200K out",
            "Last 7 days — 7M in · 200K out",
            "Replies in 7 days — 3",
        ])
        tally.prune(before: now.addingTimeInterval(-ClaudeCodeLogReader.window))
        XCTAssertNil(tally.replies["old"])
        XCTAssertEqual(tally.replies.count, 3)
    }

    func testClaudeCodeConsumeStopsAtTheLastWholeLine() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let first = reply("one", at: now) + "\n"
        let noise = #"{"type":"attachment","content":"no tokens here"}"# + "\n"
        let second = reply("two", at: now)
        let cut = second.index(second.startIndex, offsetBy: second.count / 2)

        var tally = ClaudeCodeTally()
        let partial = Data((first + noise + String(second[..<cut])).utf8)
        XCTAssertEqual(tally.consume(partial), first.utf8.count + noise.utf8.count,
                       "a line still being written is left for the next read")
        XCTAssertEqual(Set(tally.replies.keys), ["one"])

        XCTAssertEqual(tally.consume(Data((second + "\n").utf8)), second.utf8.count + 1)
        XCTAssertEqual(Set(tally.replies.keys), ["one", "two"])
        XCTAssertEqual(tally.consume(Data("no newline at all".utf8)), 0)
    }

    func testClaudeCodeReaderReadsOnlyWhatWasAppended() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("cc-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let session = root.appendingPathComponent("projects/-Users-me-app", isDirectory: true)
        let subagents = session.appendingPathComponent("1234/subagents", isDirectory: true)
        try fm.createDirectory(at: subagents, withIntermediateDirectories: true)

        XCTAssertEqual(ClaudeCodeLogReader.logsFolder(in: root)?.lastPathComponent, "projects")
        XCTAssertEqual(ClaudeCodeLogReader.logsFolder(in: root.appendingPathComponent("projects"))?.lastPathComponent, "projects")
        XCTAssertNil(ClaudeCodeLogReader.logsFolder(in: session))

        let now = Date()
        let log = session.appendingPathComponent("1234.jsonl")
        try Data((reply("a", at: now.addingTimeInterval(-60), output: 1) + "\n").utf8).write(to: log)
        try Data((reply("sub", at: now.addingTimeInterval(-60), output: 10) + "\n").utf8)
            .write(to: subagents.appendingPathComponent("agent-1.jsonl"))
        // A file untouched for longer than the window is not even opened.
        let stale = session.appendingPathComponent("0000.jsonl")
        try Data((reply("stale", at: now.addingTimeInterval(-60), output: 1000) + "\n").utf8).write(to: stale)
        try fm.setAttributes([.modificationDate: now.addingTimeInterval(-8 * 86400)], ofItemAtPath: stale.path)

        let reader = ClaudeCodeLogReader()
        let logs = try XCTUnwrap(ClaudeCodeLogReader.logsFolder(in: root))
        XCTAssertEqual(reader.scan(logs: logs, now: now).rows[3], "Replies in 7 days — 2")

        // Append a new reply plus a repeat of the first one (as a resume does).
        let handle = try FileHandle(forWritingTo: log)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data((reply("b", at: now, output: 100) + "\n" + reply("a", at: now, output: 1) + "\n").utf8))
        try handle.close()
        let report = reader.scan(logs: logs, now: now.addingTimeInterval(1))
        XCTAssertEqual(report.rows[3], "Replies in 7 days — 3")
        XCTAssertEqual(report.rows[0], "Last hour — 3.3K in · 111 out")
    }

    func testUnlinkSaysWhatGoesAndWhereToDeleteTheKey() {
        for provider in AIProvider.allCases {
            XCTAssertFalse(provider.unlinkExplanation.isEmpty, "\(provider)")
            // A pasted key keeps working at its provider: every one of them
            // gets a page to delete it on, and the dialog says so.
            if provider.takesKey {
                XCTAssertNotNil(provider.revokePage, "\(provider)")
                XCTAssertTrue(provider.unlinkExplanation.contains("keeps working"), "\(provider)")
            } else {
                XCTAssertNil(provider.revokePage, "\(provider): nothing to delete elsewhere")
            }
        }
        XCTAssertEqual(AIProvider.anthropic.revokePage?.absoluteString, "https://platform.claude.com/keys/admin-keys")
        XCTAssertTrue(AIProvider.anthropic.unlinkExplanation.contains("Delete admin key"))
        // Every link dialog but local Ollama's says up front how to stop it.
        for provider in AIProvider.allCases where provider != .ollamaLocal {
            XCTAssertTrue(provider.linkGuide.contains("To stop it later"), "\(provider)")
        }
        XCTAssertTrue(AIProvider.google.unlinkExplanation.contains("revoke"))
        XCTAssertEqual(KeychainStore.label("anthropic"), "MaxCandela — anthropic")
    }

    func testClaudeKeyButtonOpensAPageThatExistsOnEveryAccount() {
        // keys/admin-keys renders "Page not found" on an individual account;
        // Settings ▸ Organization is where Anthropic's docs start.
        XCTAssertEqual(AIProvider.anthropic.keyPage?.absoluteString,
                       "https://platform.claude.com/settings/organization")
    }
}
