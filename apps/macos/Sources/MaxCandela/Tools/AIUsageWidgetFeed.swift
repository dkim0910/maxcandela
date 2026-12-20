import Foundation

// What AI Usage hands its widget (WidgetFeed → WidgetShare → the extension).
// The widget's own types (AIUsageWidgetData) know nothing of the app; this is
// where a provider's report becomes one of its accounts. Pure, unit-tested.

extension AIUsageWidgetData.Account {
    /// The widget keeps this many of an account's rows; its largest size has
    /// room for no more.
    static let rowLimit = 6

    /// - report: the last good figures, which stay through a network hiccup;
    /// - error: why the last read failed, if it did;
    /// - saved: what the widget was showing for this account before this run
    ///   of the app read anything. It stands until something is read: a
    ///   widget that goes blank each time the app starts would be worse than
    ///   one that is a little old and says so.
    init(provider: AIProvider, report: AIUsageReport?, error: AIUsageError?, updatedAt: Date?, saved: Self?) {
        if let report {
            self.init(id: provider.rawValue, name: provider.title, headline: report.headline,
                      figure: report.menuBarFigure, rows: Self.rows(of: report),
                      problem: error?.headline, updatedAt: updatedAt,
                      limits: report.planLimits.map(AIUsageWidgetData.Limit.all(of:)) ?? [])
        } else if let error {
            self.init(id: provider.rawValue, name: provider.title, headline: nil, figure: nil,
                      problem: error.headline, updatedAt: nil)
        } else if let saved, saved.id == provider.rawValue {
            self = saved
        } else {
            self.init(id: provider.rawValue, name: provider.title, headline: nil, figure: nil,
                      problem: nil, updatedAt: nil)
        }
    }
}

extension AIUsageWidgetData.Account {
    /// The menu's rows, made fit for a picture that stays up for minutes:
    ///  - a Claude plan's limit rows go: the widget draws those as rings and
    ///    bars from the figures themselves, with a clock time for the reset;
    ///  - "…, unloads in 4 min" loses its ending, which was right when
    ///    written and is wrong a few minutes later.
    static func rows(of report: AIUsageReport) -> [String] {
        var rows = report.rows
        if report.planLimits != nil {
            rows.removeAll { AIUsageWidgetData.split($0).label.hasSuffix(" limit") }
        }
        return Array(rows.map(withoutCountdown).prefix(rowLimit))
    }

    /// Drops a trailing ", <word> in 12 min" (or h, days, "now"): the form
    /// every provider's row uses for a time still to come (AIFormat.until).
    static func withoutCountdown(_ row: String) -> String {
        row.replacingOccurrences(of: #", \p{L}+ (in \d+ (min|h|days)|now)$"#, with: "",
                                 options: .regularExpression)
    }
}

extension AIUsageWidgetData.Limit {
    /// A Claude plan's limits, in the menu's order.
    static func all(of plan: ClaudePlanLimits) -> [Self] {
        let windows: [(String, ClaudePlanLimits.Window?)] = [
            ("5-hour", plan.fiveHour), ("Weekly", plan.sevenDay), ("Spend", plan.spend),
        ]
        return windows.compactMap { name, window in
            guard let window else { return nil }
            var detail: String?
            if let used = window.usedUSD, let limit = window.limitUSD {
                detail = "\(AIFormat.money(used)) of \(AIFormat.money(limit))"
            }
            return Self(name: name, used: window.used, resetsAt: window.resetsAt, detail: detail)
        }
    }
}
