import AppKit
import XCTest
@testable import MaxCandela

/// Settings that never reach the disk: a suite of its own would leave a file in
/// ~/Library/Preferences for every run.
private final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]
    override func object(forKey key: String) -> Any? { values[key] }
    override func string(forKey key: String) -> String? { values[key] as? String }
    override func stringArray(forKey key: String) -> [String]? { values[key] as? [String] }
    override func data(forKey key: String) -> Data? { values[key] as? Data }
    override func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func set(_ value: Bool, forKey key: String) { values[key] = value }
    override func set(_ value: Double, forKey key: String) { values[key] = value }
}

final class CurrencyTests: XCTestCase {
    private let english = Locale(identifier: "en_US"), german = Locale(identifier: "de_DE")
    private let defaults = MemoryDefaults()

    override func setUp() { _ = NSApplication.shared }

    /// The ECB's file of December 24, 2026, shortened.
    private let file = Data("""
    <?xml version="1.0" encoding="UTF-8"?>
    <gesmes:Envelope xmlns:gesmes="http://www.gesmes.org/xml/2002-08-01" xmlns="http://www.ecb.int/vocabulary/2002-08-01/eurofxref">
    <gesmes:subject>Reference rates</gesmes:subject>
    <gesmes:Sender><gesmes:name>European Central Bank</gesmes:name></gesmes:Sender>
    <Cube><Cube time='2026-12-24'><Cube currency='USD' rate='1.0695'/><Cube currency='JPY' rate='173.21'/>
    <Cube currency='KRW' rate='1427.52'/><Cube currency='GBP' rate='0.83718'/></Cube></Cube>
    </gesmes:Envelope>
    """.utf8)

    // MARK: Rates

    func testReadsTheFile() throws {
        let rates = try XCTUnwrap(ExchangeRates(xml: file))
        XCTAssertEqual(rates.day, "2026-12-24")
        XCTAssertEqual(rates.dayText(locale: english), "Dec 24")
        XCTAssertEqual(rates.perEuro, ["EUR": 1, "USD": 1.0695, "JPY": 173.21, "KRW": 1427.52, "GBP": 0.83718])
    }

    func testRefusesAnythingElse() {
        for text in ["", "<html><body>Not found</body></html>", "<Cube><Cube time='2026-12-24'></Cube></Cube>",
                     "<Cube><Cube currency='USD' rate='1.07'/></Cube>",
                     "<Cube time='soon'><Cube currency='USD' rate='1.07'/></Cube>",
                     "<Cube time='2026-12-24'><Cube currency='USD' rate='-1'/></Cube>",
                     "<Cube time='2026-12-24'><Cube currency='USD' rate='1.07'/>"] {
            XCTAssertNil(ExchangeRates(xml: Data(text.utf8)), text)
        }
    }

    func testConverts() throws {
        let rates = try XCTUnwrap(ExchangeRates(xml: file))
        XCTAssertEqual(try XCTUnwrap(rates.convert(1, from: "EUR", to: "USD")), 1.0695, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(rates.convert(1, from: "USD", to: "KRW")), 1334.7546, accuracy: 1e-3)
        XCTAssertEqual(try XCTUnwrap(rates.convert(100, from: "JPY", to: "KRW")), 824.1556, accuracy: 1e-3)
        XCTAssertNil(rates.convert(1, from: "USD", to: "CHF"))
    }

    func testFigures() {
        for (value, text) in [(1334.7546, "1,334.75"), (1.0695, "1.0695"), (0.935, "0.935"), (12.5, "12.50"), (1, "1.00"),
                              (0.00074921, "0.0007492"), (0, "0.00"), (1_427_520, "1,427,520.00")] {
            XCTAssertEqual(ExchangeRates.figure(value, locale: english), text)
        }
        XCTAssertEqual(ExchangeRates.figure(1334.7546, locale: german), "1.334,75")
        XCTAssertEqual(ExchangeRates.amountText(10_000, locale: english), "10,000")
        XCTAssertEqual(ExchangeRates.amountText(49.9, locale: english), "49.90")
    }

    /// At most once an hour, and not at all once the day's rates are here.
    func testWhenToAskAgain() throws {
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-24T18:00:00Z"))
        XCTAssertTrue(ExchangeRates.isDue(day: nil, checkedAt: nil, now: now))
        XCTAssertFalse(ExchangeRates.isDue(day: "2026-12-24", checkedAt: now - 7200, now: now))
        XCTAssertTrue(ExchangeRates.isDue(day: "2026-12-23", checkedAt: now - 7200, now: now))
        XCTAssertFalse(ExchangeRates.isDue(day: "2026-12-23", checkedAt: now - 600, now: now))
        XCTAssertTrue(ExchangeRates.isDue(day: "2026-12-23", checkedAt: now + 9000, now: now), "the clock was set back")
        XCTAssertTrue(ExchangeRates.isDue(day: "2026-12-24", checkedAt: now, now: now + 6 * 3600), "past midnight in Frankfurt")
    }

    // MARK: Clipboard

