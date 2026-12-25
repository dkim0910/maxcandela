// Built and run by scripts/smoke/render-widgets.sh: read that first.
import AppKit
import SwiftUI
import WidgetKit

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".", isDirectory: true)
// WIDGET_SHOT_TIME (ISO 8601) fixes the moment the widgets show, for a
// picture that is published; with TZ it also fixes the zone, so the World
// Clock doesn't tell where the picture was made.
let now = ProcessInfo.processInfo.environment["WIDGET_SHOT_TIME"]
    .flatMap { ISO8601DateFormatter().date(from: $0) } ?? Date()

// Roughly the sizes macOS gives a small, medium and large widget, in points.
// Small is measured on a 16-inch MacBook Pro: 164 x 164, corner radius 27.88
// (chronod's log for a placed Apple widget, 2026-12-20). Medium and large
// are worked out from it, not measured, and the system adds its own margins.
func size(_ family: WidgetFamily) -> CGSize {
    switch family {
    case .systemSmall: return CGSize(width: 164, height: 164)
    case .systemMedium: return CGSize(width: 344, height: 164)
    default: return CGSize(width: 344, height: 344)
    }
}

struct Tile<V: View>: View {
    let view: V
    let family: WidgetFamily
    let dark: Bool
    /// The widget's content margin: 16 by default, 0 for one that turned
    /// the system's off (Switches).
    var margin: CGFloat = 16
    init(view: (WidgetFamily) -> V, family: WidgetFamily, dark: Bool, margin: CGFloat = 16) {
        self.view = view(family); self.family = family; self.dark = dark; self.margin = margin
    }
    var body: some View {
        let s = size(family)
        view
            .padding(margin)
            .frame(width: s.width, height: s.height)
            .background(RoundedRectangle(cornerRadius: 27.88, style: .continuous)
                .fill(dark ? Color(white: 0.17) : Color(white: 0.97)))
            .environment(\.colorScheme, dark ? .dark : .light)
    }
}

@MainActor func save<V: View>(_ view: V, _ name: String) {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2
    guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
          let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
        print("could not render \(name)"); return
    }
    try? png.write(to: out.appendingPathComponent(name + ".png"))
    print("wrote \(name).png \(Int(image.size.width))x\(Int(image.size.height))")
}

// Sample data
let ai = AIUsageWidgetData.sample(now: now)
let aiNoPlan = AIUsageWidgetData(accounts: Array(ai.accounts.dropFirst()))
var hot = ai
hot.accounts[0].limits[0].used = 93
hot.accounts[0].limits[1].used = 76
// Claude Code alone, as its real report reads: four token rows.
var claude = ai.accounts[0]
claude.rows = ["Last hour — 1.2M in · 48K out", "Last 5 hours — 4.1M in · 160K out",
               "Last 7 days — 61M in · 2.1M out", "Replies in 7 days — 3,412"]
let aiOne = AIUsageWidgetData(accounts: [claude])
var spend = claude
spend.limits.append(.init(name: "Spend", used: 63, resetsAt: now.addingTimeInterval(11 * 86_400), detail: "$314.12 of $500.00"))
let aiSpend = AIUsageWidgetData(accounts: [spend])
let aiTwo = AIUsageWidgetData(accounts: [claude, ai.accounts[1]])
let aiOpenAI = AIUsageWidgetData(accounts: [ai.accounts[1]])
var aiMany = ai
aiMany.accounts.append(.init(id: "anthropic", name: "Claude API", headline: "$8.20 this month", figure: "$8.20",
                             rows: ["Yesterday — $1.10", "This month — $8.20"], updatedAt: now))
aiMany.accounts.append(.init(id: "deepSeek", name: "DeepSeek", headline: nil, figure: nil, rows: [], problem: "offline", updatedAt: nil))

let timerBoth = TimerWidgetData(
    timer: .init(endsAt: now.addingTimeInterval(8 * 60 + 20), duration: 10 * 60),
    focus: .init(phase: .work, completedWork: 1, endsAt: now.addingTimeInterval(18 * 60 + 5), pausedRemaining: nil,
                 workSeconds: 1500, breakSeconds: 300, longBreakSeconds: 900))
