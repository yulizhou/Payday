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

    @MainActor
    func testCelebrationBuddiesHaveNoPixelSeams() throws {
        for scale in [1.0, 2.0] {
            let s = Int(scale)
            let corgi = ImageRenderer(content: FireworkSky(time: 2.375, bursts: [], exitTime: nil, still: false, buddy: .corgi))
            corgi.scale = scale
            let corgiRep = NSBitmapImageRep(cgImage: try XCTUnwrap(corgi.cgImage))
            // Resting corgi sits at (137, 83) in 2x grid -> (274, 166) pt, 3 pt per sprite pixel.
            try assertPixelColors(corgiRep, xRange: (334 * s)..<(349 * s), yRange: (193 * s)..<(199 * s), allowed: [0xFFFCED])
            try assertPixelColors(corgiRep, xRange: (322 * s)..<(334 * s), yRange: (181 * s)..<(187 * s), allowed: [0xF79030])

            let deepSeek = ImageRenderer(content: FireworkSky(time: 2.375, bursts: [], exitTime: nil, still: false, buddy: .deepSeek))
            deepSeek.scale = scale
            let deepSeekRep = NSBitmapImageRep(cgImage: try XCTUnwrap(deepSeek.cgImage))
            // Resting 26px buddy sits at (137, 80) in 2x grid -> (274, 160) pt, 3 pt per sprite pixel.
            // Solid face skin region (sprite x: 11..<15, y: 12..<15 -> pt x: 307..<319, y: 196..<205)
            try assertPixelColors(deepSeekRep, xRange: (307 * s)..<(319 * s), yRange: (196 * s)..<(205 * s), allowed: [0xFFE6D8])
        }
    }

    @MainActor
    func testPixelArtSpriteHasNoSeamsAtFractionalScale() throws {
        for cellScale in [1.5, 1.8125, 2.8] {
            let sample = Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x272044)))
                ctx.scaleBy(x: cellScale, y: cellScale)
                PixelArt(context: ctx).sprite(
                    Array(repeating: "wwwooo", count: 6),
                    x: 1, y: 1, palette: ["w": 0xFFFFFF, "o": 0xF79030]
                )
            }.frame(width: 40, height: 40)
            let renderer = ImageRenderer(content: sample)
            renderer.scale = 2
            let rep = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
            let minPx = Int(ceil(cellScale * 2)) + 1
            let maxPx = Int(floor(7 * cellScale * 2)) - 1
            let seen = try assertPixelColors(rep, xRange: minPx..<maxPx, yRange: minPx..<maxPx,
                                             allowed: [0xFFFFFF, 0xF79030])
            XCTAssertEqual(seen, [0xFFFFFF, 0xF79030])
        }
    }

    @discardableResult
    private func assertPixelColors(_ rep: NSBitmapImageRep, xRange: Range<Int>, yRange: Range<Int>,
                                   allowed: Set<Int>, file: StaticString = #filePath, line: UInt = #line) throws -> Set<Int> {
        var seen: Set<Int> = []
        for y in yRange {
            for x in xRange {
                let color = try XCTUnwrap(rep.colorAt(x: x, y: y), file: file, line: line)
                let r = Int(round(color.redComponent * 255))
                let g = Int(round(color.greenComponent * 255))
                let b = Int(round(color.blueComponent * 255))
                if let match = allowed.first(where: { hex in
                    abs(r - ((hex >> 16) & 255)) <= 1 && abs(g - ((hex >> 8) & 255)) <= 1 && abs(b - (hex & 255)) <= 1
                }) {
                    seen.insert(match)
                } else {
                    XCTFail("Unexpected seam or blended color at (\(x), \(y)): (\(r),\(g),\(b))",
                            file: file, line: line)
                    return seen
                }
            }
        }
        return seen
    }
}