    func testReadsAmounts() throws {
        for (text, amount, currency) in [
            ("49.99", 49.99, nil), ("$1,299.00", 1299, "USD"), ("1.299,00 €", 1299, "EUR"), ("₩1,500,000", 1_500_000, "KRW"),
            ("1500원", 1500, "KRW"), ("1,500", 1500, nil), ("1,5", 1.5, nil), ("1 299,50 €", 1299.5, "EUR"),
            ("CHF 1’299.50", 1299.5, "CHF"), ("US$ 5", 5, "USD"), ("$49.99 CAD", 49.99, "CAD"), ("  7 gbp\n", 7, "GBP"),
            ("¥980", 980, "JPY"), ("1,234,567.89", 1_234_567.89, nil),
        ] as [(String, Double, String?)] {
            let money = try XCTUnwrap(MoneyText.parse(text, current: "USD", locale: english), text)
            XCTAssertEqual(money.amount, amount, accuracy: 1e-9, text)
            XCTAssertEqual(money.currency, currency, text)
        }
        XCTAssertEqual(MoneyText.parse("1.500", current: "EUR", locale: german)?.amount, 1500)
        XCTAssertEqual(MoneyText.parse("1.500", current: "USD", locale: english)?.amount, 1.5)
        XCTAssertEqual(MoneyText.parse("$5", current: "AUD", locale: english)?.currency, "AUD")
        XCTAssertEqual(MoneyText.parse("¥5", current: "CNY", locale: english)?.currency, "CNY")
    }

    /// Better no answer than a wrong amount.
    func testRefusesWhatIsNotAnAmount() {
        for text in ["", "hello", "2026-12-24", "10:30", "010 1234 5678", "3 million", "3만원", "1.2.3", "12,34,5", "0", "-5",
                     "192.168.0.14", "5 USD to 10 EUR", String(repeating: "9", count: 60)] {
            XCTAssertNil(MoneyText.parse(text, current: "USD", locale: english), text)
        }
    }

    // MARK: Choices

    func testStartsWithTheMacsOwnCurrency() {
        XCTAssertEqual(CurrencyTool.defaultTargets(local: "KRW"), ["KRW", "EUR", "JPY"])
        XCTAssertEqual(CurrencyTool.defaultTargets(local: "JPY"), ["JPY", "EUR", "GBP"])
        for local in ["USD", "XXX", nil] { XCTAssertEqual(CurrencyTool.defaultTargets(local: local), ["EUR", "JPY", "GBP"]) }
    }

    func testTurnsThePairRound() {
        XCTAssertEqual(CurrencyTool.targets(["KRW", "EUR"], from: "USD", changedTo: "KRW"), ["USD", "EUR"])
        XCTAssertEqual(CurrencyTool.targets(["KRW", "USD"], from: "USD", changedTo: "KRW"), ["USD"])
        XCTAssertEqual(CurrencyTool.targets(["KRW"], from: "USD", changedTo: "GBP"), ["KRW"])
        XCTAssertEqual(CurrencyTool.targets(["KRW"], from: "USD", changedTo: "USD"), ["KRW"])
    }

    // MARK: Widget

    func testTheWidgetShowsWhatTheMenuShows() throws {
        let rates = try XCTUnwrap(ExchangeRates(xml: file))
        let data = CurrencyTool.widgetData(rates: rates, from: "USD", to: ["KRW", "USD", "CHF", "GBP"], amount: 100, locale: english)
        XCTAssertEqual(data, CurrencyWidgetData(amount: "100", from: "USD", rows: [
            .init(code: "KRW", name: "South Korean Won", figure: "133,475.46"),
            .init(code: "GBP", name: "British Pound", figure: "78.28"),
        ], day: "Dec 24"), "no row for the currency itself, or for one without a rate")
        XCTAssertNil(CurrencyTool.widgetData(rates: nil, from: "USD", to: ["KRW"], amount: 1).day, "“No rates yet”")

        let sample = CurrencyTool.widgetData(rates: rates, from: "USD", to: CurrencyTool.defaultTargets(local: "USD"),
                                             amount: 1, locale: english)
        XCTAssertEqual(sample, .sample, "the gallery's picture is the real thing")
    }