let timerOnly = TimerWidgetData(timer: timerBoth.timer, focus: nil)
let timerLong = TimerWidgetData(timer: .init(endsAt: now.addingTimeInterval(3900), duration: 4500), focus: nil)
let focusOnly = TimerWidgetData(timer: nil, focus: timerBoth.focus)
var paused = timerBoth.focus!
paused.endsAt = nil; paused.pausedRemaining = 754
let focusPaused = TimerWidgetData(timer: nil, focus: paused)
let finished = TimerWidgetData(timer: .init(endsAt: now.addingTimeInterval(-60), duration: 600), focus: nil)

let three = WorldClockWidgetData.fallback.cities
let four = three + [.init(name: "Mumbai", zone: "Asia/Kolkata")]
let two = Array(three.prefix(2))
let one = Array(three.prefix(1))
let system = SystemWidgetFigures.sample(now: now)
var desktop = system
desktop.battery = nil

// Switches: as the gallery shows it, with notes and a lock, and after a quit.
let switchesSample = SwitchesWidgetData.sample
var switchesBusy = SwitchesWidgetData.sample
switchesBusy.items[0] = .init(id: "boost", isOn: false, locked: true)
switchesBusy.items[1] = .init(id: "keepAwake", isOn: true, note: "until 4:30 PM")
switchesBusy.items[2] = .init(id: "extraDim", isOn: true, note: "50%")
switchesBusy.items[4] = .init(id: "dimWindows", isOn: false, locked: true)
let switchesOff = SwitchesWidgetData.notRunning(after: nil)
func switchesView(_ data: SwitchesWidgetData) -> (WidgetFamily) -> SwitchesWidgetView {
    { SwitchesWidgetView(entry: .init(date: now, data: data), family: $0) }
}

func aiView(_ d: AIUsageWidgetData) -> (WidgetFamily) -> AIUsageWidgetView {
    { AIUsageWidgetView(entry: .init(date: now, data: d), family: $0) }
}
func timerView(_ d: TimerWidgetData) -> (WidgetFamily) -> TimerWidgetView {
    { TimerWidgetView(entry: .init(date: now, state: d.state(at: now)), family: $0) }
}
func clockView(_ c: [WorldClockWidgetData.City]) -> (WidgetFamily) -> WorldClockWidgetView {
    { WorldClockWidgetView(entry: .init(date: now, cities: c), family: $0) }
}
func currencyView(_ d: CurrencyWidgetData) -> (WidgetFamily) -> CurrencyWidgetView {
    { CurrencyWidgetView(entry: .init(date: now, data: d), family: $0) }
}
func systemView(_ f: SystemWidgetFigures) -> (WidgetFamily) -> SystemWidgetView {
    { SystemWidgetView(entry: .init(date: now, figures: f), family: $0) }
}

/// One numbered picture per widget and size: everything the widget gallery
/// offers, as the gallery shows it. For talking about them ("drop 7").
struct Numbered<V: View>: View {
    let number: Int
    let name: String
    let family: WidgetFamily
    let dark: Bool
    let tile: V
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("\(number)").font(.system(size: 17, weight: .bold)).foregroundStyle(.black)
                    .frame(width: 30, height: 30).background(WidgetTint.accent, in: Circle())
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).font(.system(size: 14, weight: .semibold))
                    Text(family == .systemSmall ? "small" : family == .systemMedium ? "medium" : "large")
                        .font(.system(size: 12)).opacity(0.6)
                }
                .foregroundStyle(dark ? Color.white : Color.black)
            }
            tile
        }
    }
}

@MainActor func catalogue(dark: Bool) -> some View {
    var n = 0
    func item<V: View>(_ name: String, _ family: WidgetFamily, margin: CGFloat = 16,
                       _ view: @escaping (WidgetFamily) -> V) -> Numbered<Tile<V>> {
        n += 1
        return Numbered(number: n, name: name, family: family, dark: dark,
                        tile: Tile(view: view, family: family, dark: dark, margin: margin))
    }
    let icons: (WidgetFamily) -> SwitchIconsWidgetView = { _ in
        SwitchIconsWidgetView(entry: .init(date: now, data: switchesSample))
    }
    return VStack(alignment: .leading, spacing: 30) {
        HStack(alignment: .top, spacing: 22) {
            item("AI Usage", .systemSmall, aiView(ai)); item("AI Usage", .systemMedium, aiView(ai))
            item("AI Usage", .systemLarge, aiView(ai))
        }
        HStack(alignment: .top, spacing: 22) {
            item("Timer & Focus", .systemSmall, timerView(timerBoth)); item("Timer & Focus", .systemMedium, timerView(timerBoth))
            item("World Clock", .systemSmall, clockView(three)); item("World Clock", .systemMedium, clockView(three))
        }
        HStack(alignment: .top, spacing: 22) {
            item("System", .systemSmall, systemView(system)); item("System", .systemMedium, systemView(system))
            item("Switches", .systemSmall, margin: 0, switchesView(switchesSample))
            item("Switches", .systemMedium, margin: 0, switchesView(switchesSample))
        }
        HStack(alignment: .top, spacing: 22) {
            item("Switches (Icons Only)", .systemSmall, margin: 0, icons); item("System", .systemLarge, systemView(system))
            item("Currency", .systemSmall, currencyView(.sample)); item("Currency", .systemMedium, currencyView(.sample))
        }
    }
    .padding(28)
    .background(dark ? Color(red: 0.09, green: 0.11, blue: 0.16) : Color(red: 0.80, green: 0.85, blue: 0.92))
}

