import XCTest
@testable import PaydayCore

final class PaydayTests: XCTestCase {
    let zone = TimeZone(identifier: "Asia/Shanghai")!
    var standard: PayPlan {
        var plan = PayPlan()
        plan.monthly = 23_000 // 23 scheduled days in December 2026.
        return plan
    }

    // December 25, 2026 is a Friday.
    func at(_ clock: String, day: String = "2026-12-25", plan: PayPlan? = nil) -> PaySnapshot {
        let date = ISO8601DateFormatter().date(from: "\(day)T\(clock)+08:00")!
        return PaySnapshot(plan: plan ?? standard, now: date, timeZone: zone)
    }

    func testDefaultRatesAndSingleSecond() {
        let opening = at("09:00:00")
        XCTAssertNil(opening.plan.fixedDays)
        XCTAssertEqual(opening.divisor, 23)
        XCTAssertEqual(opening.daily, 1000)
        XCTAssertEqual(opening.hourly, 125)
        XCTAssertEqual(opening.earned, 0)
        XCTAssertEqual(opening.phase, .working)
        XCTAssertEqual(opening.perSecond, Decimal(1000) / 28800)
        XCTAssertEqual(at("09:00:01").earned, opening.perSecond)
        XCTAssertEqual(at("09:00:02").elapsed, 2)
    }

    func testMonthlyRatesAndEarnings() {
        var plan = standard
        plan.monthly = 21_750
        plan.fixedDays = 21.75
        let snapshot = at("10:00:00", plan: plan)
        XCTAssertEqual(snapshot.daily, 1000)
        XCTAssertEqual(snapshot.hourly, 125)
        XCTAssertEqual(snapshot.perSecond, Decimal(1000) / 28800)
        XCTAssertEqual(snapshot.earned, 125)
        XCTAssertEqual(at("19:00:00", plan: plan).earned, 1000)

        plan.fixedDays = nil
        XCTAssertEqual(at("10:00:00", plan: plan).daily, Decimal(21_750) / 23)
    }

    func testMonthlyValidation() {
        var plan = standard
        for amount in [Decimal(0), -1, 100_000_000] {
            plan.monthly = amount
            XCTAssertEqual(plan.validationError, "月薪应大于 0，且小于 1 亿元。")
        }
        for amount: Decimal in [0.01, 99_999_999.99, 30_000] {
            plan.monthly = amount
            XCTAssertNil(plan.validationError)
        }
    }

    func testLegacyPlanWithOnlyMonthly() throws {
        let legacy = """
        {"monthly":21750,"fixedDays":21.75,"weekdays":[2,3,4,5,6],"start":540,"end":1080,
         "lunchEnabled":true,"lunchStart":720,"lunchEnd":780,"exceptions":{"20261225":false}}
        """
        let plan = try JSONDecoder().decode(PayPlan.self, from: Data(legacy.utf8))
        var expected = standard
        expected.monthly = 21_750
        expected.fixedDays = 21.75
        expected.exceptions[20261225] = false
        XCTAssertEqual(plan, expected)
    }

    func testLegacyTakeHomeBecomesTheOnlyMonthlyAmount() throws {
        let legacy = """
        {"monthly":30000,"actualMonthly":18500.25,"weekdays":[2,3,4,5,6,7],"fixedDays":25,
         "start":570,"end":1140,"lunchEnabled":false,"lunchStart":735,"lunchEnd":825,
         "exceptions":{"20261226":false}}
        """
        var plan = try JSONDecoder().decode(PayPlan.self, from: Data(legacy.utf8))
        XCTAssertEqual(plan.monthly, 18_500.25)
        XCTAssertEqual(plan.weekdays, PayPlan.singleWeekend)
        XCTAssertEqual(plan.fixedDays, 25)
        XCTAssertEqual(plan.exceptions, [20261226: false])
        XCTAssertEqual(plan.workSeconds, 570 * 60)
        XCTAssertEqual(at("19:00:00", plan: plan).earned, 740.01)

        plan.monthly = 25_000
        let data = try JSONEncoder().encode(plan)
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNil(fields["actualMonthly"])
        XCTAssertEqual(fields["monthly"] as? Int, 25_000)
        XCTAssertEqual(try JSONDecoder().decode(PayPlan.self, from: data), plan)
        XCTAssertEqual(at("19:00:00", plan: plan).earned, 1000)
    }

    func testLunchFreezesPayAndChangesCountdown() {
        XCTAssertEqual(at("11:59:59").elapsed, 10799)
        XCTAssertEqual(at("12:00:00").phase, .lunch)
        XCTAssertEqual(at("12:30:00").countdown, 1800)
        XCTAssertEqual(at("12:59:59").earned, 375)
        XCTAssertEqual(at("13:00:00").phase, .working)
        XCTAssertEqual(at("13:00:00").earned, 375)
        XCTAssertEqual(at("13:00:01").elapsed, 10801)
        XCTAssertEqual(at("14:00:00").progress, 0.5)
        XCTAssertEqual(at("14:00:00").countdown, 14400)
    }

