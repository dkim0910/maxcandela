import AppIntents
import SwiftUI
import WidgetKit

/// System: CPU, memory, disk space and battery. The one widget the app does
/// not feed: it reads the same public counters the System tool does
/// (SystemStats), each time the system asks it for a picture.
///
/// That is every quarter of an hour at best, so the CPU figure is the
/// average since the widget last looked (SystemWidgetMath), not a glance,
/// and the picture says when it was taken. The refresh button in its corner
/// is how to get a glance: a press always gets the widget a new picture, and
/// it measures the CPU over one second first (RefreshSystemIntent). All of
/// that happens here; the app need not be running.
struct SystemWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.Kind.system.rawValue, provider: SystemProvider()) { entry in
            SystemWidgetView(entry: entry).maxCandelaWidget(.system)
        }
        .configurationDisplayName("System")
        .description("CPU, memory, free disk space and battery.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// The refresh button: one second of CPU, measured now, then every size of
/// the widget drawn again with it.
struct RefreshSystemIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh MaxCandela's System Widget"
    static var isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        await SystemReader.sampleNow()
        // The pressed widget is drawn again by the system; this is for the
        // other size, if both are placed.
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShare.Kind.system.rawValue)
        return .result()
    }
}

struct SystemEntry: TimelineEntry {
    let date: Date
    let figures: SystemWidgetFigures
}

struct SystemProvider: TimelineProvider {
    func placeholder(in context: Context) -> SystemEntry {
        SystemEntry(date: Date(), figures: .sample(now: Date()))
    }

    func getSnapshot(in context: Context, completion: @escaping (SystemEntry) -> Void) {
        // A look that leaves no mark: the gallery asking is not a reading.
        SystemReader.read(remember: false) { completion(SystemEntry(date: Date(), figures: $0)) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SystemEntry>) -> Void) {
        SystemReader.read(remember: true) { figures in
            let now = Date()
            completion(Timeline(entries: [SystemEntry(date: now, figures: figures)],
                                policy: .after(now.addingTimeInterval(15 * 60))))
        }
    }
}

/// Reads the figures, and keeps the CPU counters of the last two readings
/// (in the extension's own defaults) so the next one can average over the
/// stretch between them.
enum SystemReader {
    private static let latestKey = "system.cpu.latest"
    private static let earlierKey = "system.cpu.earlier"
    private static let liveKey = "system.cpu.live"

    /// The refresh button's reading: the CPU over the next second, kept for
    /// the picture that follows.
    static func sampleNow() async {
        guard let first = SystemStats.cpuTicks() else { return }
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        guard let second = SystemStats.cpuTicks(), let cpu = SystemStats.cpuUsage(from: first, to: second) else { return }
        UserDefaults.standard.set(["cpu": cpu, "at": Date()], forKey: liveKey)
    }

    private static func live(at now: Date) -> Double? {
        guard let saved = UserDefaults.standard.dictionary(forKey: liveKey), let cpu = saved["cpu"] as? Double,
              let at = saved["at"] as? Date, SystemWidgetMath.isLive(sampledAt: at, now: now) else { return nil }
        return cpu
    }

    static func read(remember: Bool, completion: @escaping (SystemWidgetFigures) -> Void) {
        let now = Date()
        var figures = SystemWidgetFigures()
        figures.memory = SystemStats.memoryUsed().map {
            Double($0) / Double(max(1, ProcessInfo.processInfo.physicalMemory))
        }
        if let disk = SystemStats.disk() {
            figures.diskFree = disk.free
            figures.diskTotal = disk.total
        }
        if let battery = SystemStats.battery() {
            figures.battery = battery.percent
            figures.isCharging = battery.isCharging
        }
        figures.bootDate = SystemStats.bootDate()

        guard let ticks = SystemStats.cpuTicks() else { return completion(figures) }
        let mark = SystemWidgetMath.Mark(busy: ticks.busy, idle: ticks.idle, at: now)
        let latest = stored(latestKey)
        let earlier = stored(earlierKey)
        // Two sizes of the widget placed means two readings moments apart:
        // the second averages from the mark before the first one's.
        for start in [latest, earlier] {
            if let start, let average = SystemWidgetMath.average(from: start, to: mark) {
                figures.cpu = average
                figures.cpuSince = start.at
                break
            }
        }
        if remember, latest.map({ now.timeIntervalSince($0.at) >= 30 }) ?? true {
            if let latest { store(latest, earlierKey) }
            store(mark, latestKey)
        }
        // Just measured for the refresh button: that, not the average.
        if let cpu = live(at: now) {
            figures.cpu = cpu
            figures.cpuSince = nil
            figures.cpuIsNow = true
        }
        guard figures.cpu == nil else { return completion(figures) }

        // Nothing to average from (the first reading, or the first after a
        // restart): one second's worth is better than a dash.
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1) {
            if let later = SystemStats.cpuTicks() {
                figures.cpu = SystemStats.cpuUsage(from: ticks, to: later)
            }
            completion(figures)
        }
    }

    private static func stored(_ key: String) -> SystemWidgetMath.Mark? {
        guard let saved = UserDefaults.standard.dictionary(forKey: key),
              let busy = (saved["busy"] as? NSNumber)?.uint64Value,
              let idle = (saved["idle"] as? NSNumber)?.uint64Value,
              let at = saved["at"] as? Date else { return nil }
        return SystemWidgetMath.Mark(busy: busy, idle: idle, at: at)
    }

    private static func store(_ mark: SystemWidgetMath.Mark, _ key: String) {
        UserDefaults.standard.set(["busy": NSNumber(value: mark.busy), "idle": NSNumber(value: mark.idle),
                                   "at": mark.at], forKey: key)
    }
}