    func testTheWidgetIsOnlyFedNews() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let feed = WidgetFeed(folder: folder, hasExtension: false)
        defer { feed.shutdown() }
        feed.setCurrency(.sample)
        feed.setCurrency(.sample)
        XCTAssertEqual(feed.reloads[.currency], 1)
        XCTAssertEqual(WidgetShare.read(CurrencyWidgetData.self, kind: .currency, in: folder), .sample)
    }

    // MARK: Menu

    private func titles(_ tool: CurrencyTool) -> [String] {
        (tool.menuItem.submenu?.items ?? []).prefix { !$0.isSeparatorItem }.map(\.title)
    }

    private func click(_ tool: CurrencyTool, _ menu: String, _ row: String) throws {
        let menu = try XCTUnwrap(tool.menuItem.submenu?.items.first { $0.title.hasPrefix(menu) }?.submenu)
        let item = try XCTUnwrap(menu.items.first { $0.title.hasPrefix(row) }, row)
        menu.performActionForItem(at: menu.index(of: item))
    }

    /// Nothing is asked of the ECB until this very submenu is opened.
    func testAsksOnlyWhenItIsOpened() throws {
        var asked = 0
        let tool = CurrencyTool(defaults: defaults) { done in asked += 1; done(self.file) }
        tool.menuWillOpen()
        XCTAssertEqual(asked, 0)
        XCTAssertEqual(titles(tool), ["Getting the rates…"])
        let menu = try XCTUnwrap(tool.menuItem.submenu)
        tool.menuWillOpen(menu)
        XCTAssertEqual(asked, 1)
        XCTAssertFalse(titles(tool).contains("Getting the rates…"))
        tool.menuWillOpen(menu)
        XCTAssertEqual(asked, 1, "not again within the hour")
    }

    func testChoosingChangesTheRowsInPlace() throws {
        defaults.set(["KRW"], forKey: "com.maxcandela.currency.to")
        let tool = CurrencyTool(defaults: defaults) { $0(self.file) }
        defer { tool.shutdown() }
        let menu = try XCTUnwrap(tool.menuItem.submenu)
        tool.menuWillOpen(menu)
        func line(_ amount: Double, _ from: String, _ value: Double, _ to: String) -> String {
            "\(ExchangeRates.amountText(amount)) \(from) = \(ExchangeRates.figure(value)) \(to)"
        }
        XCTAssertEqual(titles(tool), [line(1, "USD", 1427.52 / 1.0695, "KRW")])
        try click(tool, "To", "JPY")
        try click(tool, "To", "CHF")
        try click(tool, "Amount", ExchangeRates.amountText(100))
        XCTAssertEqual(titles(tool), [line(100, "USD", 142_752 / 1.0695, "KRW"), line(100, "USD", 17_321 / 1.0695, "JPY"),
                                      "CHF — no rate"])
        try click(tool, "To", "CHF")
        try click(tool, "From", "KRW")
        XCTAssertEqual(titles(tool), [line(100, "KRW", 106.95 / 1427.52, "USD"), line(100, "KRW", 17_321 / 1427.52, "JPY")])

        XCTAssertNil(tool.statusText)
        var changes = 0
        tool.onStatusChange = { changes += 1 }
        let pin = try XCTUnwrap(menu.items.first { $0.title == "Show in Menu Bar" })
        menu.performActionForItem(at: menu.index(of: pin))
        XCTAssertEqual(tool.statusText, "KRW/USD \(ExchangeRates.figure(1.0695 / 1427.52))")
        XCTAssertEqual(pin.state, .on)
        menu.performActionForItem(at: menu.index(of: pin))
        XCTAssertNil(tool.statusText)
        XCTAssertEqual(changes, 2)

        // The choices and the rates are there again after a restart, offline.
        let next = CurrencyTool(defaults: defaults) { $0(nil) }
        XCTAssertEqual(titles(next), titles(tool))
    }

    /// The note's row becomes the first rate while the menu is on screen, and
    /// must not stay as grey as the note was.
    func testRatesThatArriveInAnOpenMenuAreNotGrey() throws {
        var answer: ((Data?) -> Void)?
        let tool = CurrencyTool(defaults: defaults) { answer = $0 }
        let menu = try XCTUnwrap(tool.menuItem.submenu)
        tool.menuWillOpen(menu)
        menu.update() // what AppKit does as the menu opens
        XCTAssertEqual(titles(tool), ["Getting the rates…"])
        XCTAssertFalse(menu.items[0].isEnabled)
        try XCTUnwrap(answer)(file)
        let rows = menu.items.prefix { !$0.isSeparatorItem }
        XCTAssertGreaterThan(rows.count, 1)
        for row in rows { XCTAssertTrue(row.isEnabled, row.title) }
    }

    func testOffline() throws {
        var answer: Data?
        let tool = CurrencyTool(defaults: defaults) { $0(answer) }
        let menu = try XCTUnwrap(tool.menuItem.submenu)
        tool.menuWillOpen(menu)
        XCTAssertEqual(titles(tool), ["Couldn’t reach the European Central Bank"])
        XCTAssertNil(menu.items[0].action, "a note, not a row to click")
        answer = file
        tool.menuWillOpen(menu)
        XCTAssertGreaterThan(titles(tool).count, 1, "tried again on the next opening")
    }

    /// The website has to appear without a menu over it.
    func testOnlyTheSourceClosesTheMenu() throws {
        let tool = CurrencyTool(defaults: defaults) { $0(self.file) }
        let menu = try XCTUnwrap(tool.menuItem.submenu)
        tool.menuWillOpen(menu)
        let closing = menu.items.filter { $0.action != nil && $0.submenu == nil && !$0.staysOpen }
        XCTAssertEqual(closing.map(\.title), ["Based on ECB Rates of \(ExchangeRates(day: "2026-12-24", perEuro: [:]).dayText())"])
        for item in menu.items where !item.isSeparatorItem { XCTAssertNotNil(item.image, item.title) }
    }
}