    func testDayCapAndNextMidnight() {
        XCTAssertEqual(at("08:59:59").phase, .before)
        XCTAssertEqual(at("08:59:59").countdown, 1)
        XCTAssertEqual(at("17:59:59").countdown, 1)
        XCTAssertEqual(at("18:00:00").phase, .finished)
        XCTAssertEqual(at("18:00:00").earned, 1000)
        XCTAssertEqual(at("23:59:59").earned, 1000)
        XCTAssertEqual(at("00:00:00", day: "2026-12-26").earned, 0)
        XCTAssertEqual(at("13:00:00", day: "2026-12-26").phase, .dayOff)
        XCTAssertEqual(at("00:00:00", day: "2027-01-01").earned, 0)
    }

    func testCustomShiftNoBreak() {
        var plan = standard
        plan.monthly = 21_750
        plan.fixedDays = 25
        plan.start = 7 * 60 + 15
        plan.end = 13 * 60 + 15
        plan.lunchEnabled = false
        let snapshot = at("12:15:00", plan: plan)
        XCTAssertEqual(snapshot.hourly, 145)
        XCTAssertEqual(snapshot.earned, 725)
        XCTAssertEqual(snapshot.phase, .working)
        XCTAssertEqual(snapshot.countdown, 3600)
    }

    func testCustomLunchAndPartialHours() {
        var plan = standard
        plan.start = 570
        plan.end = 1140
        plan.lunchStart = 735
        plan.lunchEnd = 825
        XCTAssertEqual(at("13:30:00", plan: plan).elapsed, 9900)
        XCTAssertEqual(at("13:45:01", plan: plan).elapsed, 9901)
        XCTAssertEqual(at("19:00:00", plan: plan).earned, 1000)
    }

    func testNewYearHolidaysOverlapWeekendsAndIncludeMakeupDays() {
        let january = at("10:00:00", day: "2026-01-01")
        XCTAssertEqual(january.phase, .dayOff)
        XCTAssertEqual(january.dayCounts.total, 31)
        XCTAssertEqual(january.dayCounts.regular, 22)
        XCTAssertEqual(january.dayCounts.removed, 2) // Jan 3 was already a Saturday.
        XCTAssertEqual(january.dayCounts.added, 1) // Sunday Jan 4 is a workday.
        XCTAssertEqual(january.scheduledDays, 21)
        XCTAssertEqual(january.divisor, 21)
        XCTAssertEqual(january.daily, Decimal(23_000) / 21)

        var plan = standard
        plan.weekdays = PayPlan.singleWeekend
        let single = at("10:00:00", day: "2026-01-04", plan: plan)
        XCTAssertEqual(single.dayCounts.removed, 3)
        XCTAssertEqual(single.divisor, 25)
        plan.exceptions[20260104] = false
        plan.exceptions[20260101] = true
        let adjusted = at("10:00:00", day: "2026-01-01", plan: plan)
        XCTAssertEqual(adjusted.dayCounts.removed, 2)
        XCTAssertEqual(adjusted.dayCounts.added, 0)
        XCTAssertEqual(adjusted.divisor, 25)
        XCTAssertEqual(adjusted.phase, .working)
    }

    func testActualDaysAndExceptions() {
        var plan = standard
        XCTAssertEqual(at("10:00:00", plan: plan).scheduledDays, 23)
        let leapMonth = at("10:00:00", day: "2024-02-29", plan: plan)
        XCTAssertFalse(leapMonth.hasHolidayData)
        XCTAssertEqual(leapMonth.dayCounts.total, 29)
        XCTAssertEqual(leapMonth.scheduledDays, 21)
        plan.exceptions[20261225] = false
        let off = at("21:00:00", plan: plan)
        XCTAssertEqual(off.phase, .dayOff)
        XCTAssertEqual(off.divisor, 22)
        XCTAssertEqual(off.earned, 0)
        plan.exceptions[20261226] = true
        let extra = at("21:00:00", day: "2026-12-26", plan: plan)
        XCTAssertEqual(extra.phase, .finished)
        XCTAssertEqual(extra.divisor, 23)
        XCTAssertEqual(extra.earned, 1000)
        XCTAssertEqual(at("12:00:00", day: "2027-01-25", plan: plan).phase, .lunch)
    }

    func testWeekdaySelectionAndZeroScheduledDays() {
        var plan = standard
        plan.weekdays = [1]
        XCTAssertEqual(at("11:00:00", plan: plan).scheduledDays, 4)
        for date in [6, 13, 20, 27] { plan.exceptions[20261200 + date] = false }
        let empty = at("12:00:00", plan: plan)
        XCTAssertEqual(empty.divisor, 0)
        XCTAssertEqual(empty.daily, 0)
        XCTAssertEqual(empty.perSecond, 0)
    }

