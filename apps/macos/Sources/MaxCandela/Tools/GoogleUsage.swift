import AppKit
import AuthenticationServices
import CryptoKit

// Gemini usage, the one provider that can't be read with a pasted key: Google
// publishes no usage endpoint for a Gemini API key, so the figures come from
// Cloud Monitoring, which needs the user to sign in with Google (OAuth) and
// name the Cloud project their key belongs to. Checked 2026-12-14:
//  - OAuth for installed apps, PKCE (S256), no client secret:
//    https://developers.google.com/identity/protocols/oauth2/native-app
//  - macOS apps use an *iOS*-type client and its reversed-client-ID scheme as
//    the redirect: https://developers.google.com/identity/sign-in/ios/start-integrating
//    (no listening socket, so no network.server entitlement).
//  - Scope monitoring.read; metrics serviceruntime …/api/request_count on
//    consumed_api, and generativelanguage …/generate_content_usage_output_token_count
//    (BETA): https://docs.cloud.google.com/monitoring/api/metrics_gcp_d_h
// Google reports requests and output tokens there, not money; input tokens
// exist only as rate-quota metrics, so they are not shown.

// MARK: - OAuth (pure parts unit-tested)

enum GoogleAuth {
    static let scope = "https://www.googleapis.com/auth/monitoring.read"
    static let authorizationEndpoint = "https://accounts.google.com/o/oauth2/v2/auth"
    static let tokenEndpoint = "https://oauth2.googleapis.com/token"
    static let revokeEndpoint = "https://oauth2.googleapis.com/revoke"

    /// The OAuth client ID (an iOS-type client in the Google Cloud console),
    /// from Info.plist `GoogleOAuthClientID`. Empty → Gemini isn't offered.
    /// DEBUG builds can take it from `MAXCANDELA_GOOGLE_CLIENT_ID`, since a
    /// bare `swift run` binary has no Info.plist.
    static var clientID: String {
        #if DEBUG
        if let override = ProcessInfo.processInfo.environment["MAXCANDELA_GOOGLE_CLIENT_ID"], !override.isEmpty {
            return override
        }
        #endif
        return (Bundle.main.object(forInfoDictionaryKey: "GoogleOAuthClientID") as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
    }

    static var isConfigured: Bool { redirectScheme(for: clientID) != nil }

    /// Pure. "123-abc.apps.googleusercontent.com" → "com.googleusercontent.apps.123-abc",
    /// the "iOS URL scheme" the console shows for the client. Nil for anything
    /// that isn't a Google client ID.
    static func redirectScheme(for clientID: String) -> String? {
        let suffix = ".apps.googleusercontent.com"
        guard clientID.hasSuffix(suffix) else { return nil }
        let prefix = clientID.dropLast(suffix.count)
        guard !prefix.isEmpty, prefix.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }) else { return nil }
        return "com.googleusercontent.apps.\(prefix)"
    }

    static func redirectURI(scheme: String) -> String { "\(scheme):/oauthredirect" }

    /// A PKCE code verifier: 64 random bytes, base64url — 86 characters,
    /// inside RFC 7636's 43…128.
    static func makeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return base64URL(Data(bytes))
    }

    /// Pure. S256: base64url(SHA-256(verifier)), no padding.
    static func challenge(for verifier: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// Pure, unit-tested.
    static func authorizationURL(clientID: String, redirectURI: String, challenge: String, state: String) -> URL? {
        var components = URLComponents(string: authorizationEndpoint)
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scope),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
        ]
        return components?.url
    }

    /// Pure, unit-tested. The authorization code from the redirect, or why
    /// there isn't one. A state that doesn't match is treated as an attack,
    /// not a glitch: the code is refused.
    static func code(from callback: URL, expectedState: String) -> Result<String, GoogleSignInError> {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        if let error = value("error") {
            return .failure(error == "access_denied" ? .denied : .failed("Google said: \(error)"))
        }
        guard value("state") == expectedState else { return .failure(.failed("The sign-in answer didn't match the request.")) }
        guard let code = value("code"), !code.isEmpty else { return .failure(.failed("Google sent no sign-in code.")) }
        return .success(code)
    }

    /// Pure. application/x-www-form-urlencoded, for the token endpoint.
    static func formBody(_ fields: [(String, String)]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let body = fields.map { key, value in
            "\(key)=\(value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")"
        }.joined(separator: "&")
        return Data(body.utf8)
    }
}

