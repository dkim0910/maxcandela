import Foundation
import Security

/// Secrets the user pastes in (AI provider keys), kept in the login Keychain
/// — never in UserDefaults, which is a plain plist anyone can read.
///
/// Generic-password items under one service, one account per secret. The
/// file-based login keychain on purpose, not the data-protection keychain:
/// the latter needs a keychain-access-group entitlement that an unsigned
/// `swift run` binary lacks (errSecMissingEntitlement), and the item's access
/// list already ties it to this app's code signature.
///
/// **Only linking may put up a Keychain prompt.** That access list names the
/// exact build that saved the item. The App Store app keeps one signature
/// across updates and is never asked, but any other build — a test copy, a
/// debug build — gets macOS's "wants to use your confidential information"
/// prompt, and reads happen whenever the AI Usage menu opens. Daniel
/// (2026-12-14): it should ask only when he links an account. So reads and
/// deletes run with prompts switched off and fail quietly instead
/// (`withoutPrompts`); only `write`, which runs when the user links an account,
/// may still ask, and only if the quiet try failed.
///
/// Deleting another build's item, measured 2026-12-14: an item saved by an
/// earlier sandboxed test copy was deleted quietly by the next one; an item
/// saved by an unsigned command-line tool was refused (errSecInvalidOwnerEdit,
/// with or without prompts allowed). So `delete` reports whether the item is
/// really gone, and Unlink says so when it isn't.
enum KeychainStore {
    static let service = "com.maxcandela.ai-usage"

    enum Lookup: Equatable {
        case found(String)
        case missing
        /// There is an item, but this build may not open it without asking.
        case locked
    }

    /// Never prompts.
    static func lookup(_ account: String) -> Lookup {
        var query = baseQuery(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = withoutPrompts { SecItemCopyMatching(query as CFDictionary, &result) }
        switch status {
        case errSecSuccess:
            guard let data = result as? Data, let text = String(data: data, encoding: .utf8) else { return .missing }
            return .found(text)
        case errSecItemNotFound:
            return .missing
        default:
            return .locked
        }
    }

    /// The stored value, or nil (missing or locked). Never prompts.
    static func read(_ account: String) -> String? {
        if case .found(let value) = lookup(account) { return value }
        return nil
    }

    /// Replaces any existing value. False if the Keychain refused. Tries
    /// quietly first; if an item another build saved is in the way, the
    /// update may then prompt — this runs only when the user links.
    @discardableResult
    static func write(_ value: String, for account: String) -> Bool {
        let data = Data(value.utf8)
        let update = [kSecValueData as String: data] as CFDictionary
        var status = withoutPrompts { SecItemUpdate(baseQuery(account) as CFDictionary, update) }
        if status == errSecSuccess { return true }
        if status == errSecItemNotFound {
            var add = baseQuery(account)
            add[kSecValueData as String] = data
            add[kSecAttrLabel as String] = label(account)
            return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
        }
        status = SecItemUpdate(baseQuery(account) as CFDictionary, update)
        return status == errSecSuccess
    }

    /// Never prompts. True when no item is left (deleted, or there was none).
    @discardableResult
    static func delete(_ account: String) -> Bool {
        let status = withoutPrompts { SecItemDelete(baseQuery(account) as CFDictionary) }
        return status == errSecSuccess || status == errSecItemNotFound
    }

    /// The name the item carries in Keychain Access.
    static func label(_ account: String) -> String { "MaxCandela — \(account)" }

    private static let promptLock = NSLock()

    /// Runs `body` with Keychain prompts off, so a locked item fails in
    /// milliseconds (errSecAuthFailed) instead of asking. The setting is
    /// process-wide, hence the lock. Deprecated, but it is the switch the
    /// file-based keychain obeys: `kSecUseAuthenticationUIFail` is ignored
    /// there and the prompt still appeared (measured 2026-12-14).
    private static func withoutPrompts<T>(_ body: () -> T) -> T {
        promptLock.lock()
        defer { promptLock.unlock() }
        var allowed = DarwinBoolean(true)
        SecKeychainGetUserInteractionAllowed(&allowed)
        SecKeychainSetUserInteractionAllowed(false)
        defer { SecKeychainSetUserInteractionAllowed(allowed.boolValue) }
        return body()
    }

    private static func baseQuery(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }
}
