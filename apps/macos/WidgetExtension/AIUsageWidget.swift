import AppIntents
import SwiftUI
import WidgetKit

/// AI Usage: a Claude plan's limits as rings, and what the other linked
/// accounts have used or have left. Reads the file AIUsageTool keeps
/// (WidgetFeed); asks no service anything itself, so it needs no key and no
/// network.
struct AIUsageWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.Kind.aiUsage.rawValue, provider: AIUsageProvider()) { entry in
            AIUsageWidgetView(entry: entry).maxCandelaWidget(.aiUsage)
        }
        .configurationDisplayName("AI Usage")
        .description("Your Claude plan's limits, and what your linked AI accounts have used or have left.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct AIUsageEntry: TimelineEntry {
    let date: Date
    let data: AIUsageWidgetData
}

struct AIUsageProvider: TimelineProvider {
    private func saved() -> AIUsageWidgetData? {
        WidgetShare.read(AIUsageWidgetData.self, kind: .aiUsage, in: WidgetShare.folder)
    }

    func placeholder(in context: Context) -> AIUsageEntry {
        AIUsageEntry(date: Date(), data: .sample(now: Date()))
    }

    func getSnapshot(in context: Context, completion: @escaping (AIUsageEntry) -> Void) {
        let now = Date()
        let data = saved()
        // The widget gallery gets a filled-in picture when nothing is linked.
        if context.isPreview, data?.accounts.isEmpty ?? true {
            completion(AIUsageEntry(date: now, data: .sample(now: now)))
        } else {
            completion(AIUsageEntry(date: now, data: data ?? .empty))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AIUsageEntry>) -> Void) {
        let now = Date()
        let data = saved() ?? .empty
        // Now, and each moment a limit resets: a ring that would otherwise
        // go on showing a window that is over.
        let dates = [now] + data.changeDates(after: now).prefix(6)
        let entries = dates.map { AIUsageEntry(date: $0, data: data) }
        // The app asks for a reload when figures change; this is the net
        // under that, for a request the system didn't grant.
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(30 * 60))))
    }
}

struct AIUsageWidgetView: View {
    let entry: AIUsageEntry
    @Environment(\.widgetFamily) private var family

    private typealias Account = AIUsageWidgetData.Account
    private var now: Date { entry.date }
    private var accounts: [Account] { entry.data.accounts }

    var body: some View {
        if let featured = entry.data.featured {
            Group {
                switch family {
                case .systemSmall: hero(featured, rings: 2, rows: 2, figure: 40)
                case .systemMedium: medium(featured)
                default:
                    if accounts.count == 1 { hero(featured, rings: 3, rows: 6, figure: 84) } else { list }
                }
            }
            // Refresh: the app reads every linked account again, now.
            .overlay(alignment: .topTrailing) {
                CornerButton(symbol: "arrow.clockwise", label: "Refresh", intent: WidgetPressIntent(.refreshUsage))
            }
        } else {
            EmptyWidget(symbol: "gauge.with.needle", title: "AI Usage", text: "No accounts linked",
                        hint: "Link one in MaxCandela's menu, under AI Usage.")
        }
    }

    // MARK: One account with a frame to itself

