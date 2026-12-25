import XCTest
@testable import MaxCandela

/// Pure-logic tests for the toolbox (everything in the menu that is not the
/// display). The tools' system calls are thin wrappers; what can go wrong
/// quietly is the arithmetic and the text handling, which is what is here.
final class ToolsTests: XCTestCase {

    // MARK: - Text tools

    func testCaseAndWhitespaceTools() {
        XCTAssertEqual(TextTransform.uppercase.apply(to: "max Candela"), "MAX CANDELA")
        XCTAssertEqual(TextTransform.lowercase.apply(to: "Max CANDELA"), "max candela")
        XCTAssertEqual(TextTransform.titleCase.apply(to: "max candela"), "Max Candela")
        // Trims each line and the whole, but keeps the line structure.
        XCTAssertEqual(TextTransform.trim.apply(to: "  a  \n\t b \n\n"), "a\nb")
    }

    func testLineTools() {
        // Natural order: 2 before 10, the way Finder sorts.
        XCTAssertEqual(TextTransform.sortLines.apply(to: "item 10\nitem 2\nitem 1"), "item 1\nitem 2\nitem 10")
        XCTAssertEqual(TextTransform.removeDuplicateLines.apply(to: "a\nb\na\nc\nb"), "a\nb\nc")
        // Windows line endings are line ends too, and stay as they were.
        XCTAssertEqual(TextTransform.trim.apply(to: "  a  \r\n  b  \r\n"), "a\r\nb")
        XCTAssertEqual(TextTransform.sortLines.apply(to: "c\r\na\r\nb"), "a\r\nb\r\nc")
        XCTAssertEqual(TextTransform.removeDuplicateLines.apply(to: "b\r\na\r\nb"), "b\r\na")
    }

    func testURLToolsRoundTrip() {
        let original = "a b&c=d/é?"
        let encoded = TextTransform.urlEncode.apply(to: original)
        XCTAssertEqual(encoded, "a%20b%26c%3Dd%2F%C3%A9%3F")
        XCTAssertEqual(TextTransform.urlDecode.apply(to: encoded ?? ""), original)
    }

    func testBase64RoundTripAndRejection() {
        XCTAssertEqual(TextTransform.base64Encode.apply(to: "héllo"), "aMOpbGxv")
        XCTAssertEqual(TextTransform.base64Decode.apply(to: " aMOpbGxv\n"), "héllo")
        // Not Base64: the clipboard must be left alone (nil), not blanked.
        XCTAssertNil(TextTransform.base64Decode.apply(to: "not base64!"))
    }

    func testJSONTools() {
        XCTAssertEqual(TextTransform.minifyJSON.apply(to: "{ \"b\": 1,\n \"a\": [1, 2] }"), "{\"a\":[1,2],\"b\":1}")
        let pretty = TextTransform.prettyJSON.apply(to: "{\"a\":\"http://x/y\"}")
        XCTAssertEqual(pretty?.contains("\n"), true)
        // Slashes must survive — escaped "\/" in a pasted URL is a classic.
        XCTAssertEqual(pretty?.contains("http://x/y"), true)
        XCTAssertNil(TextTransform.prettyJSON.apply(to: "{ nope"))
    }

    // MARK: - Clipboard history

    func testHistoryIsNewestFirstWithoutDuplicates() {
        var history = ClipboardHistory()
        history.add("one")
        history.add("two")
        history.add("one")
        XCTAssertEqual(history.entries, ["one", "two"])
        history.add("   \n")          // nothing worth remembering
        XCTAssertEqual(history.entries.count, 2)
    }

    func testHistoryIsCapped() {
        var history = ClipboardHistory()
        for index in 0..<(ClipboardHistory.freeCapacity + 5) { history.add("clip \(index)") }
        XCTAssertEqual(history.entries.count, ClipboardHistory.freeCapacity)
        XCTAssertEqual(history.entries.first, "clip \(ClipboardHistory.freeCapacity + 4)")
    }

    func testHistoryMenuTitleIsOneShortLine() {
        XCTAssertEqual(ClipboardHistory.menuTitle(for: "\n   first line  \nsecond"), "first line")
        let long = ClipboardHistory.menuTitle(for: String(repeating: "x", count: 200), limit: 20)
        XCTAssertEqual(long.count, 20)
        XCTAssertTrue(long.hasSuffix("…"))
    }

    // MARK: - Color picker

    func testHexRoundTrip() {
        XCTAssertEqual(ColorPickerTool.hex(red: 1, green: 0.5, blue: 0), "#FF8000")
        // Out-of-gamut samples (a wide-gamut display) clamp instead of wrapping.
        XCTAssertEqual(ColorPickerTool.hex(red: 1.2, green: -0.1, blue: 0), "#FF0000")
        let parts = ColorPickerTool.components(hex: "#FF8000")
        XCTAssertEqual(parts?.red, 1)
        XCTAssertEqual(parts?.green ?? 0, 128.0 / 255, accuracy: 0.0001)
        XCTAssertNil(ColorPickerTool.components(hex: "#XYZ"))
    }

    func testRecentColors() {
        XCTAssertEqual(ColorPickerTool.adding("#000000", to: ["#111111", "#000000"]), ["#000000", "#111111"])
        XCTAssertEqual(ColorPickerTool.adding("#9", to: ["#1", "#2", "#3"], limit: 3), ["#9", "#1", "#2"])
    }

    // MARK: - Timer + Keep Awake

