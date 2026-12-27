import Foundation

/// A local Gregorian month shared by the pay calculation and the calendar editor.
public struct WorkMonth: Sendable {
    public let year: Int
    public let month: Int
    public let days: Range<Int>
    public let mondayOffset: Int
    public let holidays: MainlandHolidays

    public init(containing date: Date, timeZone: TimeZone = .current, holidays: MainlandHolidays = .bundled) {
        self.holidays = holidays
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .weekday, .day], from: date)
        year = parts.year!
        month = parts.month!
        days = calendar.range(of: .day, in: .month, for: date)!
        mondayOffset = (parts.weekday! + 5 - (parts.day! - 1) % 7 + 7) % 7
    }

    public func key(_ day: Int) -> Int { (year * 100 + month) * 100 + day }

    public func weekday(_ day: Int) -> Int { (mondayOffset + day) % 7 + 1 }

    public func isWorkday(_ day: Int, for plan: PayPlan) -> Bool {
        plan.isWorkday(key: key(day), weekday: weekday(day), holidays: holidays)
    }

    public struct DayCounts: Sendable {
        public let total: Int
        public fileprivate(set) var regular = 0
        public fileprivate(set) var removed = 0
        public fileprivate(set) var added = 0
        public var workdays: Int { regular - removed + added }
    }

    public func dayCounts(for plan: PayPlan) -> DayCounts {
        var counts = DayCounts(total: days.count)
        for day in days {
            // Count only changes to the weekly schedule. A holiday on a day off costs no extra day.
            let working = isWorkday(day, for: plan)
            if plan.weekdays.contains(weekday(day)) {
                counts.regular += 1
                if !working { counts.removed += 1 }
            } else if working {
                counts.added += 1
            }
        }
        return counts
    }

    public func workdayCount(for plan: PayPlan) -> Int {
        dayCounts(for: plan).workdays
    }
}
