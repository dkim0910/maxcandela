import SwiftUI
import WidgetKit

// The few pieces all four widgets are drawn from.
//
// The rule every layout here follows (Daniel, 2026-12-20: "so much dead
// space, make the text bigger"): a widget fills its frame. Type and rings
// are sized for the frame they get, and what room is left over is shared
// out between the rows, never left in one block at the bottom.

enum WidgetTint {
    /// The amber of the site's buttons and the app's sun.
    static let accent = Color(red: 1.0, green: 0.70, blue: 0.22)

    /// How full something is: amber, orange from 70%, red from 90%.
    static func level(_ fraction: Double) -> Color {
        fraction >= 0.9 ? .red : fraction >= 0.7 ? .orange : accent
    }
}

/// The title line at the top of every widget.
struct WidgetHeader: View {
    let symbol: String
    let title: String
    /// Room kept free at the right for a button drawn over the widget's
    /// corner (CornerButton), so a long title is cut short of it.
    var reserve: CGFloat = 0

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
            Text(title).lineLimit(1)
            Spacer(minLength: reserve)
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
    }
}

/// A share of something as a ring that takes the room it is given: its line
/// and whatever stands in its middle are sized from its diameter.
struct Ring<Center: View>: View {
    let fraction: Double
    var color: Color = WidgetTint.accent
    @ViewBuilder var center: (_ diameter: CGFloat) -> Center

    var body: some View {
        GeometryReader { proxy in
            let diameter = min(proxy.size.width, proxy.size.height)
            let line = max(5, diameter * 0.11)
            ZStack {
                Circle().stroke(.quaternary, lineWidth: line)
                if fraction > 0 {
                    Circle()
                        .trim(from: 0, to: min(1, fraction))
                        .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                center(diameter).padding(.horizontal, line + diameter * 0.07)
            }
            .padding(line / 2)
            .frame(width: diameter, height: diameter)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// The figure in a ring's middle: "24%", "212 GB".
struct RingText: View {
    let text: String
    let diameter: CGFloat

    var body: some View {
        Text(text)
            .font(.system(size: diameter * 0.27, weight: .semibold, design: .rounded))
            .monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
    }
}

/// Set by scripts/smoke/render-widgets.swift, which draws the widgets off
/// screen: there the controls the system animates in a placed widget come
/// out as SwiftUI's "can't draw this" sign, so the views fall back to still
/// ones.
enum WidgetDrawing {
    static var offScreen = false
}

/// A bar that fills between two moments and is kept moving by the system:
/// no new picture, and so no timeline entry, per step.
///
/// The only control the system moves by itself is
/// ProgressView(timerInterval:), and on the desktop it can't be shown as it
/// is: while another window is in front, widgets are drawn without colour,
/// and its track and its fill come out the same (seen 2026-12-20: a full
/// bar from start to end). So it is used as a mask instead. Tinted white,
/// its brightness becomes the opacity of our own fill, over our own track.
/// Its own track is grey, not clear, and would leave the empty part of the
/// bar half lit (an untouched bar read as a full, dimmer one): darkening
/// and then stretching the contrast takes a track up to 60% grey out of
/// the mask and leaves the white fill whole.
struct MovingBar: View {
    let from: Date
    let to: Date
    var color: Color = WidgetTint.accent
    var height: CGFloat = 6

    var body: some View {
        ZStack {
            Capsule().fill(.quaternary)
            Capsule().fill(color).mask {
                ProgressView(timerInterval: from...to, countsDown: false, label: { EmptyView() },
                             currentValueLabel: { EmptyView() })
                    .progressViewStyle(.linear)
                    .tint(.white)
                    // Taller than our bar, whatever height the system gives its own.
                    .scaleEffect(x: 1, y: 4)
                    .brightness(-0.25)
                    .contrast(4)
                    .luminanceToAlpha()
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A share of something as a bar.
struct Bar: View {
    let fraction: Double
    var color: Color = WidgetTint.accent
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                if fraction > 0 {
                    Capsule().fill(color)
                        .frame(width: max(proxy.size.height, proxy.size.width * min(1, fraction)))
                }
            }
        }
        .frame(height: height)
    }
}

/// Room that goes to whatever is left over, after the text beside it has its
/// full height. With a plain Spacer the large AI Usage widget drew its rows
/// at three quarters of their size between wide gaps: text that may shrink
/// (minimumScaleFactor) gave way to the spacers.
struct Gap: View {
    var min: CGFloat = 0

    var body: some View { Spacer(minLength: min).layoutPriority(-1) }
}

extension View {
    /// Keeps its full height whatever the stack around it offers. For text
    /// beside something that gives way instead: a ring, a large figure.
    func rigid() -> some View { fixedSize(horizontal: false, vertical: true) }
}

/// Rows over the whole height it is given, the room between them shared out
/// equally. `ends`: room above the first and below the last as well, for a
/// column with nothing over it; without, the first row sits at the top edge
/// and the last at the bottom.
struct Spread<Row: View>: View {
    let count: Int
    var ends = false
    var minGap: CGFloat = 2
    @ViewBuilder var row: (Int) -> Row

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if ends { Gap() }
            ForEach(0..<count, id: \.self) { index in
                if index > 0 { Gap(min: minGap) }
                row(index)
            }
            if ends { Gap() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// What a widget says when it has nothing to show, and where to go.
struct EmptyWidget: View {
    let symbol: String
    let title: String
    let text: String
    let hint: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            WidgetHeader(symbol: symbol, title: title)
            Gap()
            Text(text).font(.headline).rigid()
            Text(hint).font(.footnote).foregroundStyle(.secondary).rigid()
            Gap()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

extension View {
    /// The system's own widget background, and the link a click opens.
    func maxCandelaWidget(_ kind: WidgetShare.Kind) -> some View {
        self.containerBackground(.fill.tertiary, for: .widget)
            .widgetURL(WidgetShare.link(for: kind))
    }
}
