import AppKit
import Foundation
import StoreKit

/// Licensing: free download, 14-day full trial, then either a monthly
/// subscription or a lifetime unlock via Apple in-app purchase.
///
/// Product IDs must match App Store Connect exactly:
///   com.maxcandela.pro.lifetime — non-consumable, $14.99
///   com.maxcandela.pro.monthly  — auto-renewable subscription, $1.99/month
///
/// Trial clock: the App Store's original purchase date (`AppTransaction`,
/// signed by Apple), so the trial runs from download, not first open, and
/// can't be reset by deleting preferences. The UserDefaults first-launch
/// stamp is only the fallback when there is no receipt (dev builds).
final class StoreManager {
    enum LicenseState: Equatable {
        case licensed
        case trial(daysRemaining: Int)
        case expired
    }

    static let shared = StoreManager()

    static let lifetimeProductID = "com.maxcandela.pro.lifetime"
    static let monthlyProductID = "com.maxcandela.pro.monthly"
    private static let productIDs: Set<String> = [lifetimeProductID, monthlyProductID]

    /// 14 since 2026-11-22 (was 5): BetterDisplay gives 14, and with the
    /// clock anchored at download a longer trial only delays revenue — it
    /// cannot be reset. 14 also lets trial users reach ReviewPrompt's 7-day bar.
    static let trialDays = 14
    private static let firstLaunchKey = "com.maxcandela.firstLaunchDate"

    private let defaults: UserDefaults
    private(set) var products: [Product] = []
    private var transactionListener: Task<Void, Never>?

    /// True when the account owns the non-consumable lifetime unlock — bought
    /// outright or granted by an IAP promo code. Unlike a subscription this can
    /// never lapse, so redemption UI has nothing left to offer these users.
    /// Refreshed by every `currentState()` call.
    private(set) var ownsLifetime = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if defaults.object(forKey: Self.firstLaunchKey) == nil {
            defaults.set(Date().timeIntervalSince1970, forKey: Self.firstLaunchKey)
        }
    }

    // MARK: - Trial clock (pure logic split out for tests)

    static func trialDaysRemaining(firstLaunch: Date, now: Date = Date(), length: Int = trialDays) -> Int {
        let elapsed = now.timeIntervalSince(firstLaunch)
        guard elapsed >= 0 else { return length }  // clock rolled back: be lenient
        let daysUsed = Int(elapsed / 86_400)
        return max(0, length - daysUsed)
    }

    /// Synchronous trial estimate from the locally-stored first-launch date.
    /// Used for the initial menu label before the async receipt check resolves.
    var trialDaysRemaining: Int {
        let stamp = defaults.double(forKey: Self.firstLaunchKey)
        return Self.trialDaysRemaining(firstLaunch: Date(timeIntervalSince1970: stamp))
    }

    /// Tamper-proof trial start: the App Store receipt's original purchase date
    /// (signed by Apple, can't be reset by deleting preferences). Falls back to
    /// the local first-launch date when no receipt is present (dev builds, or a
    /// brand-new install before the receipt syncs).
    private func trialStartDate() async -> Date {
        do {
            if case .verified(let appTransaction) = try await AppTransaction.shared {
                return appTransaction.originalPurchaseDate
            }
        } catch {
            // No receipt / unverifiable — fall back to the local stamp below.
        }
        let stamp = defaults.double(forKey: Self.firstLaunchKey)
        return Date(timeIntervalSince1970: stamp)
    }

    // MARK: - License state

    /// The current license state: a verified, unrevoked App Store entitlement
    /// wins; otherwise the trial clock decides.
    ///
    /// Main actor: it writes `ownsLifetime`, which the menu reads on the main
    /// thread. A plain `async` method runs off the caller's actor, so two
    /// overlapping checks (a licence refresh and a click) raced on that write.
    @MainActor
    func currentState() async -> LicenseState {
        #if DEBUG
        // Force a license state for testing:
        //   MAXCANDELA_FORCE_TRIAL=expired|trial|licensed
        // (real StoreKit entitlements can't be exercised outside the App Store).
        if let forced = ProcessInfo.processInfo.environment["MAXCANDELA_FORCE_TRIAL"] {
            switch forced {
            case "licensed":
                // Preview the fully-unlocked menu, lifetime included.
                ownsLifetime = true
                return .licensed
            case "expired": return .expired
            case "trial": return .trial(daysRemaining: Self.trialDays)
            default:
                // A number forces that many days remaining (0 = expired).
                if let days = Int(forced) {
                    return days > 0 ? .trial(daysRemaining: days) : .expired
                }
            }
        }
        // Otherwise debug builds stay unlocked so development isn't gated on
        // App Store Connect. Set MAXCANDELA_FORCE_PAYWALL=1 to reach the real
        // entitlement/trial-clock path below.
        if ProcessInfo.processInfo.environment["MAXCANDELA_FORCE_PAYWALL"] == nil {
            ownsLifetime = true
            return .licensed
        }
        #endif

        // Drained fully rather than returning on the first hit: the menu needs
        // to know *which* product is entitled, not just that one of them is.
        var entitled = false
        var lifetime = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  Self.productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            entitled = true
            lifetime = lifetime || transaction.productID == Self.lifetimeProductID
        }
        ownsLifetime = lifetime
        if entitled { return .licensed }

        let remaining = Self.trialDaysRemaining(firstLaunch: await trialStartDate())
        return remaining > 0 ? .trial(daysRemaining: remaining) : .expired
    }

    // MARK: - Store operations

    /// Load products from the App Store. Harmless to call repeatedly; no-ops
    /// outside an App Store environment (dev builds without a receipt).
    /// Main actor for the same reason as `currentState()`: `products` is read
    /// by the menu and the paywall on the main thread.
    @MainActor
    func loadProducts() async {
        guard products.isEmpty else { return }
        do {
            products = try await Product.products(for: Self.productIDs)
        } catch {
            NSLog("MaxCandela: could not load App Store products: \(error.localizedDescription)")
        }
    }

    func product(id: String) -> Product? {
        products.first { $0.id == id }
    }

    /// Purchase a product. Returns true if the user now holds the entitlement.
    /// `confirmIn` anchors the StoreKit confirmation sheet to a window; without
    /// it the system guesses a position, which for a menu-bar app with no
    /// windows lands wherever it pleases.
    func purchase(_ product: Product, confirmIn window: NSWindow? = nil) async throws -> Bool {
        let result: Product.PurchaseResult
        if #available(macOS 15.2, *), let window {
            result = try await product.purchase(confirmIn: window)
        } else {
            result = try await product.purchase()
        }
        switch result {
        case .success(let verification):
            if case .verified(let transaction) = verification {
                // Conversion ledger only — never on the entitlement path.
                ConversionTracker.record(result)
                await transaction.finish()
                return true
            }
            return false
        case .userCancelled, .pending:
            return false
        @unknown default:
            return false
        }
    }

    /// Ask the App Store to sync entitlements (the "Restore Purchases" path).
    func restorePurchases() async {
        try? await AppStore.sync()
    }

    /// Keep entitlements current while the app runs (renewals, refunds,
    /// purchases made on another Mac).
    func startTransactionListener(onChange: @escaping () -> Void) {
        transactionListener?.cancel()
        transactionListener = Task {
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await MainActor.run { onChange() }
                }
            }
        }
    }
}
