import XCTest
@testable import MaxCandela

/// What the widgets share with the app (Sources/MaxCandela/WidgetShared) and
/// what the app hands them (WidgetFeed, AIUsageWidgetFeed). The widgets'
/// SwiftUI is in the Xcode-only extension and can't be compiled here; all it
/// does is lay these results out.
final class WidgetTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_766_000_000)
    private let english = Locale(identifier: "en_US")

    // MARK: Names, files, links

    func testKindsKeepTheirNames() {
        // WidgetKit remembers a placed widget by its kind: renaming one
        // orphans every copy of it on people's desktops.
        XCTAssertEqual(WidgetShare.Kind.allCases.map(\.rawValue), [
            "com.maxcandela.widget.ai-usage", "com.maxcandela.widget.system",
            "com.maxcandela.widget.world-clock", "com.maxcandela.widget.timer",
            "com.maxcandela.widget.switches", "com.maxcandela.widget.switch-icons",
            "com.maxcandela.widget.currency",
            "com.maxcandela.widget.fans", // repo builds only, as these tests are
        ])
        // Each widget has a file of its own, but the two Switches widgets,
        // which show the same switches.
        XCTAssertEqual(WidgetShare.Kind.switchIcons.fileName, "switches.json")
        XCTAssertEqual(Set(WidgetShare.Kind.allCases.map(\.fileName)).count, WidgetShare.Kind.allCases.count - 1)
        XCTAssertEqual(WidgetShare.link(for: .switchIcons).absoluteString, "maxcandela://widget/switch-icons")
        XCTAssertEqual(WidgetShare.Kind.aiUsage.fileName, "ai-usage.json")
        XCTAssertEqual(WidgetShare.Kind.worldClock.shortName, "world-clock")
    }

    func testTheGroupIsTheOneBothEntitlementsFilesName() throws {
        XCTAssertEqual(WidgetShare.storeGroup, "YU66583SCF.com.maxcandela.MaxCandela",
                       "team-prefixed: needs no registration")
        // The app and its extension must both be entitled to exactly the
        // group the code opens, or the widgets silently read nothing.
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources")
        for name in ["MaxCandela.entitlements", "MaxCandelaWidgets.entitlements"] {
            let data = try Data(contentsOf: resources.appendingPathComponent(name))
            let plist = try XCTUnwrap(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
            XCTAssertEqual(plist["com.apple.security.application-groups"] as? [String], [WidgetShare.storeGroup], name)
            XCTAssertEqual(plist["com.apple.security.app-sandbox"] as? Bool, true, name)
        }

        // The store build and its extension share the store's group; a test
        // copy and its extension share one of their own; nothing else moves.
        XCTAssertEqual(WidgetShare.group(forBundleID: "com.maxcandela.MaxCandela"), WidgetShare.storeGroup)
        XCTAssertEqual(WidgetShare.group(forBundleID: "com.maxcandela.MaxCandela.Widgets"), WidgetShare.storeGroup)
        XCTAssertEqual(WidgetShare.group(forBundleID: "com.maxcandela.MaxCandela.widgettest"),
                       "YU66583SCF.com.maxcandela.MaxCandela.widgettest")
        XCTAssertEqual(WidgetShare.group(forBundleID: "com.maxcandela.MaxCandela.widgettest.Widgets"),
                       "YU66583SCF.com.maxcandela.MaxCandela.widgettest")
        XCTAssertEqual(WidgetShare.group(forBundleID: nil), WidgetShare.storeGroup)
        XCTAssertEqual(WidgetShare.group(forBundleID: "com.apple.dt.xctest.tool"), WidgetShare.storeGroup)
        XCTAssertEqual(WidgetShare.group(forBundleID: "com.maxcandela.MaxCandelaX"), WidgetShare.storeGroup)
    }

    func testWidgetLinksOpenTheMenuAndNothingElse() throws {
        let link = WidgetShare.link(for: .timer)
        XCTAssertEqual(link.absoluteString, "maxcandela://widget/timer")
        XCTAssertTrue(WidgetShare.isWidgetLink(link))
        XCTAssertTrue(WidgetShare.isWidgetLink(try XCTUnwrap(URL(string: "MaxCandela://Widget/anything"))))
        XCTAssertFalse(WidgetShare.isWidgetLink(try XCTUnwrap(URL(string: "maxcandela://boost/on"))))
        XCTAssertFalse(WidgetShare.isWidgetLink(try XCTUnwrap(URL(string: "https://widget/timer"))))
        XCTAssertNil(BoostCommand(url: link), "a widget's link never touches the boost")
    }

    func testFilesRoundTrip() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("maxcandela-widgets-\(UUID().uuidString)/Widgets", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }

        XCTAssertNil(WidgetShare.read(TimerWidgetData.self, kind: .timer, in: folder), "no file yet")
        XCTAssertNil(WidgetShare.read(TimerWidgetData.self, kind: .timer, in: nil))

        let data = TimerWidgetData(timer: .init(endsAt: base.addingTimeInterval(600), duration: 600), focus: nil)
        let bytes = try XCTUnwrap(WidgetShare.encode(data))
        XCTAssertEqual(bytes, WidgetShare.encode(data), "equal values, equal bytes: that is how a change is told")
        XCTAssertTrue(WidgetShare.write(bytes, kind: .timer, in: folder), "the folder is made on the way")
        XCTAssertEqual(WidgetShare.read(TimerWidgetData.self, kind: .timer, in: folder), data)

        // Another widget's file, or a damaged one, reads as "nothing".
        XCTAssertNil(WidgetShare.read(AIUsageWidgetData.self, kind: .aiUsage, in: folder))
        try Data("not json".utf8).write(to: folder.appendingPathComponent(WidgetShare.Kind.timer.fileName))
        XCTAssertNil(WidgetShare.read(TimerWidgetData.self, kind: .timer, in: folder))

        let sample = AIUsageWidgetData.sample(now: base)
        XCTAssertTrue(WidgetShare.write(try XCTUnwrap(WidgetShare.encode(sample)), kind: .aiUsage, in: folder))
        XCTAssertEqual(WidgetShare.read(AIUsageWidgetData.self, kind: .aiUsage, in: folder), sample)
    }

    // MARK: Times

    func testMomentsAreClockTimes() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 14, minute: 5))!
        func moment(_ offset: TimeInterval) -> String {
            WidgetClock.moment(now.addingTimeInterval(offset), from: now, calendar: calendar, locale: english)
                .replacingOccurrences(of: "\u{202F}", with: " ")
        }
        XCTAssertEqual(moment(2 * 3600 + 25 * 60), "4:30 PM", "today: the time alone")
        XCTAssertEqual(moment(-65 * 60), "1:00 PM")
        XCTAssertEqual(moment(4 * 86_400), "Wed 2:05 PM", "this week: the day too")
        XCTAssertEqual(moment(20 * 86_400), "Jan 8", "further off: the date")

        XCTAssertEqual(WidgetClock.countdown(754), "12:34")
        XCTAssertEqual(WidgetClock.countdown(3900), "1:05:00")
        XCTAssertEqual(WidgetClock.countdown(-5), "0:00")
    }

    // MARK: Timer

    func testTimerRunsFinishesAndGoesIdle() {
        let end = base.addingTimeInterval(600)
        let data = TimerWidgetData(timer: .init(endsAt: end, duration: 600), focus: nil)
        XCTAssertEqual(data.state(at: base).timer, .running(endsAt: end, duration: 600))
        XCTAssertEqual(data.state(at: end.addingTimeInterval(-1)).timer, .running(endsAt: end, duration: 600))
        XCTAssertEqual(data.state(at: end).timer, .finished(at: end), "Time's up from the second it ends")
        XCTAssertEqual(data.state(at: end.addingTimeInterval(299)).timer, .finished(at: end))
        XCTAssertEqual(data.state(at: end.addingTimeInterval(300)).timer, .idle)
        XCTAssertTrue(data.state(at: end.addingTimeInterval(300)).isIdle)
        XCTAssertTrue(TimerWidgetData.idle.state(at: base).isIdle)

        XCTAssertEqual(data.changeDates(after: base), [end, end.addingTimeInterval(300)])
        XCTAssertEqual(data.changeDates(after: end), [end.addingTimeInterval(300)], "only what is still ahead")
        XCTAssertEqual(TimerWidgetData.idle.changeDates(after: base), [])
    }

    func testTheTimelineHasAPictureOnlyWhereThePictureChanges() {
        // Every picture costs the widget 50 to 120 ms, and a press waits
        // for all of them: with one per minute, Start and Cancel took five
        // seconds to show. The digits and the bars move by themselves.
        let start = Date(timeIntervalSinceReferenceDate: 600_000_000 + 40)
        let end = start.addingTimeInterval(3600)
        let data = TimerWidgetData(timer: .init(endsAt: end, duration: 3600), focus: nil)
        XCTAssertEqual(data.pictureDates(after: start).map { $0.timeIntervalSince(start) / 60 }, [60, 65],
                       "the end, and when \"Time's up\" goes away")
        XCTAssertEqual(data.pictureDates(after: end).map { $0.timeIntervalSince(end) }, [300], "nothing left to count")
        XCTAssertEqual(TimerWidgetData.idle.pictureDates(after: start), [])

        XCTAssertEqual(TimerWidgetData.elapsed(at: start, end: end, duration: 3600), 0, accuracy: 0.0001)
        XCTAssertEqual(TimerWidgetData.elapsed(at: start.addingTimeInterval(900), end: end, duration: 3600), 0.25, accuracy: 0.0001)
        XCTAssertEqual(TimerWidgetData.elapsed(at: end.addingTimeInterval(9), end: end, duration: 3600), 1)
        XCTAssertEqual(TimerWidgetData.elapsed(at: start, end: end, duration: 0), 1)

        // A focus session never stops by itself: the ends of this phase and
        // the next, and the widget is asked again after that.
        let session = FocusSession(preset: FocusPreset.all[0], now: 0) // 25 / 5
        let focus = TimerWidgetData(timer: nil, focus: widgetFocus(session, clockNow: 0))
        XCTAssertEqual(focus.pictureDates(after: base).map { $0.timeIntervalSince(base) / 60 }, [25, 30])

        // The longest of everything the widget can start, at once: five
        // pictures with the one for now.
        for cycle in FocusPreset.all {
            let both = TimerWidgetData(timer: .init(endsAt: base.addingTimeInterval(600 * 60), duration: 600 * 60),
                                       focus: widgetFocus(FocusSession(preset: cycle, now: 0), clockNow: 0))
            let pictures = both.pictureDates(after: base)
            XCTAssertLessThanOrEqual(pictures.count, 4)
            XCTAssertEqual(pictures, pictures.sorted())
            XCTAssertEqual(Set(pictures).count, pictures.count)
        }
        var paused = widgetFocus(FocusSession(preset: FocusPreset.all[0], now: 0), clockNow: 0)
        paused.endsAt = nil
        paused.pausedRemaining = 600
        XCTAssertEqual(TimerWidgetData(timer: nil, focus: paused).pictureDates(after: base), [], "nothing moves")
    }

    // MARK: Focus

    private func widgetFocus(_ session: FocusSession, clockNow: TimeInterval, speed: Double = 1) -> TimerWidgetData.Focus {
        TimerWidgetData.Focus(session, clockNow: clockNow, date: base, speed: speed)
    }

    func testFocusProjectionFollowsTheRealSession() {
        XCTAssertEqual(TimerWidgetData.Focus.sessionsPerLongBreak, FocusPreset.sessionsPerLongBreak)
        // The widget is told once, at the start. Every phase after that it
        // works out by itself, and must land where the real session does:
        // ten phases covers both long breaks' arithmetic.
        var session = FocusSession(preset: FocusPreset.all[0], now: 0)
        let given = widgetFocus(session, clockNow: 0)
        XCTAssertEqual(given.title, "Focus 1 of 4")
        XCTAssertEqual(given.endsAt, base.addingTimeInterval(1500))

        var clock: TimeInterval = 0
        var titles: [String] = []
        for _ in 0..<10 {
            clock = session.endsAt!
            session.advance(at: clock)
            let real = widgetFocus(session, clockNow: clock).shifted(by: clock)
            let projected = given.projected(at: base.addingTimeInterval(clock))
            XCTAssertEqual(projected, real, "at \(clock) s")
            XCTAssertEqual(projected.sessionInSet, session.sessionInSet)
            titles.append(projected.title)
        }
        XCTAssertEqual(titles, ["Break", "Focus 2 of 4", "Break", "Focus 3 of 4", "Break", "Focus 4 of 4",
                                "Long break", "Focus 1 of 4", "Break", "Focus 2 of 4"])

        // One second before a phase ends it is still that phase.
        XCTAssertEqual(given.projected(at: base.addingTimeInterval(1499)), given)
        // The moments the picture changes: the next eight phase ends.
        let changes = TimerWidgetData(timer: nil, focus: given).changeDates(after: base)
        XCTAssertEqual(changes.map { $0.timeIntervalSince(base) },
                       [1500, 1800, 3300, 3600, 5100, 5400, 6900, 7800])
    }

    func testPausedFocusStaysWhereItIs() {
        var session = FocusSession(preset: FocusPreset.all[0], now: 0)
        session.pause(at: 300)
        let paused = widgetFocus(session, clockNow: 300)
        XCTAssertTrue(paused.isPaused)
        XCTAssertNil(paused.endsAt)
        XCTAssertEqual(paused.pausedRemaining, 1200)
        XCTAssertEqual(paused.projected(at: base.addingTimeInterval(86_400)), paused)
        XCTAssertEqual(TimerWidgetData(timer: nil, focus: paused).changeDates(after: base), [],
                       "nothing changes by itself while paused")
    }

    func testFastDebugClockBecomesRealSeconds() {
        // MAXCANDELA_FAST_TIME=60: the session counts 25 minutes, the wall
        // clock 25 seconds. The widget counts down in real time.
        let session = FocusSession(preset: FocusPreset.all[0], now: 6000)
        let focus = widgetFocus(session, clockNow: 6000, speed: 60)
        XCTAssertEqual(focus.endsAt, base.addingTimeInterval(25))
        XCTAssertEqual(focus.workSeconds, 25)
        XCTAssertEqual(focus.breakSeconds, 5)
        XCTAssertEqual(focus.longBreakSeconds, 15)
    }

    func testOnlyNewsReachesTheWidget() {
        var session = FocusSession(preset: FocusPreset.all[0], now: 0)
        let given = widgetFocus(session, clockNow: 0)
        XCTAssertTrue(WidgetFeed.isNews(given, shown: nil, now: base), "a session started")
        XCTAssertTrue(WidgetFeed.isNews(nil, shown: given, now: base), "stopped")
        XCTAssertFalse(WidgetFeed.isNews(nil, shown: nil, now: base))

        // The phase turns over on schedule; the app notices on its next
        // tick, a second late. The widget's timeline already has it.
        session.advance(at: 1501)
        let onSchedule = widgetFocus(session, clockNow: 1501).shifted(by: 1501)
        XCTAssertFalse(WidgetFeed.isNews(onSchedule, shown: given, now: base.addingTimeInterval(1501)))

        // The Mac slept through the phase's end: the next phase starts on
        // waking, minutes after the widget expected it. That is news.
        var slept = FocusSession(preset: FocusPreset.all[0], now: 0)
        slept.advance(at: 2100)
        let late = widgetFocus(slept, clockNow: 2100).shifted(by: 2100)
        XCTAssertTrue(WidgetFeed.isNews(late, shown: given, now: base.addingTimeInterval(2100)))

        // So is anything the user does.
        var paused = FocusSession(preset: FocusPreset.all[0], now: 0)
        paused.pause(at: 60)
        XCTAssertTrue(WidgetFeed.isNews(widgetFocus(paused, clockNow: 60).shifted(by: 60), shown: given,
                                        now: base.addingTimeInterval(60)))
        var skipped = FocusSession(preset: FocusPreset.all[0], now: 0)
        skipped.skip(at: 60)
        XCTAssertTrue(WidgetFeed.isNews(widgetFocus(skipped, clockNow: 60).shifted(by: 60), shown: given,
                                        now: base.addingTimeInterval(60)))
    }

    // MARK: The app's feed

    /// Now, to the whole second: a date written to a file as seconds since
    /// 1970 and read back is only bit-for-bit the same when it has no
    /// fraction, and these tests compare what was read with what was given.
    private var wholeNow: Date { Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down)) }

    private func temporaryFolder() -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("maxcandela-feed-\(UUID().uuidString)/Widgets", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        return folder
    }

    func testFeedWithNowhereToWriteDoesNothing() {
        let feed = WidgetFeed(folder: nil, hasExtension: false)
        XCTAssertFalse(feed.isActive)
        feed.setTimer(.init(endsAt: base, duration: 60))
        feed.setCities([.init(name: "Seoul", zone: "Asia/Seoul")])
        feed.setAIUsage(.sample(now: base), urgent: true)
        feed.shutdown()
        XCTAssertNil(feed.savedAIUsage)
        XCTAssertEqual(feed.reloads, [:])
    }

    func testFeedWritesOnlyWhatChanged() {
        let folder = temporaryFolder()
        let feed = WidgetFeed(folder: folder, hasExtension: false)
        defer { feed.shutdown() }
        func timerFile() -> TimerWidgetData? { WidgetShare.read(TimerWidgetData.self, kind: .timer, in: folder) }
        XCTAssertEqual(timerFile(), .idle, "there from the start, so the widget never finds nothing")
        XCTAssertEqual(feed.reloads[.timer], 1)

        // A timer starts; starting the same one again changes nothing.
        let countdown = TimerWidgetData.Countdown(endsAt: wholeNow.addingTimeInterval(600), duration: 600)
        feed.setTimer(countdown)
        feed.setTimer(countdown)
        XCTAssertEqual(timerFile()?.timer, countdown)
        XCTAssertEqual(feed.reloads[.timer], 2)

        // A focus session beside it. Its phase turning over on schedule is
        // not written again: the widget worked that out by itself.
        let now = wholeNow
        let focus = TimerWidgetData.Focus(phase: .work, completedWork: 0, endsAt: now.addingTimeInterval(-1),
                                          pausedRemaining: nil, workSeconds: 1500, breakSeconds: 300, longBreakSeconds: 900)
        feed.setFocus(focus)
        XCTAssertEqual(timerFile()?.focus, focus)
        XCTAssertEqual(timerFile()?.timer, countdown, "the timer is still there")
        feed.setFocus(focus.projected(at: now))
        XCTAssertEqual(timerFile()?.focus, focus, "unchanged on disk")
        XCTAssertEqual(feed.reloads[.timer], 3)

        feed.setFocus(nil)
        feed.setTimer(nil)
        XCTAssertEqual(timerFile(), .idle)

        feed.setCities([.init(name: "Seoul", zone: "Asia/Seoul")])
        XCTAssertEqual(WidgetShare.read(WorldClockWidgetData.self, kind: .worldClock, in: folder)?.cities.map(\.name), ["Seoul"])
    }

    func testCountdownsDoNotOutliveTheApp() {
        let folder = temporaryFolder()
        let countdown = TimerWidgetData.Countdown(endsAt: wholeNow.addingTimeInterval(600), duration: 600)
        func timerFile() -> TimerWidgetData? { WidgetShare.read(TimerWidgetData.self, kind: .timer, in: folder) }

        // Quit: cleared on the way out.
        let first = WidgetFeed(folder: folder, hasExtension: false)
        first.setTimer(countdown)
        first.shutdown()
        XCTAssertEqual(timerFile(), .idle)

        // Crash: nothing clears it, so the next launch does.
        let crashed = WidgetFeed(folder: folder, hasExtension: false)
        crashed.setTimer(countdown)
        XCTAssertEqual(timerFile()?.timer, countdown)
        let next = WidgetFeed(folder: folder, hasExtension: false)
        defer { next.shutdown() }
        XCTAssertEqual(timerFile(), .idle)
        XCTAssertEqual(next.reloads[.timer], 1)
    }

    func testAIUsageReloadsAreRationed() {
        let folder = temporaryFolder()
        let feed = WidgetFeed(folder: folder, hasExtension: false)
        var data = AIUsageWidgetData.sample(now: base)

        feed.setAIUsage(data, urgent: false)
        XCTAssertEqual(feed.reloads[.aiUsage], 1, "the first figures go out at once")
        // A figure moved a minute later: saved, so the next picture has it,
        // but the widget isn't asked again yet.
        data.accounts[0].limits[0].used = 25
        feed.setAIUsage(data, urgent: false)
        XCTAssertEqual(feed.savedAIUsage, data)
        XCTAssertEqual(WidgetShare.read(AIUsageWidgetData.self, kind: .aiUsage, in: folder), data)
        XCTAssertEqual(feed.reloads[.aiUsage], 1)
        // The user unlinked an account: that can't wait.
        data.accounts.removeLast()
        feed.setAIUsage(data, urgent: true)
        XCTAssertEqual(feed.reloads[.aiUsage], 2)
        feed.shutdown()

        // The next launch finds the figures, and saying them again is no
        // news: no rewrite, no reload. They also survive the quit.
        let next = WidgetFeed(folder: folder, hasExtension: false)
        defer { next.shutdown() }
        XCTAssertEqual(next.savedAIUsage, data)
        next.setAIUsage(data, urgent: true)
        XCTAssertNil(next.reloads[.aiUsage])
    }

    // MARK: World Clock

    func testWorldClockDifferences() throws {
        let newYork = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let tokyo = try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))
        let mumbai = try XCTUnwrap(TimeZone(identifier: "Asia/Kolkata"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = newYork
        let evening = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 20, minute: 41)))

        XCTAssertEqual(WorldClockMath.difference(of: newYork, at: evening, local: newYork), "Same time")
        XCTAssertEqual(WorldClockMath.difference(of: tokyo, at: evening, local: newYork), "+14 h, tomorrow")
        XCTAssertEqual(WorldClockMath.difference(of: newYork, at: evening, local: tokyo), "−14 h, yesterday")
        XCTAssertEqual(WorldClockMath.difference(of: mumbai, at: evening, local: newYork), "+10:30, tomorrow")
        XCTAssertEqual(WorldClockMath.dayOffset(of: tokyo, at: evening, local: newYork), 1)
        XCTAssertEqual(WorldClockMath.time(in: tokyo, at: evening, locale: english)
            .replacingOccurrences(of: "\u{202F}", with: " "), "10:41 AM")
    }

    func testWorldClockHasAPictureForEveryMinute() {
        let now = Date(timeIntervalSinceReferenceDate: 600_000_000 + 42.5) // 42.5 s into a minute
        let dates = WorldClockMath.minuteDates(from: now, count: 4)
        XCTAssertEqual(dates.map { $0.timeIntervalSince(now) }, [0, 17.5, 77.5, 137.5])
        XCTAssertEqual(WorldClockMath.minuteDates(from: now, count: 0), [])
        XCTAssertEqual(WorldClockMath.minuteDates(from: now, count: 1), [now])
    }

    func testWorldClockFallbackIsTheToolsOwnDefault() {
        for city in WorldClockWidgetData.fallback.cities {
            XCTAssertTrue(WorldClockTool.cities.contains { $0.name == city.name && $0.zone == city.zone },
                          "\(city.name) is one of the tool's cities")
        }
        XCTAssertEqual(WorldClockWidgetData.fallback.cities.map(\.name), ["New York", "London", "Tokyo"])
    }

    // MARK: AI Usage

    private let documentedLimits = """
        {"rate_limits":{
        "five_hour":{"used_percentage":23.5,"resets_at":1738425600},
        "seven_day":{"used_percentage":41.2,"resets_at":1738857600},
        "spend_limit":{"used_percentage":62.8,"resets_at":1740787200,"used_usd":314.12,"limit_usd":500,"period":"monthly"}}}
        """

    func testClaudeCodeReportBecomesAnAccountWithItsLimits() throws {
        let now = Date(timeIntervalSince1970: 1_738_425_600 - 2 * 3600)
        let limits = try XCTUnwrap(ClaudePlanLimits(file: Data(documentedLimits.utf8)))
        let report = ClaudeCodeTally().report(now: now, limits: limits)
        XCTAssertEqual(report.planLimits, limits, "the report carries the limits themselves, not only text")
        XCTAssertNil(ClaudeCodeTally().report(now: now).planLimits)

        let account = AIUsageWidgetData.Account(provider: .claudeCode, report: report, error: nil,
                                                updatedAt: now, saved: nil)
        XCTAssertEqual(account.id, "claudeCode")
        XCTAssertEqual(account.name, "Claude Code")
        XCTAssertEqual(account.figure, "24%")
        XCTAssertEqual(account.rows.count, 4, "seven rows in the menu; the three limits are drawn, not kept as text")
        XCTAssertEqual(account.limits.map(\.name), ["5-hour", "Weekly", "Spend"])
        XCTAssertEqual(account.limits.map(\.percentText), ["24%", "41%", "63%"])
        XCTAssertEqual(account.limits[0].fraction, 0.235, accuracy: 0.0001)
        XCTAssertEqual(account.limits[2].detail, "$314.12 of $500.00")
        XCTAssertNil(account.limits[0].detail)

        // The picture follows each limit to its reset by itself.
        XCTAssertEqual(account.summary(at: now), "5-hour 24% · weekly 41% · spend 63%")
        let afterFiveHour = now.addingTimeInterval(3 * 3600)
        XCTAssertEqual(account.summary(at: afterFiveHour), "weekly 41% · spend 63%")
        XCTAssertFalse(account.limits[0].isRunning(at: afterFiveHour))
        XCTAssertEqual(account.summary(at: now.addingTimeInterval(60 * 86_400)), "limits reset, waiting for Claude Code")
        let data = AIUsageWidgetData(accounts: [account])
        XCTAssertEqual(data.changeDates(after: now).map(\.timeIntervalSince1970),
                       [1_738_425_600, 1_738_857_600, 1_740_787_200])
        XCTAssertEqual(data.changeDates(after: afterFiveHour).count, 2)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func reset(_ limit: AIUsageWidgetData.Limit, at date: Date) -> String {
            limit.resetText(at: date, calendar: calendar, locale: english).replacingOccurrences(of: "\u{202F}", with: " ")
        }
        XCTAssertEqual(reset(account.limits[0], at: now), "resets 4:00 PM")
        XCTAssertEqual(reset(account.limits[0], at: afterFiveHour), "reset 4:00 PM", "past tense once it has")
        XCTAssertEqual(reset(account.limits[1], at: now), "resets Thu 4:00 PM")
    }

    func testAccountsKeepTheirPlaceUntilTheyAreRead() {
        let report = AIUsageReport(headline: "$12.34 this month", menuBarFigure: "$12.34",
                                   rows: ["Today — $0.42", "This month — $12.34"])
        let read = AIUsageWidgetData.Account(provider: .openAI, report: report, error: nil, updatedAt: base, saved: nil)
        XCTAssertEqual(read.name, "OpenAI")
        XCTAssertEqual(read.headline, "$12.34 this month")
        XCTAssertEqual(read.limits, [])
        XCTAssertNil(read.problem)
        XCTAssertEqual(read.summary(at: base), "$12.34 this month")
        // Under the big figure, only what the figure doesn't already say.
        XCTAssertEqual(read.headlineAfterFigure, "this month")
        var plain = read
        plain.headline = "$12.34"
        XCTAssertNil(plain.headlineAfterFigure)
        plain.headline = "3 models loaded"
        XCTAssertEqual(plain.headlineAfterFigure, "3 models loaded")

        // A network hiccup: the figures stay, with the reason beside them.
        let hiccup = AIUsageWidgetData.Account(provider: .openAI, report: report,
                                               error: .unreachable(host: "api.openai.com"), updatedAt: base, saved: nil)
        XCTAssertEqual(hiccup.figure, "$12.34")
        XCTAssertEqual(hiccup.problem, "offline")

        // A rejected key: no figures (the tool has dropped them), only why.
        let rejected = AIUsageWidgetData.Account(provider: .openAI, report: nil, error: .keyRejected,
                                                 updatedAt: nil, saved: read)
        XCTAssertNil(rejected.figure)
        XCTAssertEqual(rejected.summary(at: base), "key rejected")

        // The app has just started and read nothing yet: what the widget
        // showed last stands. Another account's saved figures never do.
        XCTAssertEqual(AIUsageWidgetData.Account(provider: .openAI, report: nil, error: nil, updatedAt: nil, saved: read), read)
        let fresh = AIUsageWidgetData.Account(provider: .deepSeek, report: nil, error: nil, updatedAt: nil, saved: read)
        XCTAssertEqual(fresh.name, "DeepSeek")
        XCTAssertNil(fresh.figure)
        XCTAssertEqual(fresh.summary(at: base), "checking…")
    }

    func testRowsAreMadeFitForAPictureThatStaysUp() throws {
        typealias Account = AIUsageWidgetData.Account

        // A row is a label and a figure.
        XCTAssertEqual(AIUsageWidgetData.split("Today — $0.42").label, "Today")
        XCTAssertEqual(AIUsageWidgetData.split("Today — $0.42").value, "$0.42")
        XCTAssertEqual(AIUsageWidgetData.split("Plan limits").label, "Plan limits")
        XCTAssertNil(AIUsageWidgetData.split("Plan limits").value)

        // Beside the large figure, the row that only repeats it is left out.
        let spend = AIUsageReport(headline: "$12.34 this month", menuBarFigure: "$12.34",
                                  rows: ["Today — $0.42", "This month — $12.34"])
        let openAI = Account(provider: .openAI, report: spend, error: nil, updatedAt: base, saved: nil)
        XCTAssertEqual(openAI.rows, spend.rows)
        XCTAssertEqual(openAI.detailRows, ["Today — $0.42"])

        // A Claude plan's limit rows, as the menu words them, are not kept:
        // the widget draws the limits themselves, and "resets in 2 h" would
        // be wrong long before the picture is replaced. This is the real
        // report, so a reworded row fails here.
        let now = Date(timeIntervalSince1970: 1_738_425_600 - 2 * 3600)
        let limits = try XCTUnwrap(ClaudePlanLimits(file: Data(documentedLimits.utf8)))
        let tokens = ClaudeCodeTally().report(now: now).rows
        let report = ClaudeCodeTally().report(now: now, limits: limits)
        XCTAssertEqual(report.rows.count, tokens.count + 3, "three limit rows in the menu")
        let claude = Account(provider: .claudeCode, report: report, error: nil, updatedAt: now, saved: nil)
        XCTAssertEqual(claude.rows, tokens)
        XCTAssertEqual(claude.detailRows, tokens)
        XCTAssertEqual(claude.limits.count, 3)
        // Without limits nothing is taken out.
        XCTAssertEqual(Account.rows(of: ClaudeCodeTally().report(now: now)), tokens)

        // A time still to come, in every form the menu gives it, is dropped
        // from the end of a row; nothing else is touched.
        for ahead in [0, 240, 2 * 3600, 12 * 86_400] as [TimeInterval] {
            let until = AIFormat.until(base.addingTimeInterval(ahead), from: base)
            XCTAssertEqual(Account.withoutCountdown("Plan — $4.00 of $20.00 left, renews \(until)"),
                           "Plan — $4.00 of $20.00 left", until)
            XCTAssertEqual(Account.withoutCountdown("llama3.2 — 2 GB in memory, unloads \(until)"),
                           "llama3.2 — 2 GB in memory", until)
        }
        for row in tokens + ["Last 7 days — 61M in · 2.1M out", "Installed — 3 models, 12 GB", "Today — $0.42"] {
            XCTAssertEqual(Account.withoutCountdown(row), row)
        }
        let cloud = AIUsageReport(headline: "80% of session left", menuBarFigure: "80%",
                                  rows: ["Session — 80% left, resets in 2 h", "Week — 55% left, resets in 3 days"])
        XCTAssertEqual(Account.rows(of: cloud), ["Session — 80% left", "Week — 55% left"])
        // No more rows than the largest size has room for.
        let long = AIUsageReport(headline: "8 models loaded", menuBarFigure: "8",
                                 rows: (1...8).map { "model \($0) — 2 GB in memory" })
        XCTAssertEqual(Account.rows(of: long).count, Account.rowLimit)
    }

    func testTheSmallWidgetFeaturesThePlanLimits() {
        let sample = AIUsageWidgetData.sample(now: base)
        XCTAssertEqual(sample.featured?.id, "claudeCode")
        XCTAssertEqual(sample.featured?.runningLimits(at: base).count, 2, "the gallery's picture is never expired")
        XCTAssertEqual(sample.accounts.count, 3)

        let noLimits = AIUsageWidgetData(accounts: Array(sample.accounts.dropFirst()))
        XCTAssertEqual(noLimits.featured?.id, "openAI", "else the first account with a figure")
        let waiting = AIUsageWidgetData(accounts: [
            .init(id: "deepSeek", name: "DeepSeek", headline: nil, figure: nil, problem: nil, updatedAt: nil),
        ])
        XCTAssertEqual(waiting.featured?.id, "deepSeek", "else the first")
        XCTAssertNil(AIUsageWidgetData.empty.featured)
    }

    // MARK: Switches

    func testSwitchesKeepTheirNames() {
        // In the widget's file and in every press: a renamed one is a tile
        // that stops working between two builds.
        XCTAssertEqual(WidgetSwitch.allCases.map(\.rawValue),
                       ["boost", "keepAwake", "extraDim", "desktopIcons", "dimWindows", "extraDock"])
        for control in WidgetSwitch.allCases {
            XCTAssertFalse(control.title.isEmpty)
            XCTAssertLessThanOrEqual(control.title.count, 11, "\(control.title) has to fit a small tile")
        }
    }

    func testAPressIsReadBackExactlyOrNotAtAll() {
        let command = WidgetCommand(action: .setSwitch(.keepAwake, on: true), id: "4F1C2D3E-0000-4000-8000-123456789ABC")
        XCTAssertEqual(command.text, "keepAwake|on|4F1C2D3E-0000-4000-8000-123456789ABC")
        XCTAssertEqual(WidgetCommand(text: command.text), command)
        XCTAssertEqual(WidgetCommand(text: "boost|off|a1")?.action, .setSwitch(.boost, on: false))

        // Every action, there and back. These texts are in every press:
        // changing one breaks a widget against an app of another build.
        let actions: [(WidgetAction, String)] = [
            (.setSwitch(.extraDock, on: false), "extraDock|off"),
            (.startTimer(minutes: 15), "timer|start-15"), (.cancelTimer, "timer|cancel"),
            (.startFocus(cycle: 0), "focus|start-0"), (.pauseFocus, "focus|pause"), (.resumeFocus, "focus|resume"),
            (.skipFocus, "focus|skip"), (.stopFocus, "focus|stop"), (.refreshUsage, "usage|refresh"),
            (.setFans(percent: 0), "fans|set-0"), (.setFans(percent: 100), "fans|set-100"), (.refreshFans, "fans|refresh"),
        ]
        for (action, text) in actions {
            XCTAssertEqual(action.text, text)
            XCTAssertEqual(WidgetAction(text: text), action)
            XCTAssertEqual(WidgetCommand(text: text + "|a1"), WidgetCommand(action: action, id: "a1"))
        }

        // Any process can post under our name: only an exact command counts.
        for junk in ["", "keepAwake", "keepAwake|on", "keepAwake|on|", "keepAwake|yes|a1", "KeepAwake|on|a1",
                     "warmth|on|a1", "keepAwake|on|a1|extra", "keepAwake|on|a b", "keepAwake|on|a/../b",
                     "keepAwake|on|" + String(repeating: "a", count: 65),
                     "timer|start|a1", "timer|start-|a1", "timer|start-0|a1", "timer|start-601|a1",
                     "timer|start--5|a1", "timer|start-+5|a1", "timer|start-1e2|a1", "timer|start-0015|a1",
                     "timer|on|a1", "focus|start-10|a1", "focus|start|a1", "focus|cancel|a1", "usage|on|a1",
                     "fans|set-101|a1", "fans|set--1|a1", "fans|set-|a1", "fans|start-50|a1", "fans|on|a1",
                     "usage|refresh", "timer|cancel|"] {
            XCTAssertNil(WidgetCommand(text: junk), junk)
        }
        XCTAssertEqual(WidgetAction(text: "timer|start-600"), .startTimer(minutes: 600))

        // The app and its widgets agree on the name; a test copy has its own.
        XCTAssertEqual(WidgetCommand.notificationName(group: WidgetShare.storeGroup),
                       "com.maxcandela.MaxCandela.widget.press")
        let copy = WidgetShare.group(forBundleID: "com.maxcandela.MaxCandela.widgettest.Widgets")
        XCTAssertEqual(WidgetCommand.notificationName(group: copy),
                       "com.maxcandela.MaxCandela.widgettest.widget.press")
        XCTAssertEqual(WidgetCommand.notificationName(group: copy),
                       WidgetCommand.notificationName(
                        group: WidgetShare.group(forBundleID: "com.maxcandela.MaxCandela.widgettest")))
    }

    // MARK: Fans (repo builds only)

    func testTheFansWidgetSaysWhoRunsTheFans() {
        let now = Date(timeIntervalSince1970: 1_798_000_000)
        var data = FansWidgetData(control: .off, fans: [0, 0], cpu: 48, readAt: now)
        XCTAssertEqual(data.setting(at: now), 0)
        XCTAssertEqual(data.status(at: now), "macOS decides")

        data.control = .asking
        data.percent = 50
        XCTAssertEqual(data.setting(at: now), 50, "the button pressed stays lit while the password is typed")
        XCTAssertEqual(data.status(at: now), "Waiting for password")
        data.control = .on
        XCTAssertEqual(data.status(at: now), "At least 50%")
        data.percent = 100
        XCTAssertEqual(data.status(at: now), "At full speed")
        data.percent = 0
        XCTAssertEqual(data.status(at: now), "macOS decides", "allowed, but asking for nothing")
        data.extra = 20
        XCTAssertEqual(data.status(at: now), "Boost: macOS + 20%")
        XCTAssertEqual(data.setting(at: now), 0, "Auto stays lit: it is Auto and a bit")
        data.extra = 100
        XCTAssertEqual(data.status(at: now), "Boost: full speed")

        // An app that crashed handed the fans back without saying so.
        data.percent = 50
        let later = now.addingTimeInterval(FansWidgetData.currentFor + 1)
        XCTAssertNil(data.setting(at: later))
        XCTAssertEqual(data.status(at: later), "Not read lately")
        XCTAssertEqual(FansWidgetData.notRunning.setting(at: now), 0)
        XCTAssertEqual(FansWidgetData.notRunning.status(at: now), "MaxCandela isn't running")

        // Through the file and back.
        let saved = WidgetShare.encode(data).flatMap { WidgetShare.decode(FansWidgetData.self, from: $0) }
        XCTAssertEqual(saved, data)
        // Every button is a press the parser lets through.
        XCTAssertTrue(FanPresets.few.allSatisfy(FanPresets.all.contains))
        for percent in FanPresets.all {
            XCTAssertEqual(WidgetAction(text: WidgetAction.setFans(percent: percent).text), .setFans(percent: percent))
        }
        XCTAssertEqual(FanPresets.all.map(FansWidgetData.buttonTitle), ["Auto", "25%", "50%", "75%", "Max"])
    }

    func testTheLargeSystemWidgetListsWhatCanBeRead() {
        let now = Date(timeIntervalSince1970: 1_798_000_000)
        var figures = SystemWidgetFigures.sample(now: now)
        // No address until System ▸ Show Local IP is on.
        XCTAssertFalse(SystemWidgetSettings().showsLocalIP)
        XCTAssertEqual(figures.rows(at: now).map(\.name), ["Memory", "Disk", "Battery Health", "Uptime"])
        XCTAssertEqual(figures.rows(at: now)[2].value, "91%, 212 cycles")
        figures.localIP = "192.168.1.20"
        XCTAssertEqual(figures.rows(at: now).last?.name, "Local IP")
        // A Mac with no battery.
        figures.localIP = nil
        figures.batteryHealth = nil
        figures.batteryCycles = nil
        XCTAssertEqual(figures.rows(at: now).map(\.name), ["Memory", "Disk", "Uptime"])
        // The fans come first, but not when they were read long ago.
        figures.fans = .sample(now: now)
        XCTAssertEqual(figures.rows(at: now).prefix(2).map(\.name), ["CPU Temperature", "Fans"])
        figures.fans = .sample(now: now.addingTimeInterval(-3600))
        XCTAssertEqual(figures.rows(at: now).map(\.name), ["Memory", "Disk", "Uptime"])
    }

    func testTheWidgetOffersWhatTheMenusOffer() {
        XCTAssertEqual(WidgetPresets.timerMinutes, TimerTool.presets)
        XCTAssertEqual(WidgetPresets.focusCycles.map(\.work), FocusPreset.all.map(\.workMinutes))
        XCTAssertEqual(WidgetPresets.focusCycles.map(\.rest), FocusPreset.all.map(\.breakMinutes))
        XCTAssertEqual(WidgetPresets.quickTimerMinutes.count, 3, "the small size has room for three and a focus button")
        XCTAssertTrue(WidgetPresets.quickTimerMinutes.allSatisfy(WidgetPresets.timerMinutes.contains))
        // Whatever the widget can ask for, the parser lets through.
        for minutes in WidgetPresets.timerMinutes {
            XCTAssertEqual(WidgetAction(text: WidgetAction.startTimer(minutes: minutes).text), .startTimer(minutes: minutes))
        }
        for cycle in WidgetPresets.focusCycles.indices {
            XCTAssertEqual(WidgetAction(text: WidgetAction.startFocus(cycle: cycle).text), .startFocus(cycle: cycle))
        }
    }

    func testTimerAndFocusTakeTheWidgetsButtons() {
        let timer = TimerTool()
        XCTAssertFalse(timer.isRunning)
        timer.start(minutes: 0)
        XCTAssertFalse(timer.isRunning, "nothing to count")
        timer.start(minutes: 15)
        XCTAssertTrue(timer.isRunning)
        XCTAssertNotNil(timer.statusText)
        timer.cancelTimer()
        timer.cancelTimer()
        XCTAssertFalse(timer.isRunning)
        XCTAssertNil(timer.statusText)
        timer.shutdown()

        let focus = FocusTool()
        focus.start(cycle: 9)
        XCTAssertFalse(focus.isRunning, "not one of the three rhythms")
        focus.setPaused(true)
        focus.skipPhase()
        focus.stopSession()
        XCTAssertFalse(focus.isRunning, "nothing running: nothing to pause, skip or stop")
        focus.start(cycle: 0)
        XCTAssertTrue(focus.isRunning)
        XCTAssertFalse(focus.isPaused)
        // By name, so a press that arrives twice does one thing.
        focus.setPaused(true)
        focus.setPaused(true)
        XCTAssertTrue(focus.isPaused)
        focus.setPaused(false)
        focus.setPaused(false)
        XCTAssertFalse(focus.isPaused)
        XCTAssertEqual(focus.statusText?.hasPrefix("Focus"), true)
        focus.skipPhase()
        XCTAssertEqual(focus.statusText?.hasPrefix("Break"), true)
        focus.stopSession()
        XCTAssertFalse(focus.isRunning)
        focus.shutdown()
    }

    func testARefreshedCPUFigureStandsOnlyForTheNextPicture() {
        let now = base
        XCTAssertTrue(SystemWidgetMath.isLive(sampledAt: now, now: now))
        XCTAssertTrue(SystemWidgetMath.isLive(sampledAt: now.addingTimeInterval(-SystemWidgetMath.liveFor), now: now))
        XCTAssertFalse(SystemWidgetMath.isLive(sampledAt: now.addingTimeInterval(-SystemWidgetMath.liveFor - 1), now: now))
        XCTAssertFalse(SystemWidgetMath.isLive(sampledAt: now.addingTimeInterval(5), now: now), "the clock was set back")
        XCTAssertLessThan(SystemWidgetMath.liveFor, 15 * 60, "the next quarter-hourly look is an average again")
        XCTAssertFalse(SystemWidgetFigures.sample(now: now).cpuIsNow)
    }

    func testSwitchesAfterTheAppHasQuit() {
        var running = SwitchesWidgetData.sample
        running.received = ["a1"]
        running.answered = ["a1"]
        XCTAssertTrue(running.isRunning)
        XCTAssertEqual(running.tiles.map(\.control), WidgetSwitch.allCases)

        // The same tiles, nothing on, and a press starts the app.
        let quit = SwitchesWidgetData.notRunning(after: running)
        XCTAssertFalse(quit.isRunning)
        XCTAssertEqual(quit.items.map(\.id), running.items.map(\.id))
        XCTAssertTrue(quit.items.allSatisfy { !$0.isOn && !$0.locked && $0.note == nil })
        XCTAssertEqual(SwitchesWidgetData.notRunning(after: nil).tiles.map(\.control), WidgetSwitch.allCases)

        // An answer, or a new launch, is not a new picture; a switch is.
        var answered = running
        answered.received = ["a1", "a2"]
        answered.answered = ["a1", "a2"]
        answered.session = "another launch"
        XCTAssertEqual(answered.shown, running.shown)
        answered.items[2].isOn.toggle()
        XCTAssertNotEqual(answered.shown, running.shown)
        XCTAssertNotEqual(quit.shown, SwitchesWidgetData(session: "s", items: quit.items).shown)

        // A switch from a newer build is left out, not a reason to show nothing.
        var newer = running
        newer.items.append(.init(id: "somethingNew", isOn: true))
        XCTAssertEqual(newer.tiles.count, running.tiles.count)
        let read = WidgetShare.decode(SwitchesWidgetData.self, from: WidgetShare.encode(newer)!)
        XCTAssertEqual(read, newer)
    }

    func testExtraDimAsASwitch() {
        XCTAssertFalse(ExtraDimSwitch.isOn(1.0))
        XCTAssertTrue(ExtraDimSwitch.isOn(0.68))
        // On goes back to the level it was switched off at,
        XCTAssertEqual(ExtraDimSwitch.levelWhenOn(remembered: 0.68), 0.68)
        // and to half-way on a Mac that has never dimmed, or remembers "off".
        XCTAssertEqual(ExtraDimSwitch.levelWhenOn(remembered: nil), ExtraDimSwitch.firstLevel)
        XCTAssertEqual(ExtraDimSwitch.levelWhenOn(remembered: 1.0), ExtraDimSwitch.firstLevel)
        XCTAssertEqual(ExtraDimSwitch.levelWhenOn(remembered: 0), ExtraDimSwitch.firstLevel)
        XCTAssertTrue(ExtraDimSwitch.isOn(ExtraDimSwitch.firstLevel))
        XCTAssertGreaterThanOrEqual(ExtraDimSwitch.firstLevel, Double(GammaController.minimumDim))
    }

    func testTheSwitchesFileIsRedrawnOnlyWhenATileChanged() {
        let folder = temporaryFolder()
        let feed = WidgetFeed(folder: folder, hasExtension: false)
        func file() -> SwitchesWidgetData? { WidgetShare.read(SwitchesWidgetData.self, kind: .switches, in: folder) }
        XCTAssertNil(file(), "nothing until the app has wired its switches")

        var data = SwitchesWidgetData(session: "s1", items: [.init(id: "keepAwake", isOn: false)])
        feed.setSwitches(data)
        XCTAssertEqual(file(), data)
        XCTAssertEqual(feed.reloads[.switches], 1)

        // The answer to a press that changed nothing (a locked switch): the
        // widget has to be able to read it, and needs no new picture.
        data.answered = ["a1"]
        feed.setSwitches(data)
        XCTAssertEqual(file()?.answered, ["a1"])
        XCTAssertEqual(feed.reloads[.switches], 1)

        data.items[0].isOn = true
        data.answered = ["a1", "a2"]
        feed.setSwitches(data)
        feed.setSwitches(data)
        XCTAssertEqual(file(), data)
        XCTAssertEqual(feed.reloads[.switches], 2)
        XCTAssertEqual(WidgetShare.read(SwitchesWidgetData.self, kind: .switchIcons, in: folder), data,
                       "the icons-only widget reads the same file")

        // Quit: nothing is on any more, and the widget is told.
        feed.shutdown()
        XCTAssertEqual(file(), .notRunning(after: data))
        XCTAssertEqual(feed.reloads[.switches], 3)
        XCTAssertEqual(feed.reloads[.switchIcons], 3, "and is drawn again whenever Switches is")
    }

    /// Seen 2026-12-23: the Extra Dock's first-use note was up, and no
    /// press after it was heard, Boost off included.
    @MainActor
    func testAPressIsHeardWhileADialogIsUp() async {
        let board = WidgetSwitchBoard(feed: WidgetFeed(folder: temporaryFolder(), hasExtension: false))
        var awake = false, heardMeanwhile: Bool?
        let closed = expectation(description: "the dialog was closed")
        board.install([
            .init(id: .keepAwake, item: { .init(id: "keepAwake", isOn: awake) }, set: { on in
                awake = on
                return nil
            }),
            .init(id: .extraDock, item: { .init(id: "extraDock", isOn: true) }, set: { _ in
                {
                    // What a modal dialog does: runs the run loop until it is closed.
                    Task { @MainActor in await board.handle(.init(action: .setSwitch(.keepAwake, on: true), id: "b2")) }
                    let end = Date().addingTimeInterval(1)
                    while !awake, Date() < end { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.05)) }
                    heardMeanwhile = awake
                    closed.fulfill()
                }
            }),
        ])
        await board.handle(.init(action: .setSwitch(.extraDock, on: true), id: "b1"))
        await fulfillment(of: [closed], timeout: 5)
        XCTAssertEqual(heardMeanwhile, true)
        board.shutdown()
    }

    @MainActor
    func testAPressThrowsTheSwitchAndIsAnsweredBeforeAnyDialog() async {
        let folder = temporaryFolder()
        let feed = WidgetFeed(folder: folder, hasExtension: false)
        let board = WidgetSwitchBoard(feed: feed)
        func file() -> SwitchesWidgetData? { WidgetShare.read(SwitchesWidgetData.self, kind: .switches, in: folder) }

        var awake = false
        var events: [String] = []
        let countdown = TimerWidgetData.Countdown(endsAt: wholeNow.addingTimeInterval(900), duration: 900)
        func timerFile() -> TimerWidgetData? { WidgetShare.read(TimerWidgetData.self, kind: .timer, in: folder) }
        board.install([
            .init(id: .keepAwake, item: { .init(id: "keepAwake", isOn: awake) }, set: { on in
                awake = on
                events.append("set \(on)")
                return nil
            }),
            // A Pro switch without Pro: nothing changes, and it has an offer to show.
            .init(id: .extraDock, item: { .init(id: "extraDock", isOn: false, locked: true) }, set: { _ in
                events.append("refused")
                return { events.append("offer, with \(file()?.answered.last ?? "no answer") on file") }
            }),
        ]) { action in
            // Everything that is not a switch: here, the timer's buttons.
            // Heard before it is done, and the timer's own file is written
            // before the answer goes out.
            events.append("\(action.text), heard \(file()?.received.last ?? "nothing"), answered \(file()?.answered.last ?? "nothing")")
            if case .startTimer = action { feed.setTimer(countdown) }
            if action == .cancelTimer { feed.setTimer(nil) }
            return nil
        }
        let session = file()?.session
        XCTAssertNotNil(session, "up: the widget may ask")
        XCTAssertEqual(file()?.items.map(\.isOn), [false, false])
        XCTAssertEqual(file()?.answered, [])

        await board.handle(.init(action: .setSwitch(.keepAwake, on: true), id: "a1"))
        XCTAssertTrue(awake)
        XCTAssertEqual(file()?.items.first?.isOn, true)
        XCTAssertEqual(file()?.received, ["a1"])
        XCTAssertEqual(file()?.answered, ["a1"])
        XCTAssertEqual(file()?.session, session)

        // The answer is on file by the time the offer goes up.
        await board.handle(.init(action: .setSwitch(.extraDock, on: true), id: "a2"))
        try? await Task.sleep(nanoseconds: 100_000_000) // the offer goes up from the run loop
        XCTAssertEqual(events, ["set true", "refused", "offer, with a2 on file"])
        XCTAssertEqual(file()?.items.map(\.isOn), [true, false])

        // A switch this Mac doesn't have is answered too, or the widget waits.
        await board.handle(.init(action: .setSwitch(.dimWindows, on: true), id: "a3"))
        XCTAssertEqual(file()?.answered, ["a1", "a2", "a3"])
        XCTAssertEqual(feed.reloads[.switches], 2, "one picture for the board coming up, one for Keep Awake")

        // A button of another widget: the same press, the same answer.
        events = []
        await board.handle(.init(action: .startTimer(minutes: 15), id: "t1"))
        XCTAssertEqual(events, ["timer|start-15, heard t1, answered a3"])
        XCTAssertEqual(timerFile()?.timer, countdown, "written before the answer")
        XCTAssertEqual(file()?.answered.last, "t1")
        await board.handle(.init(action: .cancelTimer, id: "t2"))
        XCTAssertEqual(timerFile(), .idle)
        XCTAssertEqual(file()?.answered.last, "t2")
        XCTAssertEqual(feed.reloads[.switches], 2, "no tile changed: the Switches widget is left alone")

        // Clicks in quick succession are in the air together: each finds
        // its own id on file, whichever the app finished last. With one id
        // kept, two of three waited out the whole time allowed, and the
        // system holds the widget's picture back that long.
        async let one: Void = board.handle(.init(action: .startTimer(minutes: 5), id: "q1"))
        async let two: Void = board.handle(.init(action: .startTimer(minutes: 5), id: "q2"))
        async let three: Void = board.handle(.init(action: .cancelTimer, id: "q3"))
        _ = await (one, two, three)
        for id in ["q1", "q2", "q3"] {
            XCTAssertEqual(file()?.received.contains(id), true, id)
            XCTAssertEqual(file()?.answered.contains(id), true, id)
        }
        // Only the last few are kept.
        var ids: [String] = []
        for n in 0..<40 { ids = SwitchesWidgetData.noting("p\(n)", in: ids) }
        XCTAssertEqual(ids.count, SwitchesWidgetData.remembered)
        XCTAssertEqual(ids.last, "p39")
        XCTAssertEqual(SwitchesWidgetData.noting("p39", in: ids), ids, "an id is listed once")

        // Thrown from the menu: written once it has settled.
        awake = false
        board.noteChange()
        board.noteChange()
        XCTAssertEqual(file()?.items.first?.isOn, true, "not yet")
        try? await Task.sleep(nanoseconds: UInt64((WidgetSwitchBoard.settle + 0.4) * 1_000_000_000))
        XCTAssertEqual(file()?.items.first?.isOn, false)
        XCTAssertEqual(feed.reloads[.switches], 3)

        board.shutdown()
        feed.shutdown()
        XCTAssertEqual(file()?.isRunning, false)
    }

    // MARK: System

    func testCPUIsAveragedSinceTheLastLook() {
        typealias Mark = SystemWidgetMath.Mark
        let now = Mark(busy: 1_500, idle: 9_500, at: base)
        let quarterHourAgo = Mark(busy: 1_000, idle: 8_000, at: base.addingTimeInterval(-900))
        XCTAssertEqual(SystemWidgetMath.average(from: quarterHourAgo, to: now) ?? -1, 0.25, accuracy: 0.0001)

        XCTAssertNil(SystemWidgetMath.average(from: nil, to: now), "the first look has nothing to average from")
        XCTAssertNil(SystemWidgetMath.average(from: Mark(busy: 1_400, idle: 9_400, at: base.addingTimeInterval(-5)), to: now),
                     "seconds apart is a glance, not an average")
        XCTAssertNil(SystemWidgetMath.average(from: Mark(busy: 10, idle: 80, at: base.addingTimeInterval(-7 * 3600)), to: now),
                     "seven hours ago says nothing about now")
        XCTAssertNil(SystemWidgetMath.average(from: Mark(busy: 90_000, idle: 900_000, at: base.addingTimeInterval(-900)), to: now),
                     "the counters went down: the Mac restarted in between")
        XCTAssertNil(SystemWidgetMath.average(from: Mark(busy: 1_500, idle: 9_500, at: base.addingTimeInterval(-900)), to: now),
                     "no ticks passed")
    }

    func testSystemFigures() {
        var figures = SystemWidgetFigures.sample(now: base)
        XCTAssertEqual(figures.diskFreeText, "212 GB")
        XCTAssertEqual(figures.diskUsed ?? -1, 1 - 212.0 / 494.0, accuracy: 0.0001)
        figures.diskFree = 4_260_000_000
        XCTAssertEqual(figures.diskFreeText, "4.3 GB", "one decimal when little is left")
        figures.diskTotal = nil
        XCTAssertNil(figures.diskUsed)

        XCTAssertEqual(SystemWidgetFigures.percent(0.614), "61%")
        XCTAssertEqual(SystemWidgetFigures.percent(1.7), "100%")
        XCTAssertEqual(SystemWidgetFigures.percent(nil), "–")
    }
}

private extension TimerWidgetData.Focus {
    /// The same session with its end `seconds` later. `init(_:clockNow:date:)`
    /// pins "now" to the test's base date, so a session read at clock time T
    /// comes out as if T were the base; this moves it back to where it is.
    func shifted(by seconds: TimeInterval) -> Self {
        var copy = self
        copy.endsAt = endsAt?.addingTimeInterval(seconds)
        return copy
    }
}
