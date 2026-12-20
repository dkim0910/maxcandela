// Draws the before/after pictures for the site's slider.
//
//   swift scripts/make-compare-shots.swift <dir with the two menus> <out dir>
//
// Run through scripts/make-compare-shots.sh, which captures the menus.
// The menu is the real one (boost off / boost on); the desktop around it is
// drawn here, so no one's Dock, windows or wallpaper are in the picture.
//
// The boosted picture is the desktop as it is. The normal one is the same
// desktop at 55% of the light, the page's own figures (500-600 nits against
// 1,000), scaled in linear light so colours keep their hue. A screenshot
// cannot record backlight, so this has to be computed; the page says so.
import AppKit

let args = CommandLine.arguments
guard args.count == 3 else { print("usage: make-compare-shots.swift <raw dir> <out dir>"); exit(1) }
let raw = URL(fileURLWithPath: args[1]), out = URL(fileURLWithPath: args[2])

/// A 16" MacBook Pro's screen: 1728x1117 points at 2x.
let W = 1728.0, H = 1117.0, scale = 2.0
let normalShare = 0.55

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: a)
}

/// The same numbers on every run, so a re-make changes only what changed.
struct Noise: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state ^ (state >> 29)
    }
}

/// A ridge line: midpoint displacement, rough up close and gentle far away.
func ridge(seed: UInt64, base: Double, height: Double, roughness: Double) -> [Double] {
    var noise = Noise(state: seed)
    var points = [Double.random(in: -0.4...0.6, using: &noise), Double.random(in: -0.4...0.6, using: &noise)]
    var spread = 1.0
    for _ in 0..<9 {
        var next: [Double] = []
        for i in 0..<(points.count - 1) {
            next.append(points[i])
            next.append((points[i] + points[i + 1]) / 2 + Double.random(in: -spread...spread, using: &noise))
        }
        next.append(points[points.count - 1])
        points = next
        spread *= roughness
    }
    return points.map { base + $0 * height }
}

func fill(below line: [Double], top: NSColor, bottom: NSColor) {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: 0, y: 0))
    for (i, y) in line.enumerated() { path.line(to: NSPoint(x: W * Double(i) / Double(line.count - 1), y: y)) }
    path.line(to: NSPoint(x: W, y: 0))
    path.close()
    NSGradient(starting: bottom, ending: top)!.draw(in: path, angle: 90)
}

func symbol(_ name: String, size: CGFloat, weight: NSFont.Weight = .semibold, color: NSColor, at centre: NSPoint) {
    guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: size, weight: weight).applying(.init(paletteColors: [color]))) else { return }
    image.draw(in: NSRect(x: centre.x - image.size.width / 2, y: centre.y - image.size.height / 2,
                          width: image.size.width, height: image.size.height))
}

@discardableResult
func text(_ string: String, x: Double, top: Double, size: CGFloat, weight: NSFont.Weight = .regular,
          color: NSColor, width: Double = 1000, line: CGFloat? = nil) -> Double {
    let style = NSMutableParagraphStyle()
    if let line { style.minimumLineHeight = line; style.maximumLineHeight = line }
    let s = NSAttributedString(string: string, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: style])
    let h = ceil(s.boundingRect(with: NSSize(width: width, height: 2000), options: .usesLineFragmentOrigin).height)
    s.draw(with: NSRect(x: x, y: H - top - h, width: width, height: h), options: .usesLineFragmentOrigin)
    return h
}

func desktop() {
    // Sky, sun-lit haze, three ranges and a lake: bright where a screen
    // outdoors has to be bright.
    NSGradient(colorsAndLocations: (rgb(0x2f74c9), 0), (rgb(0x6fb0ec), 0.45), (rgb(0xcfe6f7), 0.78), (rgb(0xffe9c4), 1))!
        .draw(in: NSRect(x: 0, y: 420, width: W, height: H - 420), angle: -90)
    fill(below: ridge(seed: 41, base: 560, height: 95, roughness: 0.52), top: rgb(0xa9c3de), bottom: rgb(0xd9e6f0))
    fill(below: ridge(seed: 7, base: 490, height: 85, roughness: 0.5), top: rgb(0x6d93ba), bottom: rgb(0xb4cde0))
    fill(below: ridge(seed: 23, base: 425, height: 60, roughness: 0.48), top: rgb(0x3f6d86), bottom: rgb(0x7fa9b5))
    NSGradient(colorsAndLocations: (rgb(0xbfe3ea), 0), (rgb(0x57b4c6), 0.35), (rgb(0x1f7f9c), 1))!
        .draw(in: NSRect(x: 0, y: 0, width: W, height: 372), angle: -90)
    fill(below: ridge(seed: 88, base: 70, height: 55, roughness: 0.5), top: rgb(0x2f6b4a), bottom: rgb(0x17402f))
}