    func testTimerFormat() {
        XCTAssertEqual(TimerTool.format(remaining: 1499), "24:59")
        XCTAssertEqual(TimerTool.format(remaining: 3900), "1:05:00")
        // Rounds up, so a fresh 5-minute timer reads 5:00, not 4:59.
        XCTAssertEqual(TimerTool.format(remaining: 299.4), "5:00")
        XCTAssertEqual(TimerTool.format(remaining: -3), "0:00")
    }

    func testKeepAwakeText() {
        XCTAssertEqual(KeepAwakeTool.durationTitle(minutes: 0), "Until I Turn It Off")
        XCTAssertEqual(KeepAwakeTool.durationTitle(minutes: 30), "For 30 Minutes")
        XCTAssertEqual(KeepAwakeTool.durationTitle(minutes: 60), "For 1 Hour")
        XCTAssertEqual(KeepAwakeTool.durationTitle(minutes: 240), "For 4 Hours")
        XCTAssertEqual(KeepAwakeTool.remainingText(seconds: 3900), "1 h 05 min left")
        XCTAssertEqual(KeepAwakeTool.remainingText(seconds: 20), "under a minute left")
    }

    // MARK: - System

    func testCPUUsageIsAShareOfElapsedTicks() {
        let before = SystemStats.CPUTicks(busy: 100, idle: 900)
        let after = SystemStats.CPUTicks(busy: 150, idle: 1050)
        XCTAssertEqual(SystemStats.cpuUsage(from: before, to: after) ?? -1, 0.25, accuracy: 0.0001)
        // No time passed, or counters went backwards: no figure, not 0% or NaN.
        XCTAssertNil(SystemStats.cpuUsage(from: before, to: before))
        XCTAssertNil(SystemStats.cpuUsage(from: after, to: before))
    }

    func testBatteryHealthRejectsNonsense() {
        XCTAssertEqual(SystemStats.health(rawMaxCapacity: 7357, designCapacity: 8694) ?? 0, 0.846, accuracy: 0.001)
        XCTAssertNil(SystemStats.health(rawMaxCapacity: nil, designCapacity: 8694))
        XCTAssertNil(SystemStats.health(rawMaxCapacity: 7357, designCapacity: 0))
        // A unit change in some future macOS must not show as "8400% health".
        XCTAssertNil(SystemStats.health(rawMaxCapacity: 84, designCapacity: 1))
    }

    func testUptimeText() {
        XCTAssertEqual(SystemStats.uptimeText(seconds: 8 * 60), "8 min")
        XCTAssertEqual(SystemStats.uptimeText(seconds: 5 * 3600 + 12 * 60), "5 h 12 min")
        XCTAssertEqual(SystemStats.uptimeText(seconds: 3 * 86_400 + 4 * 3600), "3 d 4 h")
    }

    func testCPUTemperatureIsTheAverageAndTheHottest() {
        let korea = Locale(identifier: "en_KR"), us = Locale(identifier: "en_US")
        XCTAssertEqual(SMCSensors.cpuText([70, 80, 90], locale: korea), "80°C, hottest 90°C")
        XCTAssertEqual(SMCSensors.cpuText([70, 80, 90], locale: us), "176°F, hottest 194°F")
        XCTAssertNil(SMCSensors.cpuText([], locale: korea))
        // Performance and efficiency cores; not the GPU, battery or SSD.
        XCTAssertTrue(SMCSensors.isCPUSensor(SMCSensors.code("Tp01")))
        XCTAssertTrue(SMCSensors.isCPUSensor(SMCSensors.code("Te00")))
        XCTAssertFalse(SMCSensors.isCPUSensor(SMCSensors.code("Tg05")))
        XCTAssertFalse(SMCSensors.isCPUSensor(SMCSensors.code("TB0T")))
    }

    func testFanSpeedText() {
        let locale = Locale(identifier: "en_US")
        XCTAssertEqual(SMCSensors.fanText([1716.6, 1827.7], locale: locale), "1,717 and 1,828 rpm")
        XCTAssertEqual(SMCSensors.fanText([1200], locale: locale), "1,200 rpm")
        // An idle MacBook Pro stops its fans; a MacBook Air has none.
        XCTAssertEqual(SMCSensors.fanText([0, 0], locale: locale), "off")
        XCTAssertNil(SMCSensors.fanText([], locale: locale))
    }

    // MARK: Fan control (builds from the repo only)

    private let fanLimits = [1499.0...4296, 1499.0...4744]

    func testFanSpeedStaysWithinTheFansOwnLimits() {
        XCTAssertEqual(FanGovernor.speed(percent: 100, limits: fanLimits[0]), 4296)
        XCTAssertEqual(FanGovernor.speed(percent: 0, limits: fanLimits[0]), 1499)
        XCTAssertEqual(FanGovernor.speed(percent: 900, limits: fanLimits[0]), 4296)
        XCTAssertEqual(FanGovernor.speed(percent: -5, limits: fanLimits[0]), 1499)
    }

    func testFansAreHeldAtOnceAndGivenBackAtZero() {
        var governor = FanGovernor()
        XCTAssertEqual(governor.next(now: 0, hottest: 60, asked: [0, 0], limits: fanLimits), .macOS)
        governor.request.percent = 100
        XCTAssertEqual(governor.next(now: 1, hottest: 60, asked: [0, 0], limits: fanLimits), .hold([4296, 4744]))
        governor.request.percent = 0
        XCTAssertEqual(governor.next(now: 2, hottest: 60, asked: [4296, 4744], limits: fanLimits), .macOS)
    }