    /// Its limits as rings as large as the frame allows, or its figure, and
    /// under them as many of its rows as there is room for. The rings and
    /// the figure give way in height; the text around them does not.
    private func hero(_ account: Account, rings: Int, rows: Int, figure size: CGFloat) -> some View {
        let roomy = family == .systemLarge
        return VStack(alignment: .leading, spacing: 0) {
            // In the medium size this is the left column; the button is in
            // the widget's corner, over the right one.
            WidgetHeader(symbol: "gauge.with.needle", title: account.name,
                         reserve: family == .systemMedium ? 0 : CornerButton<WidgetPressIntent>.room)
            if !account.limits.isEmpty {
                let shown = Array(account.limits.prefix(rings))
                Gap(min: 4)
                HStack(alignment: .top, spacing: roomy ? 16 : 10) {
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, limit in
                        ring(limit, roomy: roomy)
                    }
                }
                .frame(maxWidth: .infinity)
                Gap(min: 4)
                if roomy {
                    details(account.detailRows.prefix(rows), font: .callout, spacing: 5).rigid()
                } else if let first = shown.first {
                    Text("\(first.name) \(first.resetText(at: now))")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
                        .rigid()
                }
            } else if let figure = account.figure {
                Gap(min: 2)
                Text(figure)
                    .font(.system(size: size, weight: .semibold, design: .rounded))
                    .minimumScaleFactor(0.4).lineLimit(1)
                if let rest = account.headlineAfterFigure {
                    Text(rest).font(roomy ? .title2 : .subheadline).foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.7).rigid()
                }
                Gap(min: 2)
                // Few rows in the large size: they are set larger as well.
                let few = roomy && account.detailRows.count <= 3
                details(account.detailRows.prefix(rows), font: few ? .title3 : roomy ? .callout : .caption,
                        spacing: few ? 8 : roomy ? 5 : 3)
                    .rigid()
                asOf(account, font: roomy ? .footnote : .caption2).padding(.top, roomy ? 6 : 3).rigid()
            } else {
                Gap()
                Text(account.problem ?? "Checking…").font(roomy ? .title2.weight(.semibold) : .headline).rigid()
                Text("Open MaxCandela's menu to see why.")
                    .font(.footnote).foregroundStyle(.secondary).rigid()
                Gap()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Medium: one account, and the others beside it

    private func medium(_ account: Account) -> some View {
        let others = Array(accounts.filter { $0.id != account.id }.prefix(3))
        let own = Array(account.detailRows.prefix(4))
        return HStack(alignment: .top, spacing: 16) {
            hero(account, rings: 2, rows: others.isEmpty ? 0 : 2, figure: 40)
            if !others.isEmpty {
                Spread(count: others.count, ends: true) { index in
                    line(others[index], figure: others.count == 1 ? 30 : others.count == 2 ? 24 : 18)
                }
            } else if !own.isEmpty {
                // One account: the room goes to its own rows.
                Spread(count: own.count, ends: true) { index in
                    pair(own[index], size: own.count <= 2 ? 22 : own.count == 3 ? 18 : 15)
                }
            }
        }
    }

    // MARK: Large: every account

    /// How large an account is set in the list.
    private enum Density {
        case roomy, regular, dense

        var name: Font { self == .roomy ? .subheadline : self == .regular ? .footnote : .caption }
        var figure: CGFloat { self == .roomy ? 30 : self == .regular ? 22 : 18 }
        var limit: Font { self == .roomy ? .body : self == .regular ? .subheadline : .footnote }
        var bar: CGFloat { self == .roomy ? 9 : self == .regular ? 7 : 5 }
        var row: Font { self == .roomy ? .subheadline : .footnote }
        var spacing: CGFloat { self == .roomy ? 5 : self == .regular ? 4 : 2 }
    }

    /// The largest version that fits: large type with each account's rows,
    /// then ordinary type, then fewer rows, none, and last small type.
    private var list: some View {
        let rows = accounts.count <= 2 ? 4 : 2
        return ViewThatFits(in: .vertical) {
            list(rows: rows, .roomy)
            list(rows: rows, .regular)
            list(rows: 1, .regular)
            list(rows: 0, .regular)
            list(rows: 0, .dense)
        }
    }

    private func list(rows: Int, _ density: Density) -> some View {
        let shown = Array(accounts.prefix(5))
        return VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(symbol: "gauge.with.needle", title: "AI Usage", reserve: CornerButton<WidgetPressIntent>.room)
            ForEach(Array(shown.enumerated()), id: \.offset) { _, account in
                Gap(min: 5)
                VStack(alignment: .leading, spacing: density.spacing) {
                    if account.limits.isEmpty {
                        line(account, figure: density.figure, name: density.name)
                    } else {
                        Text(account.name).font(density.name).foregroundStyle(.secondary).lineLimit(1)
                        ForEach(Array(account.limits.enumerated()), id: \.offset) { _, limit in
                            bar(limit, density)
                        }
                    }
                    details(account.detailRows.prefix(rows), font: density.row, spacing: 3)
                }
                .rigid()
            }
            if accounts.count > shown.count {
                Gap(min: 3)
                Text("+\(accounts.count - shown.count) more in MaxCandela's menu")
                    .font(.caption2).foregroundStyle(.secondary).rigid()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Pieces

    private func ring(_ limit: AIUsageWidgetData.Limit, roomy: Bool) -> some View {
        let running = limit.isRunning(at: now)
        return VStack(spacing: 3) {
            Ring(fraction: running ? limit.fraction : 0, color: WidgetTint.level(limit.fraction)) { diameter in
                RingText(text: running ? limit.percentText : "–", diameter: diameter)
            }
            .frame(maxWidth: 132)
            Text(limit.name).font(roomy ? .subheadline.weight(.medium) : .caption)
                .foregroundStyle(roomy ? .primary : .secondary).lineLimit(1).rigid()
            if roomy {
                Text(limit.resetText(at: now)).font(.caption).foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.7).rigid()
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func bar(_ limit: AIUsageWidgetData.Limit, _ density: Density) -> some View {
        let running = limit.isRunning(at: now)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(limit.name).font(density.limit)
                Text(running ? (limit.detail ?? limit.percentText) : "–").font(density.limit.weight(.semibold))
                Spacer(minLength: 4)
                Text(limit.resetText(at: now)).font(density == .roomy ? .footnote : .caption)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Bar(fraction: running ? limit.fraction : 0, color: WidgetTint.level(limit.fraction),
                height: density.bar)
        }
    }

    /// One account as a line: its name over its figure, and beside the
    /// figure what it counts ("this month"), or why it is old ("offline").
    private func line(_ account: Account, figure size: CGFloat, name: Font = .caption) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(account.name).font(name).foregroundStyle(.secondary).lineLimit(1)
            if account.limits.isEmpty, let figure = account.figure {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(figure)
                        .font(.system(size: size, weight: .semibold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.6)
                    if let rest = account.problem ?? account.headlineAfterFigure {
                        Text(rest).font(size >= 28 ? .footnote : .caption).foregroundStyle(.secondary)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
            } else {
                Text(account.summary(at: now)).font(size >= 28 ? .body.weight(.semibold) : .subheadline.weight(.semibold))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
        }
    }

    /// "Last hour — 1.2M in": the label dimmed, over the figure.
    private func pair(_ row: String, size: CGFloat) -> some View {
        let parts = AIUsageWidgetData.split(row)
        return VStack(alignment: .leading, spacing: 0) {
            Text(parts.label).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            if let value = parts.value {
                Text(value).font(.system(size: size, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
    }

    /// Rows as lines: the label dimmed at the left, the figure at the right.
    private func details(_ rows: ArraySlice<String>, font: Font, spacing: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                let parts = AIUsageWidgetData.split(row)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(parts.label).foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    if let value = parts.value { Text(value).fontWeight(.medium) }
                }
                .font(font).lineLimit(1).minimumScaleFactor(0.75)
            }
        }
    }

    @ViewBuilder
    private func asOf(_ account: Account, font: Font) -> some View {
        if let updated = account.updatedAt {
            Text((account.problem.map { "\($0) · " } ?? "") + "as of \(WidgetClock.moment(updated, from: now))")
                .font(font).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}
