import AppKit
import SwiftUI
import XCTest
import PaydayCore
@testable import Payday

final class SceneryTests: XCTestCase {
    private let zone = TimeZone(secondsFromGMT: 8 * 3600)!

    private func snapshot(_ month: Int, _ hour: Int, day: Int = 15, minute: Int = 28,
                          plan: PayPlan = PayPlan()) -> PaySnapshot {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let now = calendar.date(from: DateComponents(year: 2026, month: month, day: day,
                                                     hour: hour, minute: minute, second: 32))!
        var sample = plan
        sample.monthly = 21750
        return PaySnapshot(plan: sample, now: now, timeZone: zone)
    }

    func testSeasonAndTimeBoundaries() {
        let seasons: [Season] = [.winter, .winter, .spring, .spring, .spring, .summer,
                                 .summer, .summer, .autumn, .autumn, .autumn, .winter]
        let boundaries: [(Int, DayPeriod)] = [(0, .night), (5, .earlyMorning), (8, .morning),
                                                (11, .noon), (13, .afternoon), (17, .dusk), (19, .night)]
        for month in 1...12 {
            for hour in 0..<24 {
                for minute in [0, 59] {
                    let value = snapshot(month, hour, day: 1, minute: minute)
                    XCTAssertEqual(value.season, seasons[month - 1])
                    XCTAssertEqual(value.period, boundaries.last { $0.0 <= hour }?.1)
                }
            }
        }
    }

    func testSceneryIgnoresWorkPhase() {
        var plan = PayPlan()
        plan.start = 17 * 60
        plan.end = 23 * 60
        plan.lunchEnabled = false
        let night = snapshot(7, 21, plan: plan)
        XCTAssertEqual(night.period, .night)
        XCTAssertEqual(night.phase, .working)
        XCTAssertEqual(night.season, .summer)
        XCTAssertFalse(Display.menuTitle(night, hidden: false).isEmpty)
        plan.exceptions[night.dayKey] = false
        let off = snapshot(7, 21, plan: plan)
        XCTAssertEqual(off.phase, .dayOff)
        XCTAssertEqual(off.period, night.period)
        XCTAssertEqual(off.season, night.season)
        XCTAssertTrue(Display.menuTitle(off, hidden: false).isEmpty)
        plan.exceptions[night.dayKey] = true
        XCTAssertEqual(snapshot(7, 12, plan: plan).period, .noon)
        XCTAssertEqual(snapshot(7, 12, plan: plan).phase, .before)
    }

    func testTimeZoneMovesSeasonAndPeriodTogether() {
        var plan = PayPlan()
        plan.monthly = 21750
        let instant = ISO8601DateFormatter().date(from: "2026-11-30T16:00:00Z")!
        let utc = PaySnapshot(plan: plan, now: instant, timeZone: TimeZone(secondsFromGMT: 0)!)
        let local = PaySnapshot(plan: plan, now: instant, timeZone: zone)
        XCTAssertEqual(utc.season, .autumn)
        XCTAssertEqual(utc.period, .afternoon)
        XCTAssertEqual(local.season, .winter)
        XCTAssertEqual(local.period, .night)
    }

    @MainActor
    func testSeasonPreviews() throws {
        guard let output = ProcessInfo.processInfo.environment["PAYDAY_PREVIEWS"] else { return }
        let dir = URL(fileURLWithPath: output, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func hero(_ month: Int, _ hour: Int) -> some View {
            EarningsHero(snapshot: snapshot(month, hour), hidden: false, cheers: .constant(0),
                         togglePrivacy: {}, showMenu: { _ in })
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        func export(_ name: String, _ view: some View, width: Int, height: Int, scale: CGFloat) throws {
            let renderer = ImageRenderer(content: view)
            renderer.scale = scale
            let image = try XCTUnwrap(renderer.cgImage)
            XCTAssertEqual(image.width, width)
            XCTAssertEqual(image.height, height)
            let png = try XCTUnwrap(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: dir.appendingPathComponent(name + ".png"))
        }
        let all = VStack(spacing: 8) {
            ForEach([6, 10, 12, 15, 18, 21], id: \.self) { hour in
                HStack(spacing: 8) {
                    ForEach([4, 7, 10, 1], id: \.self) { month in hero(month, hour) }
                }
            }
        }
        try export("all-scenes", all, width: 1560, height: 1312, scale: 1)
        let seasons = VStack(spacing: 10) {
            HStack(spacing: 10) { hero(4, 10); hero(7, 12) }
            HStack(spacing: 10) { hero(10, 17); hero(1, 21) }
        }
        try export("seasons", seasons, width: 1556, height: 868, scale: 2)
    }
}
