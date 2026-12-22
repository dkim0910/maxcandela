// Trim raw menu captures to the margins the composer's positions are made for.
//
//   swift scripts/trim-menu-shot.swift <capture.png>…       (changes the files)
//
// From macOS 27 a menu's window includes a wide transparent border (75 pt on
// each side), so the rectangle the app reports, and with it the capture, grew
// by 150 pt each way. In the App Store pictures that border covered the menus
// beside it. This finds the menu, as crop-menu-shot.swift does, and keeps the
// margins the captures had on macOS 26. Trimming twice changes nothing.
import AppKit

let side = 88, top = 44, bottom = 132   // pixels, at 2×

for path in CommandLine.arguments.dropFirst() {
    let url = URL(fileURLWithPath: path)
    guard let data = try? Data(contentsOf: url), let cg = NSBitmapImageRep(data: data)?.cgImage else {
        FileHandle.standardError.write("can't read \(path)\n".data(using: .utf8)!)
        exit(1)
    }
    let width = cg.width, height = cg.height
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8,
                            bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
    func luma(_ x: Int, _ y: Int) -> Int {
        let i = (y * width + x) * 4
        return (Int(pixels[i]) * 3 + Int(pixels[i + 1]) * 6 + Int(pixels[i + 2])) / 10
    }

    let threshold = luma(2, 2) + 25
    var minX = width, minY = height, maxX = -1, maxY = -1
    for y in 0..<height {
        for x in 0..<width where luma(x, y) > threshold {
            minX = min(minX, x); maxX = max(maxX, x)
            minY = min(minY, y); maxY = max(maxY, y)
        }
    }
    guard maxX > minX, maxY > minY else {
        FileHandle.standardError.write("no menu found in \(path)\n".data(using: .utf8)!)
        exit(1)
    }
    let left = max(0, minX - side), upper = max(0, minY - top)
    let rect = CGRect(x: left, y: upper, width: min(width, maxX + 1 + side) - left,
                      height: min(height, maxY + 1 + bottom) - upper)
    guard Int(rect.width) < width || Int(rect.height) < height, let trimmed = cg.cropping(to: rect) else { continue }
    try! NSBitmapImageRep(cgImage: trimmed).representation(using: .png, properties: [:])!.write(to: url)
    print("trimmed \(url.lastPathComponent) to \(Int(rect.width))x\(Int(rect.height))")
}
