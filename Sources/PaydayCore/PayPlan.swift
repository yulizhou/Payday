import Foundation

/// Times are minutes from local midnight. Weekdays use Calendar's Sunday = 1 convention.
public struct PayPlan: Codable, Equatable, Sendable {
    public static let doubleWeekend: Set<Int> = [2, 3, 4, 5, 6]
    public static let singleWeekend: Set<Int> = [2, 3, 4, 5, 6, 7]

    public var monthly: Decimal = 0
    /// An explicit override. By default the local month's scheduled workdays determine the rates.
    public var fixedDays: Decimal?
    public var weekdays = doubleWeekend {
        didSet {
            if fixedDays != nil, oldValue.count != weekdays.count {
                fixedDays = suggestedDays
            }
        }
    }
    public var start = 9 * 60
    public var end = 18 * 60
    public var lunchEnabled = true
    public var lunchStart = 12 * 60
    public var lunchEnd = 13 * 60
    public var exceptions: [Int: Bool] = [:]

    public init() {}

    public init(from decoder: Decoder) throws {
        // Older plans used the take-home amount for all rates when it was set.
        // Only the single monthly amount is encoded on the next save.
        enum LegacyKeys: String, CodingKey { case actualMonthly }
        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        let values = try decoder.container(keyedBy: CodingKeys.self)
        monthly = try legacy.decodeIfPresent(Decimal.self, forKey: .actualMonthly)
            ?? values.decode(Decimal.self, forKey: .monthly)
        weekdays = try values.decode(Set<Int>.self, forKey: .weekdays)
        fixedDays = try values.decodeIfPresent(Decimal.self, forKey: .fixedDays)
        start = try values.decode(Int.self, forKey: .start)
        end = try values.decode(Int.self, forKey: .end)
        lunchEnabled = try values.decode(Bool.self, forKey: .lunchEnabled)
        lunchStart = try values.decode(Int.self, forKey: .lunchStart)
        lunchEnd = try values.decode(Int.self, forKey: .lunchEnd)
        exceptions = try values.decode([Int: Bool].self, forKey: .exceptions)
    }

    public var suggestedDays: Decimal {
        Decimal(weekdays.count) * 21.75 / 5
    }

    public func isWorkday(key: Int, weekday: Int, holidays: MainlandHolidays = .bundled) -> Bool {
        exceptions[key] ?? holidays.schedule(on: key)?.isWorkday ?? weekdays.contains(weekday)
    }

    public var validationError: String? {
        if !(monthly > 0 && monthly <= 99_999_999.99) { return "月薪应大于 0，且小于 1 亿元。" }
        if weekdays.isEmpty || !weekdays.isSubset(of: 1...7) { return "请至少选择一个工作日。" }
        if let days = fixedDays, !(days >= 1 && days <= 31) { return "折算天数应在 1 到 31 之间。" }
        if start < 0 || end >= 24 * 60 || start >= end { return "下班时间需要晚于上班时间，且在同一天。" }
        if lunchEnabled && !(start <= lunchStart && lunchStart < lunchEnd && lunchEnd <= end) {
            return "请把午休安排在工作时间内，结束时间要晚于开始时间。"
        }
        if workSeconds <= 0 { return "午休不能占满整个工作时段。" }
        return nil
    }

    public var workSeconds: Int {
        (end - start - (lunchEnabled ? lunchEnd - lunchStart : 0)) * 60
    }

    public static func parseNumber(_ input: String) -> Decimal? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? ""
        guard value.wholeMatch(of: #/(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+)(?:\.[0-9]{1,2})?/#) != nil else {
            return nil
        }
        return Decimal(string: value.replacingOccurrences(of: ",", with: ""), locale: Locale(identifier: "en_US_POSIX"))
    }
}
