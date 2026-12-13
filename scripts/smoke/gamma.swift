// Prints the main display's gamma table ends and live EDR headroom, from
// outside the app — CGGetDisplayTransferByTable sees MaxCandela's tables.
// Boost at 4.0× headroom reads top 1.8779 (= 4^(1/2.2)); native reads 1.0000.
//   swiftc -O -o /tmp/gamma scripts/smoke/gamma.swift && /tmp/gamma
import CoreGraphics
import AppKit
let id = CGMainDisplayID()
var n: UInt32 = 0
let cap: UInt32 = 1024
var r = [CGGammaValue](repeating: 0, count: Int(cap)), g = r, b = r
CGGetDisplayTransferByTable(id, cap, &r, &g, &b, &n)
let last = Int(n) - 1
let headroom = NSScreen.main?.maximumExtendedDynamicRangeColorComponentValue ?? 0
print(String(format: "table n=%d  top r=%.4f g=%.4f b=%.4f  mid r=%.4f  edr=%.3f", n, r[last], g[last], b[last], r[Int(n)/2], headroom))