/// Every state of the widgets that have buttons, each with a line saying
/// what it is: Timer & Focus in both sizes, and the refresh buttons.
@MainActor func buttons(dark: Bool) -> some View {
    func shot<V: View>(_ caption: String, _ family: WidgetFamily, _ view: @escaping (WidgetFamily) -> V) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(caption).font(.system(size: 13, weight: .semibold))
                .foregroundStyle(dark ? Color.white.opacity(0.85) : Color.black.opacity(0.8))
            Tile(view: view, family: family, dark: dark)
        }
    }
    return VStack(alignment: .leading, spacing: 26) {
        HStack(alignment: .top, spacing: 18) {
            shot("Nothing running", .systemSmall, timerView(.idle))
            shot("Timer running", .systemSmall, timerView(timerOnly))
            shot("Focus running", .systemSmall, timerView(focusOnly))
            shot("Focus paused", .systemSmall, timerView(focusPaused))
            shot("Both running", .systemSmall, timerView(timerBoth))
            shot("Timer just ended", .systemSmall, timerView(finished))
        }
        HStack(alignment: .top, spacing: 18) {
            shot("Nothing running", .systemMedium, timerView(.idle))
            shot("Timer running", .systemMedium, timerView(timerOnly))
            shot("Both running", .systemMedium, timerView(timerBoth))
        }
        HStack(alignment: .top, spacing: 18) {
            shot("Focus paused, no timer", .systemMedium, timerView(focusPaused))
            shot("Timer just ended", .systemMedium, timerView(finished))
        }
        HStack(alignment: .top, spacing: 18) {
            shot("System, refresh in the corner", .systemSmall, systemView(system))
            shot("System", .systemMedium, systemView(system))
            shot("AI Usage, refresh in the corner", .systemSmall, aiView(ai))
            shot("AI Usage", .systemMedium, aiView(ai))
        }
    }
    .padding(28)
    .background(dark ? Color(red: 0.09, green: 0.11, blue: 0.16) : Color(red: 0.80, green: 0.85, blue: 0.92))
}