struct SystemWidgetView: View {
    let entry: SystemEntry
    @Environment(\.widgetFamily) private var family

    private var figures: SystemWidgetFigures { entry.figures }

    /// What is shown, in order: a Mac with no battery has three.
    private var gauges: [(name: String, value: String, fraction: Double, color: Color)] {
        var list: [(String, String, Double, Color)] = []
        list.append(("CPU", SystemWidgetFigures.percent(figures.cpu), figures.cpu ?? 0,
                     WidgetTint.level(figures.cpu ?? 0)))
        list.append(("Memory", SystemWidgetFigures.percent(figures.memory), figures.memory ?? 0,
                     WidgetTint.level(figures.memory ?? 0)))
        if let used = figures.diskUsed, let free = figures.diskFreeText {
            list.append(("Disk", family == .systemSmall ? "\(free) free" : free, used, WidgetTint.level(used)))
        }
        if let battery = figures.battery {
            let fraction = Double(battery) / 100
            // A battery is the other way round: nearly empty is the warning.
            list.append((figures.isCharging ? "Charging" : "Battery", "\(battery)%", fraction,
                         fraction <= 0.1 ? .red : fraction <= 0.2 ? .orange : WidgetTint.accent))
        }
        return list
    }

    var body: some View {
        Group {
            if family == .systemSmall { small } else { medium }
        }
        .overlay(alignment: .topTrailing) {
            CornerButton(symbol: "arrow.clockwise", label: "Refresh", intent: RefreshSystemIntent())
        }
    }

    private var small: some View {
        let gauges = gauges
        return VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(symbol: "cpu", title: "System", reserve: CornerButton<RefreshSystemIntent>.room)
            Spread(count: gauges.count, ends: true, minGap: 1) { index in
                let gauge = gauges[index]
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Text(gauge.name)
                        Spacer(minLength: 2)
                        Text(gauge.value).fontWeight(.semibold).monospacedDigit()
                    }
                    // Three gauges (a Mac with no battery) have room for more.
                    .font(gauges.count > 3 ? .footnote : .subheadline)
                    .lineLimit(1)
                    Bar(fraction: gauge.fraction, color: gauge.color, height: gauges.count > 3 ? 6 : 7)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(symbol: "cpu", title: "System", reserve: CornerButton<RefreshSystemIntent>.room)
            // Clear of the refresh button, which hangs below the header's line.
            Gap(min: 9)
            HStack(alignment: .top, spacing: 12) {
                ForEach(Array(gauges.enumerated()), id: \.offset) { _, gauge in
                    VStack(spacing: 3) {
                        Ring(fraction: gauge.fraction, color: gauge.color) { diameter in
                            RingText(text: gauge.value, diameter: diameter)
                        }
                        Text(gauge.name == "Disk" ? "Disk free" : gauge.name)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1).rigid()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Gap(min: 4)
            Text(footnote).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                .rigid()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// "CPU averaged since 2:17 PM · as of 2:32 PM · up 3 d 4 h", or, after
    /// the refresh button, "CPU now · as of 2:32 PM · up 3 d 4 h".
    private var footnote: String {
        var parts: [String] = []
        if figures.cpuIsNow {
            parts.append("CPU now")
        } else if let since = figures.cpuSince {
            parts.append("CPU averaged since \(WidgetClock.moment(since, from: entry.date))")
        }
        parts.append("as of \(WidgetClock.moment(entry.date, from: entry.date))")
        if let boot = figures.bootDate {
            parts.append("up \(SystemStats.uptimeText(seconds: entry.date.timeIntervalSince(boot)))")
        }
        return parts.joined(separator: " · ")
    }
}
