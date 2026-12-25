import Foundation

/// One day's euro reference rates from the European Central Bank: how much of
/// each currency one euro buys. Pure, unit-tested.
///
/// The ECB publishes them at about 16:00 CET every working day, free and with
/// no key, and lets anyone reproduce them if the figures are right, the ECB is
/// named and a change to them is stated. A rate between two other currencies
/// is worked out here, hence "Based on" in the menu's last row.
struct ExchangeRates: Codable, Equatable {
    /// The day they are for, as the ECB writes it: "2026-12-24".
    var day: String
    var perEuro: [String: Double]

    static let url = URL(string: "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml")!
    static let page = URL(string: "https://www.ecb.europa.eu/stats/policy_and_exchange_rates/euro_reference_exchange_rates/html/index.en.html")!

    /// What the ECB publishes (December 2026), and the euro.
    static let codes = [
        "AUD", "BRL", "CAD", "CHF", "CNY", "CZK", "DKK", "EUR", "GBP", "HKD",
        "HUF", "IDR", "ILS", "INR", "ISK", "JPY", "KRW", "MXN", "MYR", "NOK",
        "NZD", "PHP", "PLN", "RON", "SEK", "SGD", "THB", "TRY", "USD", "ZAR",
    ]

    init(day: String, perEuro: [String: Double]) {
        self.day = day
        self.perEuro = perEuro
    }

    /// nil for anything that isn't the ECB's file: an error page, half a file.
    init?(xml: Data) {
        let reader = Reader()
        let parser = XMLParser(data: xml)
        parser.delegate = reader
        guard parser.parse(), let day = reader.day, Self.date(of: day) != nil, !reader.rates.isEmpty else { return nil }
        self.day = day
        perEuro = reader.rates.merging(["EUR": 1]) { _, euro in euro }
    }

    /// `<Cube time='2026-12-24'><Cube currency='USD' rate='1.0695'/>…`
    private final class Reader: NSObject, XMLParserDelegate {
        var day: String?
        var rates: [String: Double] = [:]

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String] = [:]) {
            guard name == "Cube" else { return }
            if let time = attributes["time"] { day = time }
            if let code = attributes["currency"], let rate = attributes["rate"].flatMap(Double.init),
               rate.isFinite, rate > 0 {
                rates[code] = rate
            }
        }
    }

    func convert(_ amount: Double, from: String, to: String) -> Double? {
        guard let from = perEuro[from], let to = perEuro[to] else { return nil }
        return amount / from * to
    }

    // MARK: - Days

    private static func dayFormatter(_ zone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }

    private static let utc = TimeZone(identifier: "UTC")!

    static func date(of day: String) -> Date? { dayFormatter(utc).date(from: day) }

    /// "Dec 24", the ECB's day wherever the Mac is.
    func dayText(locale: Locale = .current) -> String {
        guard let date = Self.date(of: day) else { return day }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = Self.utc
        formatter.setLocalizedDateFormatFromTemplate("MMMd")
        return formatter.string(from: date)
    }

    /// Whether to ask the ECB again: never for a day we already have, and at
    /// most once an hour while the next one is awaited (or it is a weekend).
    static func isDue(day: String?, checkedAt: Date?, now: Date) -> Bool {
        guard let day, let checkedAt, checkedAt <= now else { return true }
        let frankfurt = TimeZone(identifier: "Europe/Berlin") ?? utc
        return day != dayFormatter(frankfurt).string(from: now) && now.timeIntervalSince(checkedAt) >= 3600
    }

    // MARK: - Figures

    /// Two decimals for money, four for a rate near 1 ("1.0695"), and enough
    /// for four digits that count when it is tiny ("0.0007492").
    static func figure(_ value: Double, locale: Locale = .current) -> String {
        let size = abs(value)
        var decimals = 2
        if size > 0, size < 10 { decimals = 4 }
        if size > 0, size < 0.1 { decimals = min(10, Int((-log10(size)).rounded(.up)) + 3) }
        return number(value, decimals: 2...decimals, locale: locale)
    }

    /// An amount as it was chosen: "1", "10,000", "49.99".
    static func amountText(_ value: Double, locale: Locale = .current) -> String {
        number(value, decimals: (value == value.rounded() ? 0 : 2)...4, locale: locale)
    }

    private static func number(_ value: Double, decimals: ClosedRange<Int>, locale: Locale) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = decimals.lowerBound
        formatter.maximumFractionDigits = decimals.upperBound
        return formatter.string(from: value as NSNumber) ?? "\(value)"
    }
}

