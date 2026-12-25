import AppKit
import StoreKit

/// Asks for an App Store rating — once per app version, and only of someone
/// who has plainly got value out of the app.
///
/// The bar is deliberately high, because a prompt shown to the wrong person
/// earns a one-star review rather than nothing. Two routes reach it:
///
/// **The boost** (`boostWasSwitchedOn`):
///  - someone with Pro running — a paying customer *or* a trial user.
///    Trial users were excluded until 2026-11-22; with 0 ratings on the
///    store that cost more than it protected, and the usage bar below already
///    selects people who keep coming back. Never an expired trial: they have
///    just met the paywall;
///  - who has switched the boost on at least `minimumBoosts` times;
///  - over at least `minimumDays` days.
///
/// **The tools** (`menuActionWasChosen`), added 2026-12-13 because the boost
/// route never reaches anyone on a Mac without an XDR panel, nor anyone who
/// only uses the tools — and after 14 days that is every free user:
///  - someone who chose a row in the menu on at least `minimumActiveDays`
///    different days, over at least `minimumDays` days;
///  - in any licence state, free users included — but never within
///    `paywallQuietPeriod` of the paywall having been shown, which is what
///    the boost route's "never expired" rule was protecting against.
///
/// Both routes: never on hardware where macOS is reported to break the
/// display adjustments, and one ask per version between them.
/// Apple additionally caps the system prompt at three showings a year and
/// may show nothing at all; this code cannot tell which.
enum ReviewPrompt {
    static let minimumBoosts = 10
    static let minimumDays = 7
    static let minimumActiveDays = 5
    /// How long after a paywall the tools route stays quiet.
    static let paywallQuietPeriod: TimeInterval = 3 * 86_400

    private enum Key {
        static let count = "com.maxcandela.review.boostCount"
        static let first = "com.maxcandela.review.firstBoostAt"
        static let askedVersion = "com.maxcandela.review.askedVersion"
        static let activeDays = "com.maxcandela.review.activeDayCount"
        static let lastActiveDay = "com.maxcandela.review.lastActiveDay"
        static let firstActive = "com.maxcandela.review.firstActiveAt"
        static let paywallShownAt = "com.maxcandela.review.paywallShownAt"
    }

    // MARK: - Pure, unit-tested

    static func shouldAsk(license: StoreManager.LicenseState, boostCount: Int, firstBoost: Date?,
                          lastAskedVersion: String?, currentVersion: String,
                          boostReportedBroken: Bool, now: Date = Date()) -> Bool {
        guard license != .expired, !boostReportedBroken, boostCount >= minimumBoosts,
              lastAskedVersion != currentVersion, let firstBoost
        else { return false }
        return now.timeIntervalSince(firstBoost) >= Double(minimumDays) * 86_400
    }

    static func shouldAskForToolUse(activeDays: Int, firstActive: Date?, paywallShownAt: Date?,
                                    lastAskedVersion: String?, currentVersion: String,
                                    boostReportedBroken: Bool, now: Date = Date()) -> Bool {
        guard !boostReportedBroken, activeDays >= minimumActiveDays,
              lastAskedVersion != currentVersion, let firstActive
        else { return false }
        if let paywallShownAt, now.timeIntervalSince(paywallShownAt) < paywallQuietPeriod { return false }
        return now.timeIntervalSince(firstActive) >= Double(minimumDays) * 86_400
    }

    /// The local calendar day `date` falls on, as `yyyy-MM-dd`.
    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Counts a use on `today` — only the first one of each day moves the count.
    static func recordingUse(on today: String, lastDay: String?, count: Int) -> (lastDay: String, count: Int) {
        lastDay == today ? (today, count) : (today, count + 1)
    }

    // MARK: - Hooks

    /// Call each time the user switches the boost on. Counts it and, when the
    /// bar is met, asks a few seconds later — not on top of the click.
    static func boostWasSwitchedOn(license: StoreManager.LicenseState, defaults: UserDefaults = .standard) {
        defaults.set(defaults.integer(forKey: Key.count) + 1, forKey: Key.count)
        if defaults.object(forKey: Key.first) == nil {
            defaults.set(Date().timeIntervalSince1970, forKey: Key.first)
        }
        let first = Date(timeIntervalSince1970: defaults.double(forKey: Key.first))
        guard shouldAsk(license: license,
                        boostCount: defaults.integer(forKey: Key.count),
                        firstBoost: first,
                        lastAskedVersion: defaults.string(forKey: Key.askedVersion),
                        currentVersion: currentVersion,
                        boostReportedBroken: KnownIssues.gammaLiftReportedBroken)
        else { return }
        ask(defaults: defaults)
    }

    /// Call when the user chooses any row of the status menu (wired to
    /// `NSMenu.didSendActionNotification`, which the Search Tools panel also
    /// posts). A paywall row has already shown its alert by then — the alert
    /// is modal inside the action — so `paywallWasShown` has run first.
    static func menuActionWasChosen(defaults: UserDefaults = .standard, now: Date = Date()) {
        let (day, count) = recordingUse(on: dayKey(for: now),
                                        lastDay: defaults.string(forKey: Key.lastActiveDay),
                                        count: defaults.integer(forKey: Key.activeDays))
        defaults.set(day, forKey: Key.lastActiveDay)
        defaults.set(count, forKey: Key.activeDays)
        if defaults.object(forKey: Key.firstActive) == nil {
            defaults.set(now.timeIntervalSince1970, forKey: Key.firstActive)
        }
        let paywall = defaults.object(forKey: Key.paywallShownAt) == nil ? nil
            : Date(timeIntervalSince1970: defaults.double(forKey: Key.paywallShownAt))
        guard shouldAskForToolUse(activeDays: count,
                                  firstActive: Date(timeIntervalSince1970: defaults.double(forKey: Key.firstActive)),
                                  paywallShownAt: paywall,
                                  lastAskedVersion: defaults.string(forKey: Key.askedVersion),
                                  currentVersion: currentVersion,
                                  boostReportedBroken: KnownIssues.gammaLiftReportedBroken,
                                  now: now)
        else { return }
        ask(defaults: defaults)
    }

    /// Call whenever the paywall is shown, for any reason.
    static func paywallWasShown(defaults: UserDefaults = .standard, now: Date = Date()) {
        defaults.set(now.timeIntervalSince1970, forKey: Key.paywallShownAt)
    }

    private static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
    }

    private static func ask(defaults: UserDefaults) {
        let previous = defaults.string(forKey: Key.askedVersion)
        let requestedAt = Date().timeIntervalSince1970
        defaults.set(currentVersion, forKey: Key.askedVersion)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            // "Turn Boost On" on an expired trial shows the paywall only after
            // an async licence check — after the menu action that got us here.
            // If a paywall appeared in the meantime, stand down and leave this
            // version's ask for another day.
            if defaults.double(forKey: Key.paywallShownAt) >= requestedAt {
                defaults.set(previous, forKey: Key.askedVersion)
                return
            }
            #if DEBUG
            // The dev auto-unlock reports "licensed", and a dev run has no
            // store listing to rate.
            NSLog("MaxCandela: would ask for an App Store rating now (skipped in DEBUG)")
            #else
            // Not under a menu that is still open.
            StayOpenMenu.whenClosed { SKStoreReviewController.requestReview() }
            #endif
        }
    }
}