enum GoogleSignInError: Error, Equatable {
    case denied
    case failed(String)
}

// MARK: - Gemini figures (pure, unit-tested)

struct GeminiUsage: Equatable {
    var requestsToday: Double = 0
    var requestsMonth: Double = 0
    var outputToday: Double?
    var outputMonth: Double?

    /// Pure. Every point of every series in a timeSeries.list page, added up.
    /// `int64Value` arrives as a JSON string; `doubleValue` as a number.
    static func sum(_ page: [String: Any]) -> Double {
        JSON.array(page["timeSeries"]).reduce(0) { total, series in
            total + JSON.array(series["points"]).reduce(0) { sum, point in
                let value = JSON.dict(point["value"])
                return sum + (JSON.number(value?["int64Value"]) ?? JSON.number(value?["doubleValue"]) ?? 0)
            }
        }
    }

    var report: AIUsageReport {
        var rows = [
            "Requests today — \(AIFormat.grouped(requestsToday))",
            "Requests this month — \(AIFormat.grouped(requestsMonth))",
        ]
        if let outputToday { rows.append("Output tokens today — \(AIFormat.count(outputToday))") }
        if let outputMonth { rows.append("Output tokens this month — \(AIFormat.count(outputMonth))") }
        return AIUsageReport(
            headline: "\(AIFormat.grouped(requestsMonth)) requests this month",
            menuBarFigure: "\(AIFormat.count(requestsMonth)) req",
            rows: rows,
            note: "Google reports requests and tokens here, not money — AI Studio's Spend page has the cost.")
    }
}

// MARK: - Sign-in and fetching

/// Holds the Google session: the refresh token in the Keychain, the access
/// token in memory, the chosen project in UserDefaults.
final class GoogleUsage: NSObject, ASWebAuthenticationPresentationContextProviding {
    enum SignInOutcome {
        case success
        case failure(String)
        case cancelled
    }

    private static let projectKey = "com.maxcandela.aiusage.googleProject"
    static let keychainAccount = "google"

    var projectID: String? {
        get { UserDefaults.standard.string(forKey: Self.projectKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.projectKey) }
    }

    private var accessToken: String?
    private var accessTokenExpiry = Date.distantPast
    private var authSession: ASWebAuthenticationSession?
    private var anchor: NSWindow?
    private let urlSession = URLSession(configuration: .ephemeral, delegate: SameHostRedirects(), delegateQueue: nil)

    /// Pure, unit-tested. Google's project-ID rules: 6–30 characters,
    /// lowercase letters, digits and hyphens, starting with a letter and not
    /// ending with a hyphen. Trims and lowercases what was typed.
    static func validProjectID(_ text: String) -> String? {
        let id = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard (6...30).contains(id.count), let first = id.first, first.isLetter, first.isASCII,
              id.last != "-",
              id.allSatisfy({ ($0.isASCII && ($0.isLetter || $0.isNumber)) || $0 == "-" }) else { return nil }
        return id
    }

    // MARK: Sign-in

