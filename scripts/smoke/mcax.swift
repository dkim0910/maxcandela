// Drive MaxCandela's status menu through the Accessibility API, without
// opening it on screen — how the live 2.1.6 store build was smoke-tested on
// 2026-12-13 (CLAUDE.md, "Smoke test of 2.1.6"). The host running it needs
// Accessibility permission (the terminal does, once granted).
//
//   swiftc -O -o /tmp/mcax scripts/smoke/mcax.swift
//   /tmp/mcax status                        status item title (Timer, Focus, System…)
//   /tmp/mcax list [Tool …]                 rows of the top menu or a submenu, ✓ marks, slider values
//   /tmp/mcax press Tool Item …             choose a row (title prefix; "#3" = 4th row)
//   /tmp/mcax mark Tool Item                a row's checkmark
//   V=0.4 /tmp/mcax slider "#2"             set a menu slider (Extra Dim is #2, Warmth #3)
//   /tmp/mcax windows | wlist T | wact T i press|set v|focus | wclose T   panels
//   /tmp/mcax chord 11                      ⌃⌥⌘B with real modifier events (Carbon hot keys
//                                           ignore a bare keystroke that only carries flags)
//   /tmp/mcax rclick | click x y | esc      real input events — they go to whatever is on screen
//
// Targets the store bundle ID; MC_PID=<pid> targets another instance (a
// `.build/debug/MaxCandela` has no bundle ID). Caveat: pressing a row of a
// closed menu runs its action but skips menuWillOpen, so rows a tool rebuilds
// on open (Timer's Cancel, World Clock times, clipboard history rows) read
// stale here — check the effect (clipboard, pmset, gamma.swift, defaults)
// instead of the menu text.
import AppKit
import ApplicationServices

func attr(_ e: AXUIElement, _ a: String) -> AnyObject? {
    var v: AnyObject?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
}
func children(_ e: AXUIElement) -> [AXUIElement] { (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] }
func title(_ e: AXUIElement) -> String { (attr(e, kAXTitleAttribute) as? String) ?? "" }
func menuOf(_ e: AXUIElement) -> AXUIElement? { children(e).first { (attr($0, kAXRoleAttribute) as? String) == "AXMenu" } }
func items(_ m: AXUIElement) -> [AXUIElement] { children(m).filter { (attr($0, kAXRoleAttribute) as? String) == "AXMenuItem" } }
func mark(_ e: AXUIElement) -> String { (attr(e, "AXMenuItemMarkChar") as? String) ?? " " }
func enabled(_ e: AXUIElement) -> Bool { (attr(e, kAXEnabledAttribute) as? Bool) ?? true }

guard let app = (ProcessInfo.processInfo.environment["MC_PID"].flatMap { Int32($0) }.flatMap { NSRunningApplication(processIdentifier: $0) }) ?? NSRunningApplication.runningApplications(withBundleIdentifier: "com.maxcandela.MaxCandela").first else { print("not running"); exit(1) }
let ax = AXUIElementCreateApplication(app.processIdentifier)
guard let extras = attr(ax, "AXExtrasMenuBar"), let status = children(extras as! AXUIElement).first else { print("no status item"); exit(1) }
var args = Array(CommandLine.arguments.dropFirst())
let mode = args.isEmpty ? "status" : args.removeFirst()

if mode == "status" { print("status title: [\(title(status))]"); exit(0) }
if mode == "actions" { var n: CFArray?; AXUIElementCopyActionNames(status, &n); print(n as? [String] ?? []); exit(0) }
if mode == "showmenu" { let r = AXUIElementPerformAction(status, "AXShowMenu" as CFString); print("showmenu \(r.rawValue)"); exit(0) }
if mode == "windows" {
    for w in (attr(ax, kAXWindowsAttribute) as? [AXUIElement]) ?? [] {
        var pos = CGPoint.zero, size = CGSize.zero
        if let p = attr(w, kAXPositionAttribute) { AXValueGetValue(p as! AXValue, .cgPoint, &pos) }
        if let s = attr(w, kAXSizeAttribute) { AXValueGetValue(s as! AXValue, .cgSize, &size) }
        print("window [\(title(w))] role=\(attr(w, kAXSubroleAttribute) as? String ?? "") at \(Int(pos.x)),\(Int(pos.y)) \(Int(size.width))x\(Int(size.height))")
    }
    exit(0)
}

func post(_ t: CGEventType, _ p: CGPoint, _ b: CGMouseButton) { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: b)?.post(tap: .cghidEventTap) }
func key(_ code: CGKeyCode, _ flags: CGEventFlags = []) {
    for down in [true, false] { let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down); e?.flags = flags; e?.post(tap: .cghidEventTap) }
}
if mode == "rclick" {
    var pos = CGPoint.zero, size = CGSize.zero
    AXValueGetValue(attr(status, kAXPositionAttribute) as! AXValue, .cgPoint, &pos)
    AXValueGetValue(attr(status, kAXSizeAttribute) as! AXValue, .cgSize, &size)
    let c = CGPoint(x: pos.x + size.width / 2, y: pos.y + size.height / 2)
    post(.rightMouseDown, c, .right); usleep(60_000); post(.rightMouseUp, c, .right)
    print("right-clicked status item at \(Int(c.x)),\(Int(c.y))"); exit(0)
}
if mode == "click" { let pt = CGPoint(x: Double(args[0])!, y: Double(args[1])!); post(.leftMouseDown, pt, .left); usleep(50_000); post(.leftMouseUp, pt, .left); print("clicked \(pt)"); exit(0) }
if mode == "chord" { // full modifier sequence ⌃⌥⌘ + keycode
    let mods: [(CGKeyCode, CGEventFlags)] = [(59, .maskControl), (58, .maskAlternate), (55, .maskCommand)]
    var flags: CGEventFlags = []
    for (k, f) in mods { flags.insert(f); let e = CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: true); e?.flags = flags; e?.post(tap: .cghidEventTap); usleep(20_000) }
    for down in [true, false] { let e = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(Int(args[0])!), keyDown: down); e?.flags = flags; e?.post(tap: .cghidEventTap); usleep(30_000) }
    for (k, f) in mods.reversed() { flags.remove(f); let e = CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: false); e?.flags = flags; e?.post(tap: .cghidEventTap); usleep(20_000) }
    print("chord sent"); exit(0)
}
if mode == "esc" { key(53); print("escape"); exit(0) }
if mode == "hotkey" { // hotkey <keycode> : ctrl+opt+cmd
    key(CGKeyCode(Int(args[0])!), [.maskControl, .maskAlternate, .maskCommand]); print("sent ⌃⌥⌘ keycode \(args[0])"); exit(0)
}

