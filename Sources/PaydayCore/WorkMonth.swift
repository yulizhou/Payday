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

    public func workdayCount(for plan: PayPlan) -> Int {
        days.reduce(0) { $0 + (isWorkday($1, for: plan) ? 1 : 0) }
    }
}