    func testFansNeverRunSlowerThanMacOSWants() {
        var governor = FanGovernor()
        governor.request.percent = 10
        // macOS already runs them faster: it keeps them.
        XCTAssertEqual(governor.next(now: 0, hottest: 90, asked: [3000, 3000], limits: fanLimits), .macOS)
        // It wants less now, so they are held; the faster fan keeps its speed.
        XCTAssertEqual(governor.next(now: 1, hottest: 90, asked: [1600, 2000], limits: fanLimits),
                       .hold([FanGovernor.speed(percent: 10, limits: fanLimits[0]), 2000]))
        // Hotter: macOS gets them back, long enough to choose.
        XCTAssertEqual(governor.next(now: 31, hottest: 95, asked: [1779, 2000], limits: fanLimits), .macOS)
        XCTAssertEqual(governor.next(now: 33, hottest: 95, asked: [1779, 2000], limits: fanLimits), .macOS)
        XCTAssertEqual(governor.next(now: 36, hottest: 95, asked: [3500, 3500], limits: fanLimits), .macOS)
    }

    func testFansAreHeldWithoutABreakWhenThereIsNothingToLookFor() {
        // Cool, or already flat out, for the slider or for the boost.
        for (request, hottest) in [(FanGovernor.Request(percent: 40), 60.0), (.init(percent: 100), 95),
                                   (.init(extra: 100), 95)] {
            var governor = FanGovernor()
            governor.request = request
            for second in 0..<900 {
                let order = governor.next(now: Double(second), hottest: hottest, asked: [0, 0], limits: fanLimits)
                XCTAssertNotEqual(order, .macOS, "\(request) at \(second) s")
            }
        }
    }

    func testFansGoBackToMacOSWithoutATemperature() {
        var governor = FanGovernor()
        governor.request.percent = 50
        XCTAssertNotEqual(governor.next(now: 0, hottest: 60, asked: [0, 0], limits: fanLimits), .macOS)
        XCTAssertEqual(governor.next(now: 1, hottest: nil, asked: [0, 0], limits: fanLimits), .macOS)
        XCTAssertEqual(governor.next(now: 9, hottest: 60, asked: [0], limits: fanLimits), .macOS)
    }

    func testTheBoostAddsToWhatMacOSWants() {
        // 20% of each fan's own range.
        let more = fanLimits.map { ($0.upperBound - $0.lowerBound) * 0.2 }
        var governor = FanGovernor()
        governor.request.extra = 20
        // Fans off: from their slowest speed, the slider's 20%.
        XCTAssertEqual(governor.next(now: 0, hottest: 60, asked: [0, 0], limits: fanLimits),
                       .hold(fanLimits.map { FanGovernor.speed(percent: 20, limits: $0) }))

        // macOS already runs them: that and 20%, up to the fan's fastest.
        governor = FanGovernor()
        governor.request.extra = 20
        XCTAssertEqual(governor.next(now: 0, hottest: 85, asked: [2500, 4700], limits: fanLimits),
                       .hold([2500 + more[0], 4744]))

        // The slider counts when it is faster, and the two don't add up.
        governor = FanGovernor()
        governor.request = .init(percent: 50, extra: 20)
        XCTAssertEqual(governor.next(now: 0, hottest: 60, asked: [0, 0], limits: fanLimits),
                       .hold(fanLimits.map { FanGovernor.speed(percent: 50, limits: $0) }))

        // Boost off, slider at Auto: macOS has them back at once.
        governor.request = .init()
        XCTAssertEqual(governor.next(now: 1, hottest: 60, asked: [2897, 3121], limits: fanLimits), .macOS)
    }

    func testTheBoostsFansFollowOnlyWhatMacOSReports() {
        XCTAssertEqual(FanControl.boostExtra(for: .nominal), 5)
        XCTAssertEqual(FanControl.boostExtra(for: .fair), 5)
        XCTAssertEqual(FanControl.boostExtra(for: .serious), 80)
        XCTAssertEqual(FanControl.boostExtra(for: .critical), 100)
    }