/// A sum of money someone copied: "$1,299.00", "1.299,00 €", "₩1,500,000",
/// "49.99". Pure, unit-tested.
enum MoneyText {
    private static let symbols: [String: String] = [
        "€": "EUR", "£": "GBP", "₩": "KRW", "￦": "KRW", "원": "KRW", "円": "JPY", "元": "CNY",
        "₹": "INR", "₺": "TRY", "฿": "THB", "₱": "PHP", "₪": "ILS", "zł": "PLN", "Kč": "CZK",
        "US$": "USD", "A$": "AUD", "C$": "CAD", "HK$": "HKD", "NZ$": "NZD", "S$": "SGD", "R$": "BRL",
    ]
    private static let dollars: Set<String> = ["USD", "AUD", "CAD", "HKD", "NZD", "SGD", "MXN"]

    /// The amount, and the currency if the text names one. nil if there is
    /// anything else in it: better no answer than 3 for "3 million". `current`
    /// settles which dollar "$" is, and whether "¥" is yen or yuan.
    static func parse(_ text: String, current: String, locale: Locale = .current) -> (amount: Double, currency: String?)? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count <= 40,
              let range = text.range(of: #"\d(?:[\d.,'’\s]*\d)?"#, options: .regularExpression),
              let amount = amount(String(text[range]), locale: locale) else { return nil }
        var currency: String?
        let rest = text.replacingCharacters(in: range, with: " ").split(whereSeparator: \.isWhitespace).map(String.init)
        for word in rest {
            if ExchangeRates.codes.contains(word.uppercased()) {
                currency = word.uppercased() // "$49.99 CAD": the code knows better
            } else if let code = symbols[word] {
                currency = currency ?? code
            } else if word == "$" {
                currency = currency ?? (dollars.contains(current) ? current : "USD")
            } else if word == "¥" || word == "￥" {
                currency = currency ?? (current == "CNY" ? "CNY" : "JPY")
            } else {
                return nil
            }
        }
        return (amount, currency)
    }

    /// "1,299.00" and "1.299,00" are the same number. With both marks the last
    /// one is the decimal; a single "1,500" is read the way the Mac writes
    /// numbers; anything not grouped in threes ("010 1234 5678") is no amount.
    private static func amount(_ text: String, locale: Locale) -> Double? {
        let text = String(text.map { $0.isWhitespace || $0 == "’" ? "'" : $0 })
        let marks = text.filter { !$0.isNumber }
        var decimal: Character?
        if let last = marks.last, last != "'" {
            let after = text.distance(from: text.lastIndex(of: last)!, to: text.endIndex) - 1
            if marks.filter({ $0 == last }).count == 1 {
                let alone = marks.count == 1
                if !alone || after != 3 || String(last) == (locale.decimalSeparator ?? ".") { decimal = last }
            }
        }
        let halves = decimal.map { text.split(separator: $0, omittingEmptySubsequences: false) } ?? [Substring(text)]
        guard let whole = halves.first, halves.count <= 2 else { return nil }
        let groups = whole.split(omittingEmptySubsequences: false, whereSeparator: { !$0.isNumber })
        guard Set(whole.filter { !$0.isNumber }).count <= 1,
              groups.count == 1 || ((1...3).contains(groups[0].count) && groups.dropFirst().allSatisfy { $0.count == 3 })
        else { return nil }
        let digits = groups.joined() + (halves.count == 2 ? "." + halves[1] : "")
        guard let value = Double(digits), value.isFinite, value > 0, value < 1e13 else { return nil }
        return value
    }
}
