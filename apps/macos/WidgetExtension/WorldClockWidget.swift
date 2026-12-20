import SwiftUI
import WidgetKit

/// World Clock: the time in the cities chosen in the World Clock tool, with
/// "tomorrow" / "yesterday" where the date differs, as in the menu.
///
/// A widget can't keep a clock running, so its timeline holds one picture
/// per minute for the next two hours and is then asked for again: twelve
/// reloads a day.
struct WorldClockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.Kind.worldClock.rawValue, provider: WorldClockProvider()) { entry in
            WorldClockWidgetView(entry: entry).maxCandelaWidget(.worldClock)
        }
        .configurationDisplayName("World Clock")
        .description("The time in the cities you chose in MaxCandela's World Clock.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct WorldClockEntry: TimelineEntry {
    let date: Date
    let cities: [WorldClockWidgetData.City]
}

struct WorldClockProvider: TimelineProvider {
    /// Minutes of pictures per timeline.
    private static let minutes = 120

    private func saved() -> WorldClockWidgetData {
        WidgetShare.read(WorldClockWidgetData.self, kind: .worldClock, in: WidgetShare.folder) ?? .fallback
    }

    func placeholder(in context: Context) -> WorldClockEntry {
        WorldClockEntry(date: Date(), cities: WorldClockWidgetData.fallback.cities)
    }

    func getSnapshot(in context: Context, completion: @escaping (WorldClockEntry) -> Void) {
        let cities = saved().cities
        completion(WorldClockEntry(date: Date(), cities: context.isPreview && cities.isEmpty
                                   ? WorldClockWidgetData.fallback.cities : cities))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WorldClockEntry>) -> Void) {
        let cities = saved().cities
        let entries = WorldClockMath.minuteDates(from: Date(), count: Self.minutes)
            .map { WorldClockEntry(date: $0, cities: cities) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct WorldClockWidgetView: View {
    let entry: WorldClockEntry
    @Environment(\.widgetFamily) private var family

    private typealias Clock = (name: String, zone: TimeZone)

    /// The first four: what either size has room for.
    private var clocks: [Clock] {
        entry.cities.prefix(4).compactMap { city in
            TimeZone(identifier: city.zone).map { (city.name, $0) }
        }
    }

    var body: some View {
        if clocks.isEmpty {
            EmptyWidget(symbol: "globe", title: "World Clock", text: "No cities chosen",
                        hint: "Choose some in MaxCandela's menu, under World Clock.")
        } else {
            VStack(alignment: .leading, spacing: 0) {
                WidgetHeader(symbol: "globe", title: "World Clock")
                if family == .systemSmall { small } else { medium }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    // MARK: Small: the fewer cities, the larger each

    @ViewBuilder
    private var small: some View {
        if clocks.count == 1, let clock = clocks.first {
            // One city: its time as wide as the widget, and the day it is there.
            let day = day(clock)
            Spread(count: 3, ends: true) { index in
                switch index {
                case 0: Text(clock.name).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                case 1: time(clock, size: 34)
                default:
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(day.weekday), \(day.short)").font(.footnote.weight(.medium))
                        Text(difference(clock)).font(.caption).foregroundStyle(.secondary)
                    }
                    .lineLimit(1).minimumScaleFactor(0.8)
                }
            }
        } else if clocks.count == 2 {
            // City over time, the time as wide as the widget.
            Spread(count: clocks.count, ends: true) { index in
                let clock = clocks[index]
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(clock.name).font(.footnote).lineLimit(1)
                        if let day = dayWord(clock.zone) {
                            Text(day).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    time(clock, size: 26)
                }
            }
        } else {
            Spread(count: clocks.count, ends: true) { index in
                let clock = clocks[index]
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(clock.name).font(clocks.count > 3 ? .caption : .footnote)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        if clocks.count <= 3, let day = dayWord(clock.zone) {
                            // Smaller rather than "yester…" beside a wide time.
                            Text(day).font(.caption2).foregroundStyle(.secondary)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    Spacer(minLength: 2)
                    time(clock, size: clocks.count > 3 ? 16 : 18).layoutPriority(1)
                }
            }
        }
    }

    // MARK: Medium: columns for one or two cities, a table for more

    @ViewBuilder
    private var medium: some View {
        if clocks.count == 1, let clock = clocks.first {
            // One city: its time at the left, the day it is there at the right.
            let day = day(clock)
            Gap()
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(clock.name).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    time(clock, size: 52)
                    Text(difference(clock)).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(day.weekday).font(.title2.weight(.semibold))
                    Text(day.date).font(.body).foregroundStyle(.secondary)
                }
                .lineLimit(1).fixedSize().layoutPriority(1)
            }
            Gap()
        } else if clocks.count == 2 {
            Gap()
            HStack(alignment: .top, spacing: 16) {
                ForEach(Array(clocks.enumerated()), id: \.offset) { _, clock in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(clock.name).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        time(clock, size: 36)
                        Text(difference(clock)).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Gap()
        } else {
            Spread(count: clocks.count, ends: true) { index in
                let clock = clocks[index]
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(clock.name).font(.subheadline.weight(.medium)).lineLimit(1)
                    Text(difference(clock)).font(.caption).foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    time(clock, size: clocks.count > 3 ? 20 : 24).layoutPriority(1)
                }
            }
        }
    }

    // MARK: Pieces

    private func time(_ clock: Clock, size: CGFloat) -> some View {
        Text(WorldClockMath.time(in: clock.zone, at: entry.date))
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
    }

    private func difference(_ clock: Clock) -> String {
        WorldClockMath.difference(of: clock.zone, at: entry.date, local: .autoupdatingCurrent)
    }

    /// "Saturday", "December 19", "Dec 19": the day it is in that city.
    private func day(_ clock: Clock) -> (weekday: String, date: String, short: String) {
        var style = Date.FormatStyle()
        style.timeZone = clock.zone
        return (entry.date.formatted(style.weekday(.wide)), entry.date.formatted(style.month(.wide).day()),
                entry.date.formatted(style.month(.abbreviated).day()))
    }

    private func dayWord(_ zone: TimeZone) -> String? {
        let days = WorldClockMath.dayOffset(of: zone, at: entry.date, local: .autoupdatingCurrent)
        return days > 0 ? "tomorrow" : days < 0 ? "yesterday" : nil
    }
}