    func signIn(completion: @escaping (SignInOutcome) -> Void) {
        let clientID = GoogleAuth.clientID
        guard let scheme = GoogleAuth.redirectScheme(for: clientID) else {
            completion(.failure("This copy of MaxCandela has no Google sign-in set up."))
            return
        }
        let verifier = GoogleAuth.makeVerifier()
        let state = UUID().uuidString
        let redirectURI = GoogleAuth.redirectURI(scheme: scheme)
        guard let url = GoogleAuth.authorizationURL(clientID: clientID, redirectURI: redirectURI,
                                                    challenge: GoogleAuth.challenge(for: verifier), state: state)
        else {
            completion(.failure("Couldn't build the sign-in address."))
            return
        }

        let handler: (URL?, Error?) -> Void = { [weak self] callback, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.endSession()
                if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
                    completion(.cancelled)
                    return
                }
                guard let callback else {
                    completion(.failure(error?.localizedDescription ?? "The sign-in window closed."))
                    return
                }
                switch GoogleAuth.code(from: callback, expectedState: state) {
                case .failure(.denied):
                    completion(.cancelled)
                case .failure(.failed(let message)):
                    completion(.failure(message))
                case .success(let code):
                    Task {
                        let outcome = await self.exchange(code: code, verifier: verifier,
                                                          clientID: clientID, redirectURI: redirectURI)
                        await MainActor.run { completion(outcome) }
                    }
                }
            }
        }

        let session: ASWebAuthenticationSession
        if #available(macOS 14.4, *) {
            session = ASWebAuthenticationSession(url: url, callback: .customScheme(scheme), completionHandler: handler)
        } else {
            session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme, completionHandler: handler)
        }
        session.presentationContextProvider = self
        authSession = session
        anchor = Self.makeAnchor()
        NSApp.activate(ignoringOtherApps: true)
        if !session.start() {
            endSession()
            completion(.failure("macOS couldn't open the Google sign-in window."))
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        anchor ?? Self.makeAnchor() ?? NSWindow()
    }

    private func endSession() {
        authSession = nil
        anchor?.orderOut(nil)
        anchor = nil
    }

    /// A tiny invisible window to hang the sign-in prompt from — an accessory
    /// app has no window of its own. Same approach as the StoreKit anchor in
    /// MenuBarController, on the screen under the pointer.
    private static func makeAnchor() -> NSWindow? {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main
        else { return nil }
        let bounds = screen.frame
        let window = NSWindow(contentRect: NSRect(x: bounds.midX - 1, y: bounds.midY + bounds.height / 6, width: 2, height: 2),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.orderFrontRegardless()
        return window
    }

    private func exchange(code: String, verifier: String, clientID: String, redirectURI: String) async -> SignInOutcome {
        do {
            let answer = try await postToken([
                ("client_id", clientID), ("code", code), ("code_verifier", verifier),
                ("grant_type", "authorization_code"), ("redirect_uri", redirectURI),
            ])
            guard let refresh = answer["refresh_token"] as? String, !refresh.isEmpty else {
                return .failure("Google didn't grant lasting access. Try signing in again.")
            }
            guard KeychainStore.write(refresh, for: Self.keychainAccount) else {
                return .failure("The Keychain refused to store the Google sign-in.")
            }
            remember(answer)
            return .success
        } catch AIUsageError.refused(let message) {
            return .failure(message)
        } catch {
            return .failure("Couldn't reach Google to finish signing in.")
        }
    }

    /// Forgets the sign-in here and asks Google to revoke it, best effort.
    /// True when no sign-in is left in the Keychain.
    @discardableResult
    func signOut() -> Bool {
        if let refresh = KeychainStore.read(Self.keychainAccount) {
            var request = URLRequest(url: URL(string: GoogleAuth.revokeEndpoint)!)
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            request.httpBody = GoogleAuth.formBody([("token", refresh)])
            urlSession.dataTask(with: request).resume()
        }
        let removed = KeychainStore.delete(Self.keychainAccount)
        accessToken = nil
        accessTokenExpiry = .distantPast
        projectID = nil
        return removed
    }

    // MARK: Tokens

    private func remember(_ answer: [String: Any]) {
        accessToken = answer["access_token"] as? String
        let lifetime = JSON.number(answer["expires_in"]) ?? 3600
        // A minute's margin so a token never expires mid-request.
        accessTokenExpiry = Date().addingTimeInterval(lifetime - 60)
    }

    private func validAccessToken() async throws -> String {
        if let accessToken, Date() < accessTokenExpiry { return accessToken }
        let refresh: String
        switch KeychainStore.lookup(Self.keychainAccount) {
        case .found(let value): refresh = value
        case .locked: throw AIUsageError.keyUnavailable
        case .missing: throw AIUsageError.keyRejected
        }
        do {
            let answer = try await postToken([
                ("client_id", GoogleAuth.clientID), ("grant_type", "refresh_token"), ("refresh_token", refresh),
            ])
            remember(answer)
        } catch AIUsageError.refused {
            // invalid_grant: revoked, expired (7 days while the consent screen
            // is in Testing) or the password changed — sign in again.
            throw AIUsageError.keyRejected
        }
        guard let accessToken else { throw AIUsageError.unreadable }
        return accessToken
    }

    private func postToken(_ fields: [(String, String)]) async throws -> [String: Any] {
        var request = URLRequest(url: URL(string: GoogleAuth.tokenEndpoint)!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = GoogleAuth.formBody(fields)
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch {
            throw AIUsageError.unreachable(host: "oauth2.googleapis.com")
        }
        let object = JSON.object(data) ?? [:]
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            // Google's trouble, not a refusal: the sign-in is still good.
            if status == 429 { throw AIUsageError.rateLimited }
            if status >= 500 { throw AIUsageError.badResponse(status: status) }
            let reason = object["error_description"] as? String ?? object["error"] as? String ?? "sign-in refused"
            throw AIUsageError.refused(reason)
        }
        return object
    }

    // MARK: Monitoring

    func fetch(now: Date) async throws -> AIUsageReport {
        guard let project = projectID else { throw AIUsageError.refused("No Google Cloud project chosen") }
        let token = try await validAccessToken()
        let monthStart = AIUsagePeriod.monthStart(of: now)
        let todayStart = AIUsagePeriod.dayStart(of: now)
        let requests = #"metric.type="serviceruntime.googleapis.com/api/request_count" AND resource.type="consumed_api" AND resource.labels.service="generativelanguage.googleapis.com""#
        let output = #"metric.type="generativelanguage.googleapis.com/generate_content_usage_output_token_count""#

        var usage = GeminiUsage()
        usage.requestsMonth = try await total(project: project, filter: requests, from: monthStart, to: now, token: token)
        usage.requestsToday = try await total(project: project, filter: requests, from: todayStart, to: now, token: token)
        // A BETA metric: if Google renames or withholds it, the request
        // counts still stand.
        usage.outputMonth = try? await total(project: project, filter: output, from: monthStart, to: now, token: token)
        usage.outputToday = try? await total(project: project, filter: output, from: todayStart, to: now, token: token)
        return usage.report
    }

    /// One series per query: summed over the whole interval and across every
    /// label (model, response code…), so the answer is a single number.
    private func total(project: String, filter: String, from start: Date, to end: Date, token: String) async throws -> Double {
        let seconds = max(60, Int(end.timeIntervalSince(start).rounded(.up)))
        var query: [(String, String)] = [
            ("filter", filter),
            ("interval.startTime", AIUsagePeriod.rfc3339(start)),
            ("interval.endTime", AIUsagePeriod.rfc3339(end)),
            ("aggregation.alignmentPeriod", "\(seconds)s"),
            ("aggregation.perSeriesAligner", "ALIGN_SUM"),
            ("aggregation.crossSeriesReducer", "REDUCE_SUM"),
            ("view", "FULL"),
        ]
        var sum = 0.0
        for _ in 0..<4 {
            var components = URLComponents(string: "https://monitoring.googleapis.com/v3/projects/\(project)/timeSeries")
            components?.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
            guard let url = components?.url else { throw AIUsageError.unreadable }
            var request = URLRequest(url: url)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            let (data, response): (Data, URLResponse)
            do {
                (data, response) = try await urlSession.data(for: request)
            } catch {
                throw AIUsageError.unreachable(host: "monitoring.googleapis.com")
            }
            let object = JSON.object(data) ?? [:]
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            switch status {
            case 200: break
            case 401: throw AIUsageError.keyRejected
            case 429: throw AIUsageError.rateLimited
            default:
                // Google's own sentence ("Cloud Monitoring API has not been
                // used in project …", "Permission … denied") is the useful one.
                if let message = JSON.dict(object["error"])?["message"] as? String {
                    throw AIUsageError.refused(message)
                }
                throw AIUsageError.badResponse(status: status)
            }
            sum += GeminiUsage.sum(object)
            guard let next = object["nextPageToken"] as? String, !next.isEmpty else { break }
            query.removeAll { $0.0 == "pageToken" }
            query.append(("pageToken", next))
        }
        return sum
    }
}
