/// Mainland China holiday and makeup dates. The key is the local Gregorian YYYYMMDD.
public struct MainlandHolidays: Equatable, Sendable {
    public static let bundled = MainlandHolidays(startYear: 2026)
    public let years: ClosedRange<Int>
    private let downloads: [Int: HolidayYear]

    public init(startYear: Int, downloads: [Int: HolidayYear] = [:]) {
        let range = startYear...(startYear + 1)
        years = range
        self.downloads = downloads.filter { range.contains($0.key) }
    }

    public enum Schedule: Codable, Equatable, Sendable {
        case holiday(String)
        case makeup

        public var isWorkday: Bool { self == .makeup }
    }

    public func includes(_ year: Int) -> Bool {
        years.contains(year) && (downloads[year] != nil || (2026...2027).contains(year))
    }

    public func schedule(on key: Int) -> Schedule? {
        let year = key / 10000
        guard years.contains(year) else { return nil }
        // A New Year announcement can also adjust the preceding December.
        if let adjustment = downloads[year + 1]?.days[key] { return adjustment }
        if let downloaded = downloads[year] { return downloaded.days[key] }
        return Self.builtIn(on: key)
    }

    private static func builtIn(on key: Int) -> Schedule? {
        // 国务院办公厅 2026 年、2027 年部分节假日安排，通知原文链接见 README。
        switch key {
        case 20260101...20260103, 20270101...20270103: .holiday("元旦")
        case 20260215...20260223, 20270205...20270213: .holiday("春节")
        case 20260404...20260406, 20270403...20270405: .holiday("清明节")
        case 20260501...20260505, 20270501...20270505: .holiday("劳动节")
        case 20260619...20260621, 20270609: .holiday("端午节")
        case 20260925...20260927, 20270915: .holiday("中秋节")
        case 20261001...20261007, 20271001...20271007: .holiday("国庆节")
        case 20260104, 20260214, 20260228, 20260509, 20260920, 20261010,
             20270131, 20270214, 20270508, 20270926, 20271009: .makeup
        default: nil
        }
    }
}