    /// macOS reports heat in the middle of a boost, and that it is over.
    func testTheFansFollowMacOSWhileTheBoostIsOn() {
        let key = "MAXCANDELA_FORCE_THERMAL"
        defer { UserDefaults.standard.removeObject(forKey: key) }
        let tool = SystemTool()
        defer { tool.shutdown() }
        func report(_ state: String) {
            UserDefaults.standard.set(state, forKey: key)
            NotificationCenter.default.post(name: ProcessInfo.thermalStateDidChangeNotification, object: nil)
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        report("serious")
        XCTAssertEqual(tool.fanControl.extra, 0, "the boost is off")
        report("nominal")
        tool.boostChanged(true)
        XCTAssertEqual(tool.fanControl.extra, 5)
        for (state, extra) in [("serious", 80), ("critical", 100), ("serious", 80), ("fair", 5)] {
            report(state)
            XCTAssertEqual(tool.fanControl.extra, extra, state)
        }
        // Off within the second after which the password would be asked for.
        tool.boostChanged(false)
        XCTAssertEqual(tool.fanControl.extra, 0)
    }

    /// A hot minute early in a long boost must not leave the fans loud for
    /// the rest of it.
    func testFansComeDownAgainAfterAHotSpell() {
        var governor = FanGovernor()
        governor.request.extra = 20
        let quiet = FanGovernor.Order.hold(fanLimits.map { FanGovernor.speed(percent: 20, limits: $0) })
        XCTAssertNotEqual(governor.next(now: 0, hottest: 90, asked: [3000, 3000], limits: fanLimits), quiet)
        // Cool since: one more look at what macOS wants, which is nothing.
        XCTAssertEqual(governor.next(now: 31, hottest: 55, asked: [3559, 3649], limits: fanLimits), .macOS)
        XCTAssertEqual(governor.next(now: 36, hottest: 55, asked: [0, 0], limits: fanLimits), quiet)
        // And from then on no more breaks.
        for second in 37..<300 {
            XCTAssertEqual(governor.next(now: Double(second), hottest: 55, asked: [2058, 2148], limits: fanLimits), quiet)
        }
    }

    /// Seen on hardware 2026-12-23: a chip between 82 and 90°C, macOS content
    /// without fans, and the fans stopped for every look, twice a minute.
    func testAWarmChipDoesNotStopTheFansOverAndOver() {
        for request in [FanGovernor.Request(extra: 20), .init(percent: 50)] {
            var governor = FanGovernor()
            governor.request = request
            var givenBack = 0, looks = 0, last = FanGovernor.Order.macOS
            for second in 0..<1800 {
                let jitter = [0.0, 3, 4, 1, 1, 2, 2, 5, -1, -2, 0, 3][second % 12]
                let order = governor.next(now: Double(second), hottest: 85 + jitter, asked: [0, 0], limits: fanLimits)
                if order == .macOS { givenBack += 1; if last != .macOS { looks += 1 } }
                last = order
            }
            XCTAssertLessThanOrEqual(looks, 6, "one in five minutes")
            XCTAssertGreaterThan(looks, 3, "but macOS is still asked")
            XCTAssertLessThanOrEqual(givenBack, 30)
        }
    }

    /// macOS wants more as the chip heats up: it must be asked in time.
    func testAChipThatHeatsUpGetsMacOSAsked() {
        var governor = FanGovernor()
        governor.request.percent = 10
        var fastest = 0.0
        for second in 0..<240 {
            let hottest = min(100, 80 + Double(second) / 6) // 100°C after two minutes
            let macOS = hottest > 90 ? 3500.0 : 0
            if case .hold(let speeds) = governor.next(now: Double(second), hottest: hottest, asked: [macOS, macOS],
                                                      limits: fanLimits) { fastest = speeds[0] }
            if second > 130 { XCTAssertTrue(governor.order == .macOS || fastest >= 3500, "at \(second) s") }
        }
    }

    func testFanHelperTakesOnlyWholeLinesWithNumbersItKnows() {
        typealias Request = FanGovernor.Request
        XCTAssertEqual(FanGovernor.request(in: "10\n40\n"), Request(percent: 40))
        XCTAssertEqual(FanGovernor.request(in: "10+20\n0+2"), Request(percent: 10, extra: 20)) // may become "0+20"
        XCTAssertEqual(FanGovernor.request(in: "0+20\n101\n-1\nx\n5+\n+5\n1+2+3\n5+101\n\n"), Request(extra: 20))
        XCTAssertNil(FanGovernor.request(in: "50"))
        for request in [Request(), Request(percent: 100, extra: 20), Request(extra: 20)] {
            XCTAssertEqual(FanGovernor.request(in: FanGovernor.line(for: request)), request)
        }
    }

    func testFanControlTexts() {
        XCTAssertEqual(FanControl.levelText(0), "Auto")
        XCTAssertEqual(FanControl.levelText(0.4), "40%")
        XCTAssertNil(FanControl.problem(in: "0:311: execution error: User canceled. (-128)\n"))
        XCTAssertEqual(FanControl.problem(in: "0:311: execution error: This Mac has no fans that can be set. (1)\n"),
                       "This Mac has no fans that can be set.")
        XCTAssertEqual(FanControl.problem(in: ""), "The fan helper stopped.")
    }

    func testFanSocketTellsRootFromEveryoneElse() throws {
        let path = NSTemporaryDirectory() + "fan-test-\(UUID().uuidString.prefix(8))"
        defer { unlink(path) }
        let listening = try XCTUnwrap(UnixSocket.listen(at: path))
        let near = try XCTUnwrap(UnixSocket.connect(to: path))
        let far = try XCTUnwrap(UnixSocket.accept(from: listening))
        XCTAssertEqual(UnixSocket.peerIsRoot(far), getuid() == 0)
        // Closing one side is what tells the other that the app is gone.
        close(near)
        var byte: UInt8 = 0
        XCTAssertEqual(read(far, &byte, 1), 0)
        close(far)
        close(listening)
    }

    /// The real tool, its row clicked: no address until it is asked for, then
    /// in the menu and the menu bar together, and gone from both again.
    func testLocalIPShowsOnlyOnceSwitchedOn() throws {
        guard let ip = SystemStats.localIPAddress() else { throw XCTSkip("no network") }
        let keys = ["com.maxcandela.system.pins", "com.maxcandela.system.showsLocalIP"]
        let before = keys.map { UserDefaults.standard.object(forKey: $0) }
        defer { zip(keys, before).forEach { UserDefaults.standard.set($1, forKey: $0) } }
        UserDefaults.standard.set(["localIP", "uptime"], forKey: keys[0])
        UserDefaults.standard.removeObject(forKey: keys[1]) // a new install

        let tool = SystemTool()
        defer { tool.shutdown() }
        tool.menuWillOpen()
        let menu = try XCTUnwrap(tool.menuItem.submenu)
        let show = try XCTUnwrap(menu.items.first { $0.title == "Show Local IP" })
        let pins = try XCTUnwrap(menu.items.first { $0.title == "Show in Menu Bar" }?.submenu)
        let pin = try XCTUnwrap(pins.items.first { $0.title == "Local IP" })
        func click() { menu.performActionForItem(at: menu.index(of: show)) }
        func expect(shown: Bool, line: UInt = #line) {
            XCTAssertEqual(show.state, shown ? .on : .off, line: line)
            XCTAssertEqual(menu.items.contains { !$0.isHidden && $0.title.contains(ip) }, shown, line: line)
            XCTAssertEqual(pin.isHidden, !shown, line: line)
            XCTAssertEqual(tool.statusText?.hasPrefix("UP "), true, line: line)
            XCTAssertEqual(tool.statusText?.contains(ip), shown, line: line)
        }
        expect(shown: false)
        click()
        expect(shown: true)
        XCTAssertTrue(UserDefaults.standard.bool(forKey: keys[1]), "and it stays that way")
        click()
        expect(shown: false)
    }

    func testPinnedFiguresForTheMenuBar() {
        let all = Set(SystemPin.allCases)
        XCTAssertEqual(SystemPin.statusText(pins: all, cpu: 0.124, memory: 0.61,
                                            diskFreeBytes: 212_400_000_000, battery: 84),
                       "CPU 12%  RAM 61%  SSD 212 GB  BAT 84%")
        // Every row of the menu can be pinned.
        XCTAssertEqual(SystemPin.statusText(pins: all, cpu: 0.12, memory: 0.61, diskFreeBytes: 212_000_000_000,
                                            battery: 84, batteryHealth: 0.91, uptime: 3 * 86_400 + 4 * 3600,
                                            localIP: "192.168.1.20", temperature: "62°C", fans: "3,125"),
                       "CPU 12%  62°C  FAN 3,125  RAM 61%  SSD 212 GB  BAT 84%  HEALTH 91%  UP 3 d 4 h  IP 192.168.1.20")
        // Swap beside the memory, for whoever chose it; none is worth saying.
        XCTAssertEqual(SystemPin.statusText(pins: [.memory, .swap], cpu: nil, memory: 0.61, swapBytes: 14_446_530_560,
                                            diskFreeBytes: nil, battery: nil), "RAM 61%  SWAP 13.5 GB")
        XCTAssertEqual(SystemPin.statusText(pins: [.swap], cpu: nil, memory: 0.61, swapBytes: 0,
                                            diskFreeBytes: nil, battery: nil), "SWAP 0.0 GB")
        XCTAssertEqual(SystemPin.statusText(pins: [.memory], cpu: nil, memory: 0.61, swapBytes: 14_446_530_560,
                                            diskFreeBytes: nil, battery: nil), "RAM 61%")
        XCTAssertEqual(SystemPin.statusText(pins: [.fans], cpu: 0.5, memory: nil, diskFreeBytes: nil, battery: nil,
                                            fans: "off"), "FAN off")
        // What is saved: renaming one would drop it from people's menu bars.
        XCTAssertEqual(Set(SystemPin.allCases.map(\.rawValue)),
                       ["cpu", "cpuTemperature", "fans", "memory", "swap", "disk", "battery", "batteryHealth", "uptime", "localIP"])
        // Only what was pinned, in the fixed order.
        XCTAssertEqual(SystemPin.statusText(pins: [.battery, .cpu], cpu: 0.5, memory: 0.9,
                                            diskFreeBytes: 1, battery: 100), "CPU 50%  BAT 100%")
        // Single digits are padded so the width holds as 9% becomes 10%.
        XCTAssertEqual(SystemPin.statusText(pins: [.cpu], cpu: 0.09, memory: nil, diskFreeBytes: nil, battery: nil),
                       "CPU \u{2007}9%")
        // No battery on a desktop: left out, not a dash. Nothing pinned: nil.
        XCTAssertEqual(SystemPin.statusText(pins: [.battery, .memory], cpu: nil, memory: 0.3,
                                            diskFreeBytes: nil, battery: nil), "RAM 30%")
        XCTAssertNil(SystemPin.statusText(pins: [], cpu: 0.5, memory: 0.5, diskFreeBytes: 5, battery: 5))
        XCTAssertNil(SystemPin.statusText(pins: [.cpu], cpu: nil, memory: nil, diskFreeBytes: nil, battery: nil))
    }

    func testCopyingARowTakesOnlyTheFigure() {
        XCTAssertEqual(SystemTool.value(ofRow: "Local IP — 192.168.1.20"), "192.168.1.20")
        XCTAssertEqual(SystemTool.value(ofRow: "CPU — 12%"), "12%")
        XCTAssertEqual(SystemTool.swapRow(1_610_612_736), "Swap Used — 1.5 GB")
        XCTAssertEqual(SystemTool.swapRow(0), "Swap Used — none")
    }

    func testLiveReadingsWorkOnThisMac() {
        // The one test that touches the system: these reads must not fail on
        // a real Mac, or the System menu would be a column of blanks.
        XCTAssertNotNil(SystemStats.cpuTicks())
        XCTAssertGreaterThan(SystemStats.memoryUsed() ?? 0, 0)
        XCTAssertNotNil(SystemStats.swapUsed())
        XCTAssertGreaterThan(SystemStats.disk()?.total ?? 0, 0)
        XCTAssertNotNil(SystemStats.bootDate())
    }

    // MARK: - Menu sliders

    func testSliderValueText() {
        XCTAssertEqual(SliderMenuItemView.percent(0), "Off")
        XCTAssertEqual(SliderMenuItemView.percent(0.004), "Off")
        XCTAssertEqual(SliderMenuItemView.percent(0.4), "40%")
        XCTAssertEqual(SliderMenuItemView.percent(7), "100%")
    }

    // MARK: - Generate

    func testPasswordIsFullLengthFromTheAlphabetAndNotRepeated() {
        let first = Generator.password()
        XCTAssertEqual(first.count, 20)
        XCTAssertTrue(first.allSatisfy(Generator.passwordAlphabet.contains))
        // Look-alike characters are the reason the alphabet is hand-picked.
        XCTAssertFalse(Generator.passwordAlphabet.contains("0"))
        XCTAssertFalse(Generator.passwordAlphabet.contains("O"))
        XCTAssertFalse(Generator.passwordAlphabet.contains("l"))
        XCTAssertNotEqual(first, Generator.password())
        XCTAssertEqual(Generator.password(length: 64).count, 64)
    }

    func testTimestampsDescribeTheGivenMoment() {
        let moment = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(Generator.unixTime.make(now: moment), "1800000000")
        XCTAssertEqual(Generator.isoDate.make(now: moment), "2027-01-15T08:00:00Z")
        XCTAssertNotNil(UUID(uuidString: Generator.uuid.make()))
    }

    // MARK: - World clock

    func testWorldClockRowFlagsADifferentDay() throws {
        let newYork = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let tokyo = try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))
        let locale = Locale(identifier: "en_US")
        // 2027-01-15 20:00 in New York is 10:00 the next morning in Tokyo.
        let evening = Date(timeIntervalSince1970: 1_800_000_000 + 17 * 3600)
        let there = WorldClockTool.row(city: "Tokyo", zone: tokyo, now: evening, local: newYork, locale: locale)
        XCTAssertTrue(there.hasPrefix("Tokyo — 10:00"), there)
        XCTAssertTrue(there.hasSuffix(", tomorrow"), there)
        let back = WorldClockTool.row(city: "New York", zone: newYork, now: evening, local: tokyo, locale: locale)
        XCTAssertTrue(back.hasSuffix(", yesterday"), back)
        // Same calendar day: no suffix.
        let same = WorldClockTool.row(city: "New York", zone: newYork, now: evening, local: newYork, locale: locale)
        XCTAssertFalse(same.contains(","), same)
    }

    func testEveryListedCityHasARealTimeZone() {
        for city in WorldClockTool.cities {
            XCTAssertNotNil(TimeZone(identifier: city.zone), city.name)
        }
    }

    // MARK: - Click behaviour + welcome

    func testExistingInstallsKeepTheClickTheyLearned() {
        XCTAssertTrue(MenuBarController.initialClickTogglesBoost(existingInstall: true))
        XCTAssertFalse(MenuBarController.initialClickTogglesBoost(existingInstall: false))
    }

    func testWelcomeDescribesTheClickTheAppActuallyHas() {
        XCTAssertTrue(WelcomeViewController.bodyText(clickTogglesBoost: true, hasWidgets: false).contains("Double-click"))
        let toolbox = WelcomeViewController.bodyText(clickTogglesBoost: false, hasWidgets: false)
        XCTAssertTrue(toolbox.contains("Click it for your tools"))
        XCTAssertFalse(toolbox.contains("Double-click"))
        // Both versions point at Search Tools, and neither sells a tool the
        // App Store build hides (Window Snapping is sandbox-gated).
        for text in [toolbox, WelcomeViewController.bodyText(clickTogglesBoost: true, hasWidgets: false)] {
            XCTAssertTrue(text.contains("Search Tools"))
            XCTAssertFalse(text.lowercased().contains("snap"))
        }
    }

    func testWelcomeMentionsWidgetsOnlyInABuildThatHasThem() {
        for click in [true, false] {
            let with = WelcomeViewController.bodyText(clickTogglesBoost: click, hasWidgets: true)
            let without = WelcomeViewController.bodyText(clickTogglesBoost: click, hasWidgets: false)
            XCTAssertTrue(with.contains(WidgetHelp.welcomeLine))
            XCTAssertFalse(without.lowercased().contains("widget"), "swift run and dist/ have no widgets")
            // Nothing else changes with it.
            XCTAssertEqual(with.replacingOccurrences(of: "\n\n" + WidgetHelp.welcomeLine, with: ""), without)
        }
        // The sentence points at the menu row by its name (the row ends in
        // an ellipsis, the sentence doesn't).
        let row = WidgetHelp.menuTitle.replacingOccurrences(of: "…", with: "")
        XCTAssertTrue(WidgetHelp.welcomeLine.contains(row))
    }

    func testWidgetHelpNamesEveryWidgetTheGalleryLists() throws {
        // The names the widget gallery shows are each widget's
        // configurationDisplayName in WidgetExtension/ (not compiled into
        // this target, so read from the source).
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("WidgetExtension")
        let pattern = try NSRegularExpression(pattern: #"configurationDisplayName\("([^"]+)"\)"#)
        var names: [String] = []
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            for match in pattern.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                names.append(String(source[try XCTUnwrap(Range(match.range(at: 1), in: source))]))
            }
        }
        XCTAssertEqual(names.count, WidgetShare.Kind.allCases.count, "one name per kind")
        for name in names {
            XCTAssertTrue(WidgetHelp.text.contains(name), "the help leaves out \(name)")
        }
        // Apple's own names for the two commands (Mac User Guide).
        XCTAssertTrue(WidgetHelp.text.contains("Edit Widgets"))
        XCTAssertTrue(WidgetHelp.text.contains("Remove Widget"))
    }

    // MARK: - Clipboard manager (Pro)

    func testPinsSurviveEvictionAndSortFirst() {
        var history = ClipboardHistory()
        history.add("keep me", capacity: 3)
        history.togglePin("keep me")
        for index in 0..<10 { history.add("clip \(index)", capacity: 3) }
        // Three unpinned survive, plus the pin — pinning means it stays.
        XCTAssertEqual(history.entries.count, 4)
        XCTAssertEqual(history.ordered().first, "keep me")
        XCTAssertEqual(history.ordered().dropFirst().first, "clip 9")
        history.remove("keep me")
        XCTAssertFalse(history.isPinned("keep me"))
    }

    func testSearchIgnoresCaseAndAccents() {
        var history = ClipboardHistory()
        ["Café menu", "invoice 42", "CAFETERIA"].forEach { history.add($0) }
        XCTAssertEqual(history.ordered(matching: "cafe"), ["CAFETERIA", "Café menu"])
        XCTAssertEqual(history.ordered(matching: "  "), history.entries)
        XCTAssertTrue(history.ordered(matching: "zzz").isEmpty)
    }

    func testDroppingToTheFreeTierTrimsButKeepsPins() {
        var history = ClipboardHistory()
        for index in 0..<40 { history.add("clip \(index)", capacity: ClipboardHistory.proCapacity) }
        history.togglePin("clip 0")
        history.trim(to: ClipboardHistory.freeCapacity)
        XCTAssertEqual(history.entries.count, ClipboardHistory.freeCapacity + 1)
        XCTAssertTrue(history.entries.contains("clip 0"))
    }

    func testASavedHistoryJoinsWhatWasCopiedMeanwhile() {
        var saved = ClipboardHistory()
        for index in 0..<20 { saved.add("old \(index)", capacity: ClipboardHistory.proCapacity) }
        saved.togglePin("old 3")
        var history = ClipboardHistory()
        history.add("old 5")
        history.add("new")
        history.restore(saved, capacity: ClipboardHistory.proCapacity)
        XCTAssertEqual(history.entries.count, 21)
        XCTAssertEqual(Array(history.entries.prefix(3)), ["new", "old 5", "old 19"])
        XCTAssertTrue(history.isPinned("old 3"))
        // Into an empty history it is simply the saved one.
        var empty = ClipboardHistory()
        empty.restore(saved, capacity: ClipboardHistory.proCapacity)
        XCTAssertEqual(empty, saved)
    }

    func testHistoryRoundTripsThroughItsSavedForm() throws {
        var history = ClipboardHistory()
        history.add("a")
        history.add("b")
        history.togglePin("a")
        let restored = try JSONDecoder().decode(ClipboardHistory.self, from: JSONEncoder().encode(history))
        XCTAssertEqual(restored, history)
    }

    func testHashesAndJWT() {
        XCTAssertEqual(TextTransform.sha256.apply(to: "abc"),
                       "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        XCTAssertEqual(TextTransform.md5.apply(to: "abc"), "900150983cd24fb0d6963f7d28e17f72")
        // {"alg":"HS256","typ":"JWT"} . {"sub":"1234567890","name":"John Doe","iat":1516239022}
        let token = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c"
        let decoded = TextTransform.decodeJWT.apply(to: token)
        XCTAssertEqual(decoded?.contains("\"alg\" : \"HS256\""), true)
        XCTAssertEqual(decoded?.contains("\"name\" : \"John Doe\""), true)
        XCTAssertNil(TextTransform.decodeJWT.apply(to: "not.a.jwt"))
        XCTAssertNil(TextTransform.decodeJWT.apply(to: "only-one-part"))
    }

    // MARK: - Pro gate

    func testProGateRunsOrAsksAndNotifiesOnlyOnChange() {
        let gate = ProGate()
        var asked = 0, ran = 0, changes: [Bool] = []
        gate.requestUpgrade = { asked += 1 }
        gate.observe { changes.append($0) }
        gate.run { ran += 1 }
        XCTAssertEqual([asked, ran], [1, 0])      // closed until the licence resolves
        gate.set(allowed: true)
        gate.set(allowed: true)                   // no second notification
        gate.run { ran += 1 }
        XCTAssertEqual([asked, ran], [1, 1])
        gate.set(allowed: false)
        XCTAssertEqual(changes, [true, false])
    }

    // MARK: - Window snapping

    func testSnapRegionsTileTheUsableArea() {
        // A screen whose usable area starts above a 70 pt Dock.
        let visible = CGRect(x: 0, y: 70, width: 1600, height: 900)
        XCTAssertEqual(SnapRegion.leftHalf.frame(in: visible), CGRect(x: 0, y: 70, width: 800, height: 900))
        XCTAssertEqual(SnapRegion.rightHalf.frame(in: visible), CGRect(x: 800, y: 70, width: 800, height: 900))
        // AppKit's y goes up, so the TOP half is the one with the larger y.
        XCTAssertEqual(SnapRegion.topHalf.frame(in: visible), CGRect(x: 0, y: 520, width: 1600, height: 450))
        XCTAssertEqual(SnapRegion.bottomRight.frame(in: visible), CGRect(x: 800, y: 70, width: 800, height: 450))
        XCTAssertEqual(SnapRegion.maximize.frame(in: visible), visible)
        // The four quarters cover the area exactly, with no overlap.
        let quarters: [SnapRegion] = [.topLeft, .topRight, .bottomLeft, .bottomRight]
        XCTAssertEqual(quarters.map { $0.frame(in: visible) }.reduce(CGRect.null) { $0.union($1) }, visible)
    }

    func testCenterKeepsSizeAndNeverExceedsTheScreen() {
        let visible = CGRect(x: 0, y: 70, width: 1600, height: 900)
        XCTAssertEqual(SnapRegion.center.frame(in: visible, current: CGSize(width: 600, height: 400)),
                       CGRect(x: 500, y: 320, width: 600, height: 400))
        XCTAssertEqual(SnapRegion.center.frame(in: visible, current: CGSize(width: 5000, height: 5000)), visible)
    }

    func testAccessibilityOriginFlipsY() {
        // Primary screen 1000 pt tall; a window whose top edge is 30 pt below
        // the top of the screen has AX y == 30.
        let frame = CGRect(x: 100, y: 370, width: 800, height: 600)
        XCTAssertEqual(SnapRegion.accessibilityOrigin(of: frame, primaryScreenHeight: 1000), CGPoint(x: 100, y: 30))
        // A screen arranged to the left has negative x, which must pass through.
        XCTAssertEqual(SnapRegion.accessibilityOrigin(of: frame.offsetBy(dx: -2000, dy: 0), primaryScreenHeight: 1000).x, -1900)
    }

    // MARK: - Copy text from screen

    func testCaptureRectIsRelativeToItsDisplayWithYDown() {
        // A second display sitting to the right of, and higher than, the main one.
        let screen = CGRect(x: 1728, y: 200, width: 1920, height: 1080)
        let selection = CGRect(x: 1828, y: 1080, width: 300, height: 100)   // 100 pt below its top edge
        XCTAssertEqual(ScreenCapture.captureRect(selection: selection, screenFrame: screen),
                       CGRect(x: 100, y: 100, width: 300, height: 100))
    }

    func testRecognisedLinesAreJoinedWithoutBlanks() {
        XCTAssertEqual(ScreenTextTool.join(lines: ["  Total  ", "", " $42.00"]), "Total\n$42.00")
        XCTAssertEqual(ScreenTextTool.join(lines: []), "")
    }

    // MARK: - Shortcuts

    func testShortcutURLEncodesTheName() {
        XCTAssertEqual(ShortcutsTool.runURL(name: " Dark Mode & Focus ")?.absoluteString,
                       "shortcuts://run-shortcut?name=Dark%20Mode%20%26%20Focus")
        XCTAssertNil(ShortcutsTool.runURL(name: "   "))
    }

    func testShortcutNamesAreTrimmedAndNotRepeated() {
        XCTAssertEqual(ShortcutsTool.adding(" Dark Mode ", to: []), ["Dark Mode"])
        XCTAssertEqual(ShortcutsTool.adding("dark mode", to: ["Dark Mode"]), ["Dark Mode"])
        XCTAssertEqual(ShortcutsTool.adding("", to: ["Dark Mode"]), ["Dark Mode"])
    }

    // MARK: - Next meeting

    func testJoinLinkIsFoundInEventText() {
        let notes = "Agenda attached.\nJoin: https://us02web.zoom.us/j/123456789?pwd=abc. See you there"
        XCTAssertEqual(CalendarTool.joinURL(in: notes)?.host, "us02web.zoom.us")
        XCTAssertEqual(CalendarTool.joinURL(in: "https://meet.google.com/abc-defg-hij")?.path, "/abc-defg-hij")
        // An ordinary link is not a call.
        XCTAssertNil(CalendarTool.joinURL(in: "Slides: https://example.com/deck"))
    }

    func testMeetingCountdownText() {
        XCTAssertEqual(CalendarTool.relativeText(minutes: 0), "now")
        XCTAssertEqual(CalendarTool.relativeText(minutes: -5), "now")
        XCTAssertEqual(CalendarTool.relativeText(minutes: 12), "in 12 min")
        XCTAssertEqual(CalendarTool.relativeText(minutes: 125), "in 2 h 05 min")
    }

    func testNextMeetingNamesTheRightDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        calendar.locale = Locale(identifier: "en_US")
        func at(_ day: Int, _ hour: Int) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)))
        }
        let mondayEvening = try at(14, 22)
        XCTAssertEqual(CalendarTool.dayPrefix(for: try at(14, 23), now: mondayEvening, calendar: calendar), "")
        XCTAssertEqual(CalendarTool.dayPrefix(for: try at(15, 9), now: mondayEvening, calendar: calendar), "Tomorrow ")
        // 35 hours ahead is Wednesday, not tomorrow.
        XCTAssertEqual(CalendarTool.dayPrefix(for: try at(16, 9), now: mondayEvening, calendar: calendar), "Wed ")
    }

    // MARK: - Hide menu bar icons + sound

    func testHiderLengths() {
        XCTAssertEqual(MenuBarHiderTool.length(collapsed: false), MenuBarHiderTool.dividerLength)
        XCTAssertGreaterThan(MenuBarHiderTool.length(collapsed: true), 6000)   // wider than any display
    }

    func testThisMacReportsAudioDevices() {
        // Reads only — proves the HAL enumeration works here, nothing more.
        let devices = AudioDevices.all()
        XCTAssertFalse(devices.isEmpty)
        XCTAssertTrue(devices.contains { $0.hasOutput })
        XCTAssertNotNil(AudioDevices.defaultDevice(input: false))
    }
}
