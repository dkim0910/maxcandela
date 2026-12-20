import AppIntents
import SwiftUI
import WidgetKit

/// Switches: the boost, Keep Awake and the other on/off tools as tiles that
/// are pressed where they are, without opening the menu. The one widget of
/// ours that does something.
///
/// A press goes to the app and its answer is waited for (WidgetPress.swift);
/// the system draws the widget again after that, and by then the app has
/// written what the switches are.
struct SwitchesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.Kind.switches.rawValue, provider: SwitchesProvider()) { entry in
            SwitchesWidgetView(entry: entry).maxCandelaWidget(.switches)
        }
        .configurationDisplayName("Switches")
        .description("Turn the brightness boost, Keep Awake and other MaxCandela tools on and off.")
        .supportedFamilies([.systemSmall, .systemMedium])
        // Tiles to the edge of their own, smaller margin (SwitchesWidgetView).
        .contentMarginsDisabled()
    }
}

/// The same switches as icons only, which is how all six fit the small
/// size. Its own entry in the gallery; the same file and the same press.
struct SwitchIconsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.Kind.switchIcons.rawValue, provider: SwitchesProvider()) { entry in
            SwitchIconsWidgetView(entry: entry).maxCandelaWidget(.switchIcons)
        }
        .configurationDisplayName("Switches (Icons Only)")
        .description("All six MaxCandela switches in the small size, as icons without names.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct SwitchesEntry: TimelineEntry {
    let date: Date
    let data: SwitchesWidgetData
}

struct SwitchesProvider: TimelineProvider {
    /// With no file yet (the app has not run since the widgets came): every
    /// switch, off. A press starts the app.
    private func saved() -> SwitchesWidgetData {
        WidgetShare.read(SwitchesWidgetData.self, kind: .switches, in: WidgetShare.folder)
            ?? .notRunning(after: nil)
    }

    func placeholder(in context: Context) -> SwitchesEntry {
        SwitchesEntry(date: Date(), data: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (SwitchesEntry) -> Void) {
        completion(SwitchesEntry(date: Date(), data: context.isPreview ? .sample : saved()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SwitchesEntry>) -> Void) {
        let now = Date()
        // The app says when a switch changes, and a press reloads by itself;
        // an hourly look is the net under both.
        completion(Timeline(entries: [SwitchesEntry(date: now, data: saved())],
                            policy: .after(now.addingTimeInterval(3600))))
    }
}

// MARK: - The tiles

struct SwitchesWidgetView: View {
    let entry: SwitchesEntry
    @Environment(\.widgetFamily) private var family

    private var compact: Bool { family == .systemSmall }

    var body: some View {
        let columns = compact ? 2 : 3
        let tiles = Array(entry.data.tiles.prefix(columns * 2))
        let rows = stride(from: 0, to: tiles.count, by: columns).map { Array(tiles[$0..<min($0 + columns, tiles.count)]) }
        VStack(spacing: 6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 6) {
                    ForEach(row, id: \.control) { tile in
                        Toggle(isOn: tile.item.isOn, intent: WidgetPressIntent(.setSwitch(tile.control, on: !tile.item.isOn))) {
                            Text(tile.control.title)
                        }
                        .toggleStyle(SwitchTile(item: tile.item, control: tile.control, compact: compact,
                                                asleep: !entry.data.isRunning))
                    }
                }
            }
        }
        .padding(11)
    }
}

/// Icons only: two across, three down, every switch there is.
struct SwitchIconsWidgetView: View {
    let entry: SwitchesEntry

    var body: some View {
        let tiles = entry.data.tiles
        let rows = stride(from: 0, to: tiles.count, by: 2).map { Array(tiles[$0..<min($0 + 2, tiles.count)]) }
        VStack(spacing: 6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 6) {
                    ForEach(row, id: \.control) { tile in
                        Toggle(isOn: tile.item.isOn, intent: WidgetPressIntent(.setSwitch(tile.control, on: !tile.item.isOn))) {
                            Text(tile.control.title)
                        }
                        .toggleStyle(SwitchTile(item: tile.item, control: tile.control, compact: true,
                                                asleep: !entry.data.isRunning, iconOnly: true))
                    }
                }
            }
        }
        .padding(11)
    }
}

/// One switch as a tile: lit while on. The system flips `configuration.isOn`
/// the moment the tile is pressed, before the app has answered, so the tile
/// lights at once; the next picture then says what really happened.
private struct SwitchTile: ToggleStyle {
    let item: SwitchesWidgetData.Item
    let control: WidgetSwitch
    /// The small size: no room for a word beside the symbol.
    let compact: Bool
    /// The app is not running: nothing is on, and a press starts it.
    let asleep: Bool
    /// No name: the symbol alone, in the middle.
    var iconOnly = false

    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        return Group {
            if iconOnly { icon(on: on) } else { named(configuration, on: on) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Dark on the lit tile in light and dark mode alike: the amber is
        // the same in both, and stays the lighter tile when the desktop
        // draws the widget without colour.
        .foregroundStyle(on ? AnyShapeStyle(Color.black.opacity(0.85)) : AnyShapeStyle(.primary))
        .background(on ? AnyShapeStyle(WidgetTint.accent) : AnyShapeStyle(.quaternary),
                    in: RoundedRectangle(cornerRadius: iconOnly ? 14 : 16, style: .continuous))
        .opacity(asleep ? 0.6 : 1)
    }

    /// The symbol is all there is to read, so the tile carries the switch's
    /// name for VoiceOver, and a filled symbol says "on" where the desktop
    /// has taken the colour away.
    private func icon(on: Bool) -> some View {
        Image(systemName: control.symbol(on: on))
            .font(.system(size: 22, weight: .semibold))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topTrailing) {
                if item.locked, !on {
                    Image(systemName: "lock.fill").font(.system(size: 8, weight: .bold)).opacity(0.7).padding(6)
                }
            }
            .accessibilityLabel(Text(control.title))
    }

    private func named(_ configuration: Configuration, on: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 2) {
                Image(systemName: control.symbol(on: on))
                    .font(.system(size: 20, weight: .semibold))
                Spacer(minLength: 0)
                if item.locked, !on {
                    Image(systemName: "lock.fill").font(.caption2).opacity(0.7)
                } else if !compact {
                    Text(state(on: on)).font(.caption2.weight(.semibold)).opacity(0.7)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            Spacer(minLength: 2)
            configuration.label
                .font(.caption.weight(.semibold)).lineLimit(compact ? 2 : 1).minimumScaleFactor(0.75)
                .multilineTextAlignment(.leading)
        }
        .padding(8)
    }

    /// The word beside the symbol. The app's own note ("50%", "Paused")
    /// belongs to the state it was written for, not to a tile just pressed.
    private func state(on: Bool) -> String {
        if on == item.isOn, let note = item.note { return note }
        return on ? "On" : "Off"
    }
}