@MainActor func sheet(dark: Bool) -> some View {
    func t<V: View>(_ view: @escaping (WidgetFamily) -> V, _ family: WidgetFamily) -> Tile<V> {
        Tile(view: view, family: family, dark: dark)
    }
    return VStack(alignment: .leading, spacing: 18) {
        HStack(alignment: .top, spacing: 18) {       // AI Usage: small and medium
            t(aiView(ai), .systemSmall); t(aiView(aiOpenAI), .systemSmall); t(aiView(hot), .systemSmall)
            t(aiView(ai), .systemMedium); t(aiView(aiOne), .systemMedium)
        }
        HStack(alignment: .top, spacing: 18) {
            t(aiView(aiTwo), .systemMedium); t(aiView(aiNoPlan), .systemMedium); t(aiView(aiOpenAI), .systemMedium)
            t(aiView(.empty), .systemSmall)
        }
        HStack(alignment: .top, spacing: 18) {       // AI Usage: large
            t(aiView(aiOne), .systemLarge); t(aiView(aiSpend), .systemLarge); t(aiView(ai), .systemLarge)
        }
        HStack(alignment: .top, spacing: 18) {
            t(aiView(aiMany), .systemLarge); t(aiView(aiTwo), .systemLarge); t(aiView(aiOpenAI), .systemLarge)
        }
        HStack(alignment: .top, spacing: 18) {       // Timer & Focus
            t(timerView(timerOnly), .systemSmall); t(timerView(timerLong), .systemSmall); t(timerView(focusOnly), .systemSmall)
            t(timerView(timerBoth), .systemSmall); t(timerView(focusPaused), .systemSmall); t(timerView(finished), .systemSmall)
        }
        HStack(alignment: .top, spacing: 18) {
            t(timerView(timerBoth), .systemMedium); t(timerView(timerOnly), .systemMedium); t(timerView(focusPaused), .systemMedium)
        }
        HStack(alignment: .top, spacing: 18) {       // World Clock
            t(clockView(one), .systemSmall); t(clockView(two), .systemSmall); t(clockView(three), .systemSmall)
            t(clockView(four), .systemSmall); t(clockView([]), .systemSmall); t(timerView(.idle), .systemSmall)
        }
        HStack(alignment: .top, spacing: 18) {
            t(clockView(one), .systemMedium); t(clockView(two), .systemMedium); t(clockView(three), .systemMedium)
        }
        HStack(alignment: .top, spacing: 18) {       // World Clock, System
            t(clockView(four), .systemMedium); t(systemView(system), .systemMedium); t(systemView(desktop), .systemMedium)
        }
        HStack(alignment: .top, spacing: 18) {
            t(systemView(system), .systemSmall); t(systemView(desktop), .systemSmall)
        }
        HStack(alignment: .top, spacing: 18) {       // Switches
            Tile(view: switchesView(switchesSample), family: .systemSmall, dark: dark, margin: 0)
            Tile(view: switchesView(switchesBusy), family: .systemSmall, dark: dark, margin: 0)
            Tile(view: switchesView(switchesOff), family: .systemSmall, dark: dark, margin: 0)
            Tile(view: switchesView(switchesSample), family: .systemMedium, dark: dark, margin: 0)
        }
        HStack(alignment: .top, spacing: 18) {
            Tile(view: switchesView(switchesBusy), family: .systemMedium, dark: dark, margin: 0)
            Tile(view: switchesView(switchesOff), family: .systemMedium, dark: dark, margin: 0)
        }
        HStack(alignment: .top, spacing: 18) {       // Switches (Icons Only)
            ForEach(Array([switchesSample, switchesBusy, switchesOff].enumerated()), id: \.offset) { _, data in
                Tile(view: { _ in SwitchIconsWidgetView(entry: .init(date: now, data: data)) },
                     family: .systemSmall, dark: dark, margin: 0)
            }
        }
    }
    .padding(28)
    .background(dark ? Color(red: 0.09, green: 0.11, blue: 0.16) : Color(red: 0.80, green: 0.85, blue: 0.92))
}

/// Currency: one to four currencies, the longest figures, and nothing to show.
@MainActor func currencySheet(dark: Bool) -> some View {
    let won = CurrencyWidgetData.Row(code: "KRW", name: "South Korean Won", figure: "1,334.75")
    func data(_ rows: [CurrencyWidgetData.Row]) -> CurrencyWidgetData {
        CurrencyWidgetData(amount: "1", from: "USD", rows: rows, day: "Dec 24")
    }
    let all = [won] + CurrencyWidgetData.sample.rows
    let long = CurrencyWidgetData(amount: "1,000,000", from: "USD", rows: [
        .init(code: "IDR", name: "Indonesian Rupiah", figure: "18,428,854,604.95"),
        .init(code: "KRW", name: "South Korean Won", figure: "1,334,754,558.20"),
        .init(code: "BRL", name: "Brazilian Real", figure: "5,649,181.86"),
    ], day: "Dec 24")
    let states = [data([won]), data(Array(all.prefix(2))), data(Array(all.prefix(3))), data(all), long, data([]), .empty]
    return VStack(alignment: .leading, spacing: 18) {
        HStack(alignment: .top, spacing: 18) {
            ForEach(states.indices, id: \.self) { Tile(view: currencyView(states[$0]), family: .systemSmall, dark: dark) }
        }
        ForEach([0, 3], id: \.self) { start in
            HStack(alignment: .top, spacing: 18) {
                ForEach(start..<start + 3, id: \.self) { Tile(view: currencyView(states[$0]), family: .systemMedium, dark: dark) }
            }
        }
    }
    .padding(28)
    .background(dark ? Color(red: 0.09, green: 0.11, blue: 0.16) : Color(red: 0.80, green: 0.85, blue: 0.92))
}