func walk(_ e: AXUIElement, _ out: inout [AXUIElement], _ depth: Int = 0) {
    if depth > 12 { return }
    for c in children(e) {
        let r = attr(c, kAXRoleAttribute) as? String ?? ""
        if ["AXButton","AXTextField","AXTextArea","AXSlider","AXCheckBox","AXPopUpButton","AXStaticText","AXRow","AXImage","AXSearchField","AXMenuButton","AXRadioButton"].contains(r) { out.append(c) }
        walk(c, &out, depth + 1)
    }
}
func findWindow(_ t: String) -> AXUIElement? {
    ((attr(ax, kAXWindowsAttribute) as? [AXUIElement]) ?? []).first { title($0).hasPrefix(t) }
}
if mode == "wlist" || mode == "wact" {
    guard let w = findWindow(args[0]) else { print("no window \(args[0])"); exit(2) }
    var els: [AXUIElement] = []; walk(w, &els)
    if mode == "wlist" {
        for (i, e) in els.enumerated() {
            let r = attr(e, kAXRoleAttribute) as? String ?? ""
            let v = attr(e, kAXValueAttribute).map { "\($0)" } ?? ""
            let d = attr(e, kAXDescriptionAttribute) as? String ?? ""
            print("[\(i)] \(r) title=\(title(e)) desc=\(d) value=\(v.prefix(80).replacingOccurrences(of: "\n", with: "⏎"))")
        }
        exit(0)
    }
    let e = els[Int(args[1])!]
    if args[2] == "press" { print(AXUIElementPerformAction(e, kAXPressAction as CFString) == .success ? "pressed" : "press failed") }
    else if args[2] == "set" {
        let r = attr(e, kAXRoleAttribute) as? String ?? ""
        let val: CFTypeRef = (r == "AXSlider") ? NSNumber(value: Double(args[3])!) : args[3] as CFString
        print(AXUIElementSetAttributeValue(e, kAXValueAttribute as CFString, val) == .success ? "set" : "set failed")
    } else if args[2] == "focus" { print(AXUIElementSetAttributeValue(e, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success ? "focused" : "focus failed") }
    exit(0)
}
if mode == "wclose" {
    guard let w = findWindow(args[0]), let b = attr(w, kAXCloseButtonAttribute) else { print("no window/close button"); exit(2) }
    print(AXUIElementPerformAction(b as! AXUIElement, kAXPressAction as CFString) == .success ? "closed \(args[0])" : "close failed"); exit(0)
}
guard var menu = menuOf(status) else { print("no menu"); exit(1) }
var target: AXUIElement? = nil
for (i, p) in args.enumerated() {
    guard let hit = (p.hasPrefix("#") ? items(menu)[Int(p.dropFirst())!] : items(menu).first(where: { title($0).hasPrefix(p) })) else {
        print("NOT FOUND: \(p) among: " + items(menu).map(title).filter { !$0.isEmpty }.joined(separator: " | ")); exit(2)
    }
    target = hit
    if i < args.count - 1 { guard let sub = menuOf(hit) else { print("no submenu under \(p)"); exit(2) }; menu = sub }
}
switch mode {
case "press":
    let r = AXUIElementPerformAction(target!, kAXPressAction as CFString)
    print(r == .success ? "pressed \(args.last!)" : "press failed \(r.rawValue)")
case "list":
    let m = target.flatMap(menuOf) ?? menu
    for it in items(m) {
        let t = title(it)
        var extra = ""
        for c in children(it) where (attr(c, kAXRoleAttribute) as? String) != "AXMenu" {
            extra += " {\(attr(c, kAXRoleAttribute) as? String ?? "")=\(attr(c, kAXValueAttribute).map { "\($0)" } ?? title(c))}"
        }
        print("\(mark(it)) \(t.isEmpty ? "—" : t)\(enabled(it) ? "" : " [off]")\(extra)")
    }
case "slider":
    let sl = children(target!).first { (attr($0, kAXRoleAttribute) as? String) == "AXSlider" }!
    if args.count > 0, let v = Double(ProcessInfo.processInfo.environment["V"] ?? "") {
        print(AXUIElementSetAttributeValue(sl, kAXValueAttribute as CFString, NSNumber(value: v)) == .success ? "set \(v)" : "set failed")
    }
    print("slider value=\(attr(sl, kAXValueAttribute)!) min=\(attr(sl, kAXMinValueAttribute).map{"\($0)"} ?? "?") max=\(attr(sl, kAXMaxValueAttribute).map{"\($0)"} ?? "?")")
case "mark":
    print("\(title(target!)) mark=[\(mark(target!))]")
default: print("modes: status|windows|list|press|mark")
}
