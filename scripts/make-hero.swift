#!/usr/bin/env swift
// Renders the social/SEO share image og.png (1200×630): the home page's
// headline on the left, the app's real menu dropping from a menu bar on the
// right — the same picture the site's hero draws, so a shared link shows the
// toolbox rather than a lone MacBook. (Until 2026-12-13 this drew only the
// logo, which said "brightness" and nothing about the 27 tools.)
//
// The background is solid on purpose: social cards render transparent PNGs
// unpredictably (some composite on white, some on black), so the share image
// is the one place nothing may be transparent.
//
// Input, already published by the site:
//   apps/web/public/menu-main-2x.webp — the real menu capture, cropped
//     (scripts/make-app-screenshots.sh → scripts/optimize-web-images.sh).
//     Re-run this script after those whenever the menu changes.
// The copy mirrors the hero in apps/web/app/page.tsx; keep the two in step.
//
// Usage: swift scripts/make-hero.swift <output-dir>

import AppKit

guard CommandLine.arguments.count == 2 else {
    print("usage: make-hero.swift <output-dir>")
    exit(1)
}
let outDir = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let repoRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
let publicDir = repoRoot.appendingPathComponent("apps/web/public")

func load(_ name: String) -> NSImage {
    let url = publicDir.appendingPathComponent(name)
    guard let image = NSImage(contentsOf: url) else {
        print("error: could not load \(url.path)")
        exit(1)
    }
    return image
}
let menu = load("menu-main-2x.webp")

let W: CGFloat = 1200
let H: CGFloat = 630

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
}
// The site's palette (apps/web/app/globals.css :root).
let bg = rgb(0x0a0c0f), raised = rgb(0x13171c), border = rgb(0x23282f)
let text = rgb(0xeef1f4), textDim = rgb(0x9aa4ae), textMute = rgb(0x6b7480)
let accent = rgb(0xffb02e)

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H),
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current?.imageInterpolation = .high

// Everything below is laid out from the TOP edge; AppKit's origin is the
// bottom-left, so `top(y, h)` converts.
func top(_ y: CGFloat, _ h: CGFloat) -> CGFloat { H - y - h }

bg.setFill()
NSRect(x: 0, y: 0, width: W, height: H).fill()

// ---- Menu bar strip, with the menu hanging from the ☀ ----
let barH: CGFloat = 34
raised.setFill()
NSRect(x: 0, y: top(0, barH), width: W, height: barH).fill()
border.setFill()
NSRect(x: 0, y: top(barH, 1), width: W, height: 1).fill()

let menuX: CGFloat = 772
let menuScale: CGFloat = 0.68          // of the 2× capture
let menuW = menu.size.width * menuScale
let menuH = menu.size.height * menuScale

// Status item, highlighted the way macOS shows it while its menu is open.
let itemW: CGFloat = 40
let item = NSRect(x: menuX + 6, y: top(5, barH - 10), width: itemW, height: barH - 10)
rgb(0xffffff, 0.16).setFill()
NSBezierPath(roundedRect: item, xRadius: 5, yRadius: 5).fill()
if let sun = NSImage(systemSymbolName: "sun.max.fill", accessibilityDescription: nil)?
    .withSymbolConfiguration(.init(pointSize: 17, weight: .semibold)
        .applying(.init(paletteColors: [text]))) {
    let s = sun.size
    sun.draw(in: NSRect(x: item.midX - s.width / 2, y: item.midY - s.height / 2,
                        width: s.width, height: s.height))
}

func draw(_ string: String, at point: NSPoint, size: CGFloat, weight: NSFont.Weight,
          color: NSColor, kern: CGFloat = 0, width: CGFloat = 2000, lineHeight: CGFloat? = nil) -> CGFloat {
    let para = NSMutableParagraphStyle()
    if let lineHeight {
        para.minimumLineHeight = lineHeight
        para.maximumLineHeight = lineHeight
    }
    let attributed = NSAttributedString(string: string, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
        .kern: kern,
        .paragraphStyle: para,
    ])
    let bounds = attributed.boundingRect(
        with: NSSize(width: width, height: 1000), options: [.usesLineFragmentOrigin])
    attributed.draw(with: NSRect(x: point.x, y: top(point.y, ceil(bounds.height)),
                                 width: width, height: ceil(bounds.height)),
                    options: [.usesLineFragmentOrigin])
    return ceil(bounds.height)
}

// Clock at the far right of the bar, as on any Mac.
_ = draw("Mon 9:41", at: NSPoint(x: W - 118, y: 8), size: 15, weight: .medium, color: text)

// The menu: real capture, top under the bar, running off the bottom edge.
// A dark shadow only — no light glow (see globals.css rule 1).
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.6)
shadow.shadowBlurRadius = 30
shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.set()
menu.draw(in: NSRect(x: menuX, y: top(barH + 6, menuH), width: menuW, height: menuH),
          from: .zero, operation: .sourceOver, fraction: 1)
NSGraphicsContext.restoreGraphicsState()

// ---- Copy, left column (mirrors the hero in app/page.tsx) ----
let left: CGFloat = 72
let column: CGFloat = 600
var y: CGFloat = 120
y += draw("Menu-bar toolbox for Mac", at: NSPoint(x: left, y: y),
          size: 24, weight: .semibold, color: accent)
y += 22
y += draw("27 Mac tools.", at: NSPoint(x: left, y: y),
          size: 66, weight: .bold, color: text, kern: -2.6, lineHeight: 70)
y += draw("One menu-bar icon.", at: NSPoint(x: left, y: y),
          size: 66, weight: .bold, color: textMute, kern: -2.6, lineHeight: 70)
y += 30
_ = draw("14 tools free. Pro adds screenshots with markup, a clipboard manager and an XDR brightness boost.",
         at: NSPoint(x: left, y: y), size: 26, weight: .regular, color: textDim,
         width: column - 40, lineHeight: 36)

// Brand line along the bottom. Words only: the brand mark's laptop is
// near-black and vanishes on this background at any size that fits here.
let brandTop = H - 90
_ = draw("MaxCandela", at: NSPoint(x: left, y: brandTop),
         size: 22, weight: .semibold, color: text)
_ = draw("maxcandela.com", at: NSPoint(x: left + 138, y: brandTop + 1),
         size: 20, weight: .regular, color: textMute)

NSGraphicsContext.restoreGraphicsState()

try rep.representation(using: .png, properties: [:])!
    .write(to: outDir.appendingPathComponent("og.png"))
print("wrote og.png (1200×630)")
