import AppKit
import SwiftUI
import XCTest
import PaydayCore
@testable import Payday

final class ClockOutTests: XCTestCase {
    private func at(_ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: day,
                                                                  hour: hour, minute: minute, second: second))!
    }

    @MainActor
    func testClockOutOncePerDayAcrossRelaunch() throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PaydayStore(defaults: defaults)
        var count = 0
        store.onClockOut = { count += 1 }
        var plan = PayPlan()
        plan.monthly = 23_000
        store.save(plan)
        store.update(now: at(24, 17, 59, 59))
        XCTAssertEqual(count, 0)
        store.update(now: at(24, 18, 0))
        XCTAssertEqual(count, 1)
        store.update(now: at(24, 18, 0, 1))
        store.update(now: at(24, 17, 59, 59))
        store.update(now: at(24, 18, 0, 2))
        XCTAssertEqual(count, 1)
        let next = PaydayStore(defaults: defaults)
        next.onClockOut = { count += 1 }
        next.update(now: at(24, 17, 59, 59))
        next.update(now: at(24, 18, 0))
        XCTAssertEqual(count, 1)
        next.update(now: at(25, 17, 59, 58))
        next.update(now: at(25, 18, 0, 1))
        XCTAssertEqual(count, 2)
        XCTAssertEqual(next.snapshot?.plan, plan)
        XCTAssertEqual(next.snapshot?.earned, 1000)
    }

    @MainActor
    func testSilentOnDaysOffLongSleepAndOptOut() throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PaydayStore(defaults: defaults)
        var plan = PayPlan()
        plan.monthly = 21750
        store.onClockOut = { XCTFail("Unexpected celebration") }
        store.save(plan)
        store.update(now: at(24, 17, 59, 59))
        store.update(now: at(24, 20, 0))
        store.update(now: at(26, 17, 59, 59))
        store.update(now: at(26, 18, 0))
        store.celebrateAtEnd = false
        store.update(now: at(25, 17, 59, 59))
        store.update(now: at(25, 18, 0))
        XCTAssertFalse(PaydayStore(defaults: defaults).celebrateAtEnd)
    }

    @MainActor
    func testCelebrationFrames() throws {
        let env = ProcessInfo.processInfo.environment
        guard let path = env["PAYDAY_PREVIEWS"] else { return }
        let dir = URL(fileURLWithPath: path, isDirectory: true)
        let movie = env["PAYDAY_MOVIE"] != nil
        let frames = dir.appendingPathComponent("frames")
        try FileManager.default.createDirectory(at: frames, withIntermediateDirectories: true)
        for i in (movie ? Array(0..<168) : [12, 34, 57, 112, 156]) {
            try autoreleasepool {
                let t = Double(i) / 24
                let burst = FireworkSky.Burst(point: CGPoint(x: 154, y: 62), start: 4.85,
                                              color: 0xFFCC84, paw: true)
                let card = ClockOutCard(time: t, bursts: t >= 4.85 ? [burst] : [],
                                        exitTime: t >= 6.08 ? t - 6.08 : nil, still: false)
                let renderer = ImageRenderer(content: card)
                renderer.scale = 2
                let image = try XCTUnwrap(renderer.cgImage)
                XCTAssertEqual(image.width, 864)
                XCTAssertEqual(image.height, 644)
                let png = try XCTUnwrap(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
                try png.write(to: frames.appendingPathComponent(String(format: "%03d.png", i)))
                if i == 57 { try png.write(to: dir.appendingPathComponent("celebration.png")) }
            }
        }
    }
}