func window() {
    let frame = NSRect(x: 326, y: H - 200 - 560, width: 760, height: 560)
    let shape = NSBezierPath(roundedRect: frame, xRadius: 12, yRadius: 12)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    shadow.shadowBlurRadius = 60; shadow.shadowOffset = NSSize(width: 0, height: -22)
    shadow.set()
    rgb(0xffffff).setFill(); shape.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    rgb(0xf1f2f4).setFill(); NSRect(x: frame.minX, y: frame.maxY - 46, width: frame.width, height: 46).fill()
    rgb(0xdcdfe3).setFill(); NSRect(x: frame.minX, y: frame.maxY - 47, width: frame.width, height: 1).fill()
    for (i, c) in [0xff5f57, 0xfebc2e, 0x28c840].enumerated() {
        rgb(UInt32(c)).setFill()
        NSBezierPath(ovalIn: NSRect(x: frame.minX + 18 + Double(i) * 20, y: frame.maxY - 29, width: 12, height: 12)).fill()
    }
    let ink = rgb(0x1c2126), soft = rgb(0x5b646e)
    text("Trip notes", x: frame.midX - 34, top: 214, size: 13, weight: .semibold, color: rgb(0x3c434b))
    var y = 290.0
    let x = frame.minX + 64, width = frame.width - 128
    y += text("Three days by the lake", x: x, top: y, size: 34, weight: .bold, color: ink, width: width) + 10
    y += text("Everything we need, in one place.", x: x, top: y, size: 17, color: soft, width: width) + 30
    for (head, body) in [
        ("Friday", "Leave by seven, before the traffic. Stop for breakfast on the way up, then check in and walk the shore path while there is still light."),
        ("Saturday", "Early boat across to the far side. Pack lunch, two layers and the long lens: the ridge is clearest before ten."),
        ("Sunday", "Slow morning. Work from the terrace until noon, then drive home the long way round."),
    ] {
        y += text(head, x: x, top: y, size: 19, weight: .semibold, color: ink, width: width) + 6
        y += text(body, x: x, top: y, size: 16, color: rgb(0x2f363d), width: width, line: 25) + 24
    }
    NSGraphicsContext.restoreGraphicsState()
}

func menuBar(sunX: Double) {
    rgb(0xffffff, 0.28).setFill()
    NSRect(x: 0, y: H - 33, width: W, height: 33).fill()
    let ink = rgb(0x10161c)
    var x = 22.0
    for (i, title) in ["Finder", "File", "Edit", "View", "Go", "Window", "Help"].enumerated() {
        let weight: NSFont.Weight = i == 0 ? .bold : .medium
        text(title, x: x, top: 8.5, size: 13.5, weight: weight, color: ink)
        x += (title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 13.5, weight: weight)]).width + 21
    }
    // The notch.
    NSColor.black.setFill()
    let notch = NSBezierPath(roundedRect: NSRect(x: W / 2 - 92, y: H - 32, width: 184, height: 60), xRadius: 9, yRadius: 9)
    notch.fill()
    // The sun, lit the way macOS shows an open menu's icon.
    rgb(0x10161c, 0.16).setFill()
    NSBezierPath(roundedRect: NSRect(x: sunX - 17, y: H - 28.5, width: 34, height: 24), xRadius: 6, yRadius: 6).fill()
    symbol("sun.max.fill", size: 14, color: ink, at: NSPoint(x: sunX, y: H - 16.5))
    symbol("wifi", size: 13, color: ink, at: NSPoint(x: W - 184, y: H - 16.5))
    symbol("battery.75percent", size: 15, color: ink, at: NSPoint(x: W - 142, y: H - 16.5))
    text("Mon 9:41", x: W - 94, top: 8.5, size: 13.5, weight: .medium, color: ink)
}

func picture(menu name: String, share: Double, to file: String) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * scale), pixelsHigh: Int(H * scale),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        .retagging(with: .sRGB)!
    rep.size = NSSize(width: W, height: H)
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current!.imageInterpolation = .high
    let data = try! Data(contentsOf: raw.appendingPathComponent(name))
    let menuRep = NSBitmapImageRep(data: data)!
    let menu = NSImage(size: NSSize(width: menuRep.pixelsWide / 2, height: menuRep.pixelsHigh / 2))
    menu.addRepresentation(menuRep)
    menuRep.size = menu.size
    let menuX = 1126.0   // clear of the page's "With MaxCandela" label
    desktop(); window(); menuBar(sunX: menuX + 20)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.4)
    shadow.shadowBlurRadius = 40; shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.set()
    menu.draw(in: NSRect(x: menuX, y: H - 38 - menu.size.height, width: menu.size.width, height: menu.size.height))
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.current!.flushGraphics()

    if share < 1 {
        let table = (0...255).map { v -> UInt8 in
            let e = Double(v) / 255
            let light = (e <= 0.04045 ? e / 12.92 : pow((e + 0.055) / 1.055, 2.4)) * share
            let back = light <= 0.0031308 ? light * 12.92 : 1.055 * pow(light, 1 / 2.4) - 0.055
            return UInt8((back * 255).rounded())
        }
        let p = rep.bitmapData!
        for row in 0..<rep.pixelsHigh {
            for column in 0..<rep.pixelsWide {
                let i = row * rep.bytesPerRow + column * 4
                for c in 0..<3 { p[i + c] = table[Int(p[i + c])] }
            }
        }
    }
    try! rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(file))
    print("wrote \(file)")
}

picture(menu: "menu-boost-off.png", share: normalShare, to: "compare-normal.png")
picture(menu: "menu-boost-on.png", share: 1, to: "compare-boosted.png")
