import SwiftUI
import WidgetKit

/// Currency: what the amount chosen in the Currency tool is worth in the
/// currencies ticked there, at the European Central Bank's daily rates. The
/// app fetches them (this extension opens no connection) and says when there
/// is something new, about once a working day.
struct CurrencyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.Kind.currency.rawValue, provider: CurrencyProvider()) { entry in
            CurrencyWidgetView(entry: entry).maxCandelaWidget(.currency)
        }
        .configurationDisplayName("Currency")
        .description("Daily exchange rates for the currencies you chose in MaxCandela's Currency.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct CurrencyEntry: TimelineEntry {
    let date: Date
    let data: CurrencyWidgetData
}

struct CurrencyProvider: TimelineProvider {
    private func saved() -> CurrencyWidgetData {
        WidgetShare.read(CurrencyWidgetData.self, kind: .currency, in: WidgetShare.folder) ?? .empty
    }

    func placeholder(in context: Context) -> CurrencyEntry { CurrencyEntry(date: Date(), data: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (CurrencyEntry) -> Void) {
        let data = saved()
        completion(CurrencyEntry(date: Date(), data: context.isPreview && data.rows.isEmpty ? .sample : data))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CurrencyEntry>) -> Void) {
        // The app asks for a new picture when the rates or the choices change;
        // this is only for a request the system may have dropped.
        let now = Date()
        completion(Timeline(entries: [CurrencyEntry(date: now, data: saved())],
                            policy: .after(now.addingTimeInterval(3 * 3600))))
    }
}

struct CurrencyWidgetView: View {
    let entry: CurrencyEntry
    @Environment(\.widgetFamily) private var family

    private typealias Row = CurrencyWidgetData.Row

    private static let symbol = "dollarsign.arrow.circlepath"

    /// The first four: what either size has room for.
    private var rows: [Row] { Array(entry.data.rows.prefix(4)) }

    var body: some View {
        if let day = entry.data.day {
            if rows.isEmpty {
                EmptyWidget(symbol: Self.symbol, title: "Currency", text: "No currencies chosen",
                            hint: "Choose some in MaxCandela's menu, under Currency.")
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        WidgetHeader(symbol: Self.symbol, title: entry.data.amount + " " + entry.data.from)
                        if family != .systemSmall { source("Based on ECB rates, \(day)") }
                    }
                    if family == .systemSmall {
                        small
                        source("Based on ECB, \(day)")
                    } else {
                        medium
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        } else {
            EmptyWidget(symbol: Self.symbol, title: "Currency", text: "No rates yet",
                        hint: "Open Currency in MaxCandela's menu to get them.")
        }
    }

    // MARK: Small: the fewer currencies, the larger each

    @ViewBuilder
    private var small: some View {
        if rows.count == 1, let row = rows.first {
            Gap()
            Text(row.name).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            figure(row, size: 32)
            Text(row.code).font(.footnote.weight(.medium))
            Gap()
        } else if rows.count == 2 {
            Spread(count: rows.count, ends: true) { index in
                VStack(alignment: .leading, spacing: 0) {
                    Text(rows[index].code).font(.footnote).foregroundStyle(.secondary)
                    figure(rows[index], size: 24)
                }
            }
        } else {
            Spread(count: rows.count, ends: true) { index in
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(rows[index].code).font(.footnote).foregroundStyle(.secondary).fixedSize()
                    Spacer(minLength: 2)
                    figure(rows[index], size: rows.count > 3 ? 17 : 20)
                }
            }
        }
    }

    // MARK: Medium: columns for one or two currencies, a table for more

    @ViewBuilder
    private var medium: some View {
        if rows.count == 1, let row = rows.first {
            Gap()
            HStack(alignment: .lastTextBaseline, spacing: 10) {
                figure(row, size: 52)
                Text(row.code).font(.title2.weight(.semibold)).foregroundStyle(.secondary).fixedSize()
            }
            Text(row.name).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            Gap()
        } else if rows.count == 2 {
            Gap()
            HStack(alignment: .top, spacing: 16) {
                ForEach(rows, id: \.code) { row in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(row.code).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                        figure(row, size: 34)
                        Text(row.name).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Gap()
        } else {
            Spread(count: rows.count, ends: true) { index in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(rows[index].code).font(.subheadline.weight(.medium)).fixedSize()
                    // The whole name or none: "Indon…" says less than IDR.
                    ViewThatFits(in: .horizontal) {
                        Text(rows[index].name).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        Text(verbatim: "")
                    }
                    Spacer(minLength: 4)
                    figure(rows[index], size: rows.count > 3 ? 20 : 24).layoutPriority(1)
                }
            }
        }
    }

    // MARK: Pieces

    /// A million dollars in won has sixteen characters: it shrinks to fit.
    private func figure(_ row: Row, size: CGFloat) -> some View {
        Text(row.figure)
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
    }

    /// The ECB asks to be named, and that a worked-out rate says it is one.
    private func source(_ text: String) -> some View {
        Text(text).font(.caption2).foregroundStyle(.secondary).lineLimit(1).fixedSize()
    }
}
