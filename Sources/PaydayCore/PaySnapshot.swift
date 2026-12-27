import Foundation

public enum Phase: Sendable {
    case before, working, lunch, finished, dayOff
}

public struct PaySnapshot: Sendable {
    public let plan: PayPlan
    public let month: Int
    public let day: Int
    public let hour: Int
    public let weekday: Int
    public let dayKey: Int
    public let hasHolidayData: Bool
    public let dayCounts: WorkMonth.DayCounts
    public var scheduledDays: Int { dayCounts.workdays }
    public let phase: Phase
    public let elapsed: Int
    public let countdown: Int

    public var isWorkday: Bool { phase != .dayOff }
    public var divisor: Decimal { plan.fixedDays ?? Decimal(scheduledDays) }
    public var daily: Decimal { divisor > 0 ? plan.effectiveMonthly / divisor : 0 }
    public var hourly: Decimal { daily * 3600 / Decimal(plan.workSeconds) }
    public var perSecond: Decimal { daily / Decimal(plan.workSeconds) }
    public var progress: Double { Double(elapsed) / Double(plan.workSeconds) }
    public var earned: Decimal {
        // Never accumulate ticks or round the per-second rate. End exactly at today's cap.
        elapsed == plan.workSeconds ? daily : daily * Decimal(elapsed) / Decimal(plan.workSeconds)
    }

    public init(plan: PayPlan, now: Date, timeZone: TimeZone = .current, holidays: MainlandHolidays = .bundled) {
        precondition(plan.validationError == nil)
        self.plan = plan
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.day, .hour, .minute, .second], from: now)
        let schedule = WorkMonth(containing: now, timeZone: timeZone, holidays: holidays)
        month = schedule.month
        day = c.day!
        hour = c.hour!
        weekday = schedule.weekday(day)
        dayKey = schedule.key(day)
        hasHolidayData = holidays.includes(schedule.year)
        dayCounts = schedule.dayCounts(for: plan)
        let clock = hour * 3600 + c.minute! * 60 + c.second!
        let start = plan.start * 60, end = plan.end * 60
        if !schedule.isWorkday(day, for: plan) {
            phase = .dayOff
            elapsed = 0
            countdown = 0
        } else if clock < start {
            phase = .before
            elapsed = 0
            countdown = start - clock
        } else if clock >= end {
            phase = .finished
            elapsed = plan.workSeconds
            countdown = 0
        } else {
            let lunch = plan.lunchEnabled ? (plan.lunchStart * 60)..<(plan.lunchEnd * 60) : 0..<0
            elapsed = clock - start - min(max(clock - lunch.lowerBound, 0), lunch.count)
            let resting = lunch.contains(clock)
            phase = resting ? .lunch : .working
            countdown = (resting ? lunch.upperBound : end) - clock
        }
    }
}