/// The large System widget as the App Store build has it, and what only
/// scripts/local-app.sh builds: the same with the fans, and the Fans widget.
@MainActor func fansSheet(dark: Bool) -> some View {
    func fans(_ change: (inout FansWidgetData) -> Void) -> FansWidgetData {
        var data = FansWidgetData.sample(now: now)
        change(&data)
        return data
    }
    func system(_ data: FansWidgetData?, ip: Bool = true, battery: Bool = true) -> (WidgetFamily) -> SystemWidgetView {
        var figures = SystemWidgetFigures.sample(now: now)
        figures.fans = data
        if ip { figures.localIP = "192.168.1.20" }
        if !battery { figures.battery = nil; figures.batteryHealth = nil; figures.batteryCycles = nil }
        return systemView(figures)
    }
    func view(_ data: FansWidgetData) -> (WidgetFamily) -> FansWidgetView {
        { FansWidgetView(entry: .init(date: now, data: data), family: $0) }
    }
    let states = [
        fans { _ in },
        fans { $0.control = .off; $0.percent = 0; $0.fans = [0, 0]; $0.cpu = 48; $0.hottest = 55 },
        fans { $0.control = .asking },
        fans { $0.percent = 100; $0.fans = [4286, 4764] },
        fans { $0.percent = 0; $0.extra = 20; $0.fans = [2058, 2148] },
        .notRunning,
    ]
    func t<V: View>(_ view: @escaping (WidgetFamily) -> V, _ family: WidgetFamily) -> Tile<V> {
        Tile(view: view, family: family, dark: dark)
    }
    return VStack(alignment: .leading, spacing: 18) {
        HStack(alignment: .top, spacing: 18) {
            t(system(nil), .systemLarge); t(system(nil, ip: false, battery: false), .systemLarge)
            t(system(states[0]), .systemLarge)
        }
        HStack(alignment: .top, spacing: 18) {
            ForEach(Array(states.enumerated()), id: \.offset) { _, data in t(view(data), .systemSmall) }
        }
        ForEach([0, 3], id: \.self) { start in
            HStack(alignment: .top, spacing: 18) {
                ForEach(start..<(start + 3), id: \.self) { t(view(states[$0]), .systemMedium) }
            }
        }
    }
    .padding(28)
    .background(dark ? Color(red: 0.09, green: 0.11, blue: 0.16) : Color(red: 0.80, green: 0.85, blue: 0.92))
}

/// The six widgets together, as they might sit on a desktop, with nothing
/// behind them: the picture the App Store screenshot and the home page use
/// (scripts/make-app-screenshots.sh copies it to the raw captures as
/// Widgets.png). Dark, like the menus in the other screenshots.
@MainActor func showcase() -> some View {
    let gap: CGFloat = 16
    return HStack(alignment: .top, spacing: gap) {
        VStack(spacing: gap) {
            Tile(view: switchesView(switchesSample), family: .systemMedium, dark: true, margin: 0)
            Tile(view: timerView(timerBoth), family: .systemMedium, dark: true)
            // Medium, not small: the small one has no room for "yesterday"
            // beside a city and cuts it short.
            Tile(view: clockView(three), family: .systemMedium, dark: true)
        }
        VStack(spacing: gap) {
            Tile(view: aiView(ai), family: .systemLarge, dark: true)
            HStack(spacing: gap) {
                Tile(view: systemView(system), family: .systemSmall, dark: true)
                Tile(view: currencyView(.sample), family: .systemSmall, dark: true)
            }
        }
    }
}

/// The two bigger System widgets, for the App Store's System screenshot and
/// the home page (raw/SystemWidgets.png): as a store build has them, no fans.
@MainActor func systemShowcase(_ families: [WidgetFamily]) -> some View {
    VStack(spacing: 16) {
        ForEach(families, id: \.self) { Tile(view: systemView(system), family: $0, dark: true) }
    }
}

MainActor.assumeIsolated {
    // Off screen, the bar the system animates can't be drawn: still ones.
    WidgetDrawing.offScreen = true
    save(showcase(), "showcase")
    save(systemShowcase([.systemLarge, .systemMedium]), "system-showcase")
    save(catalogue(dark: true), "catalogue-dark")
    save(buttons(dark: true), "buttons-dark")
    save(buttons(dark: false), "buttons-light")
    save(currencySheet(dark: true), "currency-dark")
    save(currencySheet(dark: false), "currency-light")
    save(fansSheet(dark: true), "fans-dark")
    save(fansSheet(dark: false), "fans-light")
    save(sheet(dark: true), "sheet-dark")
    save(sheet(dark: false), "sheet-light")
}
