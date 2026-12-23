// Only in the extension scripts/local-app.sh builds for a repo build of the
// app, never in the App Store's: see WidgetShared/WidgetFans.swift.
#if MAXCANDELA_FANS
import AppIntents
import SwiftUI
import WidgetKit

/// Fans: how fast they run, how warm the CPU is, and buttons for the least
/// they should run at. The app does both the reading and the setting; the
/// first press after it starts makes it ask for the administrator password.
struct FansWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.Kind.fans.rawValue, provider: FansProvider()) { entry in
            FansWidgetView(entry: entry).maxCandelaWidget(.fans)
        }
        .configurationDisplayName("Fans")
        .description("Fan speed and CPU temperature, with buttons that set how fast the fans run at least.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct FansEntry: TimelineEntry {
    let date: Date
    let data: FansWidgetData
}

struct FansProvider: TimelineProvider {
    private func saved() -> FansWidgetData {
        WidgetShare.read(FansWidgetData.self, kind: .fans, in: WidgetShare.folder) ?? .notRunning
    }

    func placeholder(in context: Context) -> FansEntry {
        FansEntry(date: Date(), data: .sample(now: Date()))
    }

    func getSnapshot(in context: Context, completion: @escaping (FansEntry) -> Void) {
        let now = Date()
        completion(FansEntry(date: now, data: context.isPreview ? .sample(now: now) : saved()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FansEntry>) -> Void) {
        // The app says when a setting changes; the figures are looked up
        // again every quarter of an hour, or with the refresh button.
        let now = Date()
        completion(Timeline(entries: [FansEntry(date: now, data: saved())],
                            policy: .after(now.addingTimeInterval(15 * 60))))
    }
}

/// "Auto", "50%", "Max": the one in force is lit.
struct FanButtons: View {
    let data: FansWidgetData
    let date: Date
    let percents: [Int]

    var body: some View {
        let setting = data.setting(at: date)
        HStack(spacing: 6) {
            ForEach(percents, id: \.self) { percent in
                let lit = percent == setting
                Button(intent: WidgetPressIntent(.setFans(percent: percent))) {
                    Text(FansWidgetData.buttonTitle(percent))
                        .font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        // As on a lit Switches tile: dark on amber, readable
                        // without colour too.
                        .foregroundStyle(lit ? AnyShapeStyle(Color.black.opacity(0.85)) : AnyShapeStyle(.primary))
                        .background(lit ? AnyShapeStyle(WidgetTint.accent) : AnyShapeStyle(.quaternary),
                                    in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(percent == 0 ? "Fans: leave to macOS" : "Fans: at least \(percent)%"))
                .accessibilityAddTraits(lit ? .isSelected : [])
            }
        }
    }
}

struct FansWidgetView: View {
    let entry: FansEntry
    @Environment(\.widgetFamily) private var family

    private var data: FansWidgetData { entry.data }
    private var small: Bool { family == .systemSmall }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(symbol: "fan", title: "Fans", reserve: CornerButton<WidgetPressIntent>.room)
            Gap(min: 4)
            if small { speed } else {
                HStack(alignment: .top, spacing: 12) {
                    speed.frame(maxWidth: .infinity, alignment: .leading)
                    temperature.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Gap(min: 4)
            FanButtons(data: data, date: entry.date, percents: small ? FanPresets.few : FanPresets.all)
                .frame(height: small ? 34 : 38)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .topTrailing) {
            CornerButton(symbol: "arrow.clockwise", label: "Refresh", intent: WidgetPressIntent(.refreshFans))
        }
    }

    /// The fastest fan, large, and what the fans are asked for.
    private var speed: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let fastest = data.fans.max() {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(fastest < 1 ? "Off" : FansWidgetData.figure(Double(fastest)))
                        .font(.system(size: 32, weight: .semibold, design: .rounded)).monospacedDigit()
                    if fastest >= 1 { Text("rpm").font(.footnote).foregroundStyle(.secondary) }
                }
            } else {
                Text(data.isRunning ? "No fans" : "–").font(.system(size: 32, weight: .semibold, design: .rounded))
            }
            Text(data.status(at: entry.date)).font(.caption).foregroundStyle(.secondary)
            if small, let line = smallFootnote {
                Text(line).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.6)
    }

    /// "CPU 62°C · 2:32 PM".
    private var smallFootnote: String? {
        var parts: [String] = []
        if let cpu = data.cpu { parts.append("CPU \(FansWidgetData.temperature(cpu))") }
        if let at = data.readAt { parts.append(WidgetClock.moment(at, from: entry.date)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var temperature: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let cpu = data.cpu {
                Text(FansWidgetData.temperature(cpu))
                    .font(.system(size: 32, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(data.hottest.map { "CPU, hottest \(FansWidgetData.temperature($0))" } ?? "CPU")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let at = data.readAt {
                Text("as of \(WidgetClock.moment(at, from: entry.date))").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.6)
    }
}
#endif