    func testWorkweekRatesAndCustomDays() throws {
        var plan = standard
        plan.monthly = 26100
        plan.fixedDays = plan.suggestedDays
        XCTAssertEqual(at("10:00:00", plan: plan).daily, 1200)
        plan.weekdays = PayPlan.singleWeekend
        let saturday = at("10:00:00", day: "2026-12-26", plan: plan)
        XCTAssertEqual(saturday.divisor, 26.1)
        XCTAssertEqual(saturday.daily, 1000)
        XCTAssertEqual(saturday.hourly, 125)
        XCTAssertEqual(saturday.perSecond, Decimal(1000) / 28800)
        XCTAssertEqual(saturday.earned, 125)
        XCTAssertEqual(at("10:00:00", day: "2026-12-27", plan: plan).phase, .dayOff)
        plan.fixedDays = 25
        let decoded = try JSONDecoder().decode(PayPlan.self, from: JSONEncoder().encode(plan))
        XCTAssertEqual(decoded.fixedDays, 25)
        XCTAssertEqual(at("10:00:00", plan: decoded).daily, 1044)
        plan.weekdays = PayPlan.doubleWeekend
        XCTAssertEqual(plan.fixedDays, 21.75)
        plan.weekdays.remove(6)
        XCTAssertEqual(plan.fixedDays, 17.4)
        plan.fixedDays = nil
        plan.weekdays = PayPlan.singleWeekend
        XCTAssertNil(plan.fixedDays)
        XCTAssertEqual(at("10:00:00", plan: plan).divisor, 27)
    }

    func testMainlandHolidaysMakeupAndManualPriority() {
        var plan = standard
        for day in ["2026-02-23", "2026-10-01", "2027-01-01", "2027-02-05", "2027-06-09", "2027-09-15"] {
            XCTAssertEqual(at("10:00:00", day: day, plan: plan).phase, .dayOff, day)
        }
        for day in ["2026-01-04", "2026-02-14", "2026-02-28", "2026-05-09", "2026-09-20",
                    "2026-10-10", "2027-01-31", "2027-02-14", "2027-05-08", "2027-09-26", "2027-10-09"] {
            XCTAssertEqual(at("10:00:00", day: day, plan: plan).phase, .working, day)
        }
        plan.weekdays = PayPlan.singleWeekend
        XCTAssertEqual(at("10:00:00", day: "2027-02-06", plan: plan).phase, .dayOff)
        plan.weekdays = PayPlan.doubleWeekend
        XCTAssertEqual(at("10:00:00", day: "2027-02-15", plan: plan).divisor, 15)
        plan.exceptions[20270214] = false
        XCTAssertEqual(at("10:00:00", day: "2027-02-14", plan: plan).divisor, 14)
        XCTAssertEqual(at("10:00:00", day: "2027-02-14", plan: plan).phase, .dayOff)
        plan.exceptions[20270205] = true
        XCTAssertEqual(at("10:00:00", day: "2027-02-05", plan: plan).phase, .working)
        XCTAssertEqual(at("10:00:00", day: "2027-02-05", plan: plan).divisor, 15)
        plan.exceptions[20270205] = nil
        XCTAssertEqual(at("10:00:00", day: "2027-02-05", plan: plan).phase, .dayOff)
    }

    func testCalendarAlignmentAndLocalMidnight() {
        let now = ISO8601DateFormatter().date(from: "2026-12-31T16:01:00Z")!
        let january = WorkMonth(containing: now, timeZone: zone)
        XCTAssertEqual(january.key(1), 20270101)
        XCTAssertEqual(january.mondayOffset, 4)
        XCTAssertEqual(january.weekday(31), 1)
        XCTAssertEqual(january.workdayCount(for: standard), 21)
        let december = WorkMonth(containing: now, timeZone: TimeZone(secondsFromGMT: 0)!)
        XCTAssertEqual(december.key(31), 20261231)
        XCTAssertEqual(december.weekday(31), 5)
    }

    func testInvalidPlans() {
        XCTAssertNotNil(PayPlan().validationError)
        for change: (inout PayPlan) -> Void in [
            { $0.start = $0.end }, { $0.start = -1 }, { $0.end = 1440 },
            { $0.lunchStart = 200 }, { $0.lunchEnd = 1280 }, { $0.lunchEnd = $0.lunchStart },
            { $0.lunchStart = $0.start; $0.lunchEnd = $0.end },
            { $0.weekdays = [] }, { $0.fixedDays = 0 }, { $0.fixedDays = 32 }
        ] {
            var plan = standard
            change(&plan)
            XCTAssertNotNil(plan.validationError)
        }
    }

    func testParsingAndPersistence() throws {
        XCTAssertEqual(PayPlan.parseNumber(" 21,750.00 "), 21750)
        XCTAssertEqual(PayPlan.parseNumber("２１．７５"), 21.75)
        for text in ["", "0.333", "2,00", "12a", "1e4", "-20", "20.50.5"] {
            XCTAssertNil(PayPlan.parseNumber(text))
        }
        var plan = standard
        plan.exceptions[20261225] = false
        let copy = try JSONDecoder().decode(PayPlan.self, from: JSONEncoder().encode(plan))
        XCTAssertEqual(plan, copy)
    }
}
