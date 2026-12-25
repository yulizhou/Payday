import Foundation
import XCTest
import PaydayCore
@testable import Payday

private actor RequestLog {
    private(set) var paths: [String] = []
    func record(_ url: URL) { paths.append(url.path) }
}

final class HolidayStoreTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int = 1) -> Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day, hour: 10))!
    }

    // Synthetic dates include a change in the previous December to exercise year boundaries.
    private func notice(_ year: Int) throws -> Data {
        let days = ["01-01", "02-02", "02-03", "02-04", "02-05", "04-05", "05-01", "06-10",
                    "10-01", "10-02", "10-03", "10-09"].map { day -> [String: Any] in
            ["date": "\(year)-\(day)", "name": "测试", "isOffDay": day != "10-09"]
        } + [["date": "\(year - 1)-12-31", "name": "元旦", "isOffDay": true]]
        return try JSONSerialization.data(withJSONObject: ["year": year, "days": days])
    }

    private func fullCalendar(_ year: Int, published: Bool) throws -> Data {
        let calendar = Calendar(identifier: .gregorian)
        let start = date(year, 1)
        let days = calendar.range(of: .day, in: .year, for: start)!.map { index -> [String: Any] in
            let day = calendar.date(byAdding: .day, value: index - 1, to: start)!
            let parts = calendar.dateComponents([.month, .day], from: day)
            let key = year * 10000 + parts.month! * 100 + parts.day!
            var type = calendar.isDateInWeekend(day) ? 1 : 0
            if published, let special = MainlandHolidays.bundled.schedule(on: key) {
                type = special.isWorkday ? 4 : (parts.day! == 1 ? 2 : 3)
            }
            return ["date": String(format: "%04d-%02d-%02d", year, parts.month!, parts.day!),
                    "name": "测试（休）", "type": type]
        }
        return try JSONSerialization.data(withJSONObject: ["year": String(year), "data": days])
    }

    @MainActor
    func testOncePerLocalMonthIncludingConcurrentCallsAndRelaunch() async throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let log = RequestLog()
        let data = try ["2026.json": notice(2026), "2027.json": notice(2027)]
        let client = HolidayClient { url in
            await log.record(url)
            return data[url.lastPathComponent] ?? Data()
        }
        let nov = date(2026, 11, 30)
        let store = HolidayStore(defaults: defaults, client: client, now: nov)
        async let launch: Void = store.checkIfDue(now: nov)
        async let wake: Void = store.checkIfDue(now: nov)
        _ = await (launch, wake)
        let again = HolidayStore(defaults: defaults, client: client, now: nov)
        await again.checkIfDue(now: nov)
        let paths = await log.paths
        let expected = [2026, 2027].map { "/gh/NateScarlet/holiday-cn@master/\($0).json" }
        XCTAssertEqual(paths.sorted(), expected)
        XCTAssertEqual(again.downloaded(2026)?.updated, nov)
        XCTAssertNil(again.downloaded(2026)?.days[20251231])
        XCTAssertEqual(again.calendar.schedule(on: 20261231), .holiday("元旦"))
        let dec = date(2026, 12)
        await again.checkIfDue(now: dec)
        await again.checkIfDue(now: date(2026, 12, 31))
        let all = await log.paths
        XCTAssertEqual(all.sorted(), (expected + expected).sorted())
        XCTAssertEqual(again.downloaded(2027)?.updated, dec)
    }

    @MainActor
    func testRolloverTrimsPersistedYearsAndKeepsLastGoodDataOnFailure() async throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let log = RequestLog()
        let first = try notice(2026), second = try notice(2027)
        let pending = try fullCalendar(2028, published: false)
        let client = HolidayClient { url in
            await log.record(url)
            switch url.lastPathComponent {
            case "2026.json": return first
            case "2027.json": return second
            case "2028": return pending
            default: throw URLError(.notConnectedToInternet)
            }
        }
        let dec = date(2026, 12), jan = date(2027, 1)
        let store = HolidayStore(defaults: defaults, client: client, now: dec)
        await store.checkIfDue(now: dec)
        await store.checkIfDue(now: jan)
        XCTAssertEqual(store.calendar.years, 2027...2028)
        XCTAssertNil(store.calendar.schedule(on: 20260101))
        XCTAssertNil(store.downloaded(2026))
        XCTAssertNil(store.downloaded(2027)?.days[20261231])
        XCTAssertNil(store.downloaded(2028))
        XCTAssertFalse(store.calendar.includes(2028))
        let requests = await log.paths
        XCTAssertEqual(requests.dropFirst(2).sorted(), ["/api/holiday/allyear/2028",
            "/gh/NateScarlet/holiday-cn@master/2027.json", "/gh/NateScarlet/holiday-cn@master/2028.json"])
        let persisted = try XCTUnwrap(defaults.data(forKey: "mainlandHolidayCalendar"))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: persisted) as? [String: Any])
        let files = try XCTUnwrap(json["files"] as? [String: Any])
        XCTAssertEqual(Array(files.keys), ["2027"])
        let offline = HolidayClient { url in
            await log.record(url)
            throw URLError(.notConnectedToInternet)
        }
        let feb = date(2027, 2)
        let relaunched = HolidayStore(defaults: defaults, client: offline, now: feb)
        await relaunched.checkIfDue(now: feb)
        await relaunched.checkIfDue(now: date(2027, 2, 25))
        let paths = await log.paths
        XCTAssertEqual(paths.count, requests.count + 4)
        XCTAssertEqual(relaunched.downloaded(2027)?.updated, jan)
        XCTAssertEqual(relaunched.calendar.schedule(on: 20270202), .holiday("测试"))
        XCTAssertFalse(relaunched.checking)
    }

    @MainActor
    func testBackupAndUnpublishedYearRespectWeekendsAndBundledRules() async throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let otherYear = try notice(2025)
        let published = try fullCalendar(2026, published: true)
        let placeholder = try fullCalendar(2027, published: false)
        let client = HolidayClient { url in
            switch url.lastPathComponent {
            case "2026.json": return otherYear
            case "2027.json": return Data("invalid".utf8)
            case "2026": return published
            default: return placeholder
            }
        }
        let now = date(2026, 1)
        let store = HolidayStore(defaults: defaults, client: client, now: now)
        await store.checkIfDue(now: now)
        XCTAssertEqual(store.downloaded(2026)?.source, .ailcc)
        XCTAssertNil(store.downloaded(2027))
        XCTAssertEqual(store.calendar.schedule(on: 20260102), .holiday("测试"))
        XCTAssertEqual(store.calendar.schedule(on: 20260104), .makeup)
        XCTAssertEqual(store.calendar.schedule(on: 20270131), .makeup)
        XCTAssertNil(store.calendar.schedule(on: 20260110))
        var plan = PayPlan()
        plan.weekdays = PayPlan.singleWeekend
        XCTAssertTrue(WorkMonth(containing: now, holidays: store.calendar).isWorkday(10, for: plan))
    }

    @MainActor
    func testSavedPlanUsesAnnualScheduleAndKeepsManualOverrides() async throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = try notice(2026), second = try notice(2027)
        let client = HolidayClient { url in url.lastPathComponent == "2026.json" ? first : second }
        let now = date(2026, 12, 31)
        let store = PaydayStore(defaults: defaults, holidayClient: client, now: now)
        var plan = PayPlan()
        plan.monthly = 21750
        plan.fixedDays = nil
        store.save(plan)
        await store.holidays.checkIfDue(now: now)
        store.update(now: now)
        XCTAssertEqual(store.snapshot?.phase, .dayOff)
        XCTAssertEqual(store.snapshot?.divisor, 22)
        XCTAssertEqual(Display.menuTitle(store.snapshot, hidden: false), "")
        XCTAssertNil(store.holidays.calendar.schedule(on: 20260104)) // Removed from the synthetic notice.
        plan.exceptions[20261231] = true
        store.save(plan)
        let reopened = PaydayStore(defaults: defaults, holidayClient: client, now: now)
        XCTAssertEqual(reopened.snapshot?.phase, .working)
        XCTAssertEqual(reopened.snapshot?.divisor, 23)
        await reopened.holidays.checkIfDue(now: date(2027, 1))
        XCTAssertEqual(reopened.snapshot?.plan.exceptions, [20261231: true])
    }

    func testRecordedProviderResponses() throws {
        guard let root = ProcessInfo.processInfo.environment["PAYDAY_CALENDAR_FIXTURES"] else {
            throw XCTSkip("Set PAYDAY_CALENDAR_FIXTURES to check recorded provider responses.")
        }
        func decode(_ provider: HolidayYear.Source, _ year: Int) throws -> HolidayYear {
            let prefix = provider == .holidayCN ? "nateCDN" : "all"
            let data = try Data(contentsOf: URL(fileURLWithPath: "\(root)/\(prefix)-\(year).json"))
            return try HolidayYear(data: data, source: provider, year: year, updated: .now)
        }
        for year in 2026...2027 {
            for source in [HolidayYear.Source.holidayCN, .ailcc] {
                let file = try decode(source, year)
                XCTAssertEqual(file.days.count, year == 2026 ? 39 : 34)
                for m in 1...12 {
                    let month = WorkMonth(containing: date(year, m))
                    for day in month.days {
                        let key = month.key(day)
                        XCTAssertEqual(file.days[key]?.isWorkday, MainlandHolidays.bundled.schedule(on: key)?.isWorkday,
                                       "\(source) \(key)")
                    }
                }
            }
        }
        XCTAssertThrowsError(try decode(.ailcc, 2028))
    }
}
