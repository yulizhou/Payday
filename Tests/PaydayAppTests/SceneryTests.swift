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

    func testBuddyMessages() {
        var late = PayPlan()
        late.start = 16 * 60
        late.lunchEnabled = false
        var off = PayPlan()
        off.exceptions[20260715] = false
        let samples: [(PaySnapshot, Phase)] = [
            (snapshot(7, 2), .before), (snapshot(7, 6), .before), (snapshot(7, 8), .before),
            (snapshot(7, 14, plan: late), .before), (snapshot(7, 10), .working),
            (snapshot(7, 12), .lunch), (snapshot(7, 19), .finished), (snapshot(7, 10, plan: off), .dayOff)
        ]
        for (sample, phase) in samples {
            XCTAssertEqual(sample.phase, phase)
            for buddy in Buddy.allCases {
                let lines = (0...3).map { buddy.message(sample, cheers: $0) }
                XCTAssertNotEqual(lines[0], lines[1])
                XCTAssertTrue(lines.allSatisfy { (1...20).contains($0.count) && !$0.contains("\n") })
            }
        }
    }

    @MainActor
    func testBuddyPreviews() throws {
        guard let output = ProcessInfo.processInfo.environment["PAYDAY_PREVIEWS"] else { return }
        let dir = URL(fileURLWithPath: output, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func write(_ name: String, _ bitmap: NSBitmapImageRep) throws {
            let srgb = try XCTUnwrap(bitmap.converting(to: .sRGB, renderingIntent: .default))
            let png = try XCTUnwrap(srgb.representation(using: .png, properties: [:]))
            try png.write(to: dir.appendingPathComponent(name + ".png"))
        }
        func export(_ name: String, _ view: some View, scale: CGFloat = 1, width: Int? = nil) throws {
            let renderer = ImageRenderer(content: view)
            renderer.scale = scale
            let image = try XCTUnwrap(renderer.cgImage)
            if let width { XCTAssertEqual(image.width, width) }
            try write(name, NSBitmapImageRep(cgImage: image))
        }

        func stage(_ buddy: Buddy, sleeping: Bool) -> some View {
            let sky = sleeping ? [0x202652, 0x353D78] : [0xDDF4FC, 0xEEF8EA]
            return Canvas { context, _ in
                let art = PixelArt(context: context)
                if sleeping {
                    let ink = 0xFFF2BC
                    for (x, y) in [(12, 34), (29, 12), (80, 8), (121, 51), (16, 67)] {
                        art.block(x, y, 1, 1, ink)
                    }
                    art.sparkle(18, 20, 2, ink)
                    art.sparkle(116, 69, 1, ink)
                    let z = ["wwwww", "...w.", "..w..", ".w...", "wwwww"]
                    art.sprite(z, x: 108, y: 20, palette: ["w": ink])
                    art.sprite(z, x: 116, y: 12, palette: ["w": ink])
                }
                let shadow = Path(ellipseIn: CGRect(x: 27, y: 83, width: 78, height: 8))
                context.fill(shadow, with: .color(.black.opacity(sleeping ? 0.24 : 0.12)))

                // The 32-pixel sprites share a baseline at 29 × 3 pt.
                context.scaleBy(x: 3, y: 3)
                PixelArt(context: context).buddy(buddy, x: 6, y: 29 - buddy.spriteHeight,
                                                 step: sleeping ? 0 : 2, sleeping: sleeping, blink: false)
            }
            .frame(width: 132, height: 96)
            .background(LinearGradient(colors: sky.map(Color.init(hex:)), startPoint: .top, endPoint: .bottom))
        }

        func card(_ buddy: Buddy) -> some View {
            let palette = buddy.progress(season: .spring, scheme: .dark)
            let colors = buddy == .corgi ? Season.summer.progressColors : palette.colors
            let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
            return VStack(spacing: 0) {
                HStack(spacing: 0) {
                    stage(buddy, sleeping: false)
                    stage(buddy, sleeping: true)
                }
                VStack(spacing: 7) {
                    HStack(spacing: 6) {
                        Text(buddy.title).font(.system(size: 13.5, weight: .bold)).foregroundStyle(.white)
                        Text(buddy == .corgi ? "四季配色" : buddy.nickname)
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 6).frame(height: 18)
                            .background(palette.text.opacity(0.14), in: Capsule())
                        Spacer()
                        Text("75%").font(.system(size: 12.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(palette.text)
                    .frame(height: 20)
                    GeometryReader { proxy in
                        Capsule().fill(.white.opacity(0.10))
                        Capsule().fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                            .frame(width: proxy.size.width * 0.75)
                    }
                    .frame(height: 7)
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(Color(hex: 0x1D1F27))
            }
            .frame(width: 264)
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.10), lineWidth: 1))
        }

        func grid<Cell: View>(_ cell: @escaping (Buddy) -> Cell) -> some View {
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                ForEach(0..<3) { row in
                    GridRow {
                        ForEach(0..<3) { column in
                            cell(Buddy.allCases[row * 3 + column])
                        }
                    }
                }
            }
            .environment(\.colorScheme, .dark)
        }
        guard Buddy.allCases.count == 9 else { return XCTFail("Expected nine buddies for the 3×3 grid") }
        try export("buddies", grid(card), scale: 2, width: 1632)
        try export("buddies-celebration", grid { buddy in
            ClockOutCard(time: 2.24, bursts: [], exitTime: nil, still: false, buddy: buddy)
        }, scale: 1, width: 1320)

        try export("buddies-celebration-still", grid { buddy in
            ClockOutCard(time: 0, bursts: [], exitTime: nil, still: true, buddy: buddy)
        }, width: 1320)
        let moments: [(Double, Double?)] = [(0.65, nil), (1.37, nil), (2.24, nil), (2.49, 0.25), (2.89, 0.65)]
        try export("buddies-celebration-timeline", VStack(spacing: 6) {
            ForEach(Buddy.allCases, id: \.self) { buddy in
                HStack(spacing: 6) {
                    ForEach(moments.indices, id: \.self) { index in
                        let (time, leave) = moments[index]
                        ClockOutCard(time: time, bursts: [], exitTime: leave, still: false, buddy: buddy)
                    }
                }
            }
        }.environment(\.colorScheme, .dark), width: 2184)

        let scenes = [snapshot(10, 15), snapshot(7, 17), snapshot(1, 10), snapshot(7, 21), snapshot(4, 6)]
        try export("buddies-seasons", VStack(spacing: 6) {
            ForEach(Buddy.allCases, id: \.self) { buddy in
                HStack(spacing: 6) {
                    ForEach(scenes.indices, id: \.self) { index in
                        EarningsHero(snapshot: scenes[index], hidden: false, cheers: .constant(0),
                                     togglePrivacy: {}, showMenu: { _ in }, buddy: buddy)
                    }
                }
            }
        })
        let sample = snapshot(7, 16)
        try export("buddies-bars", VStack(spacing: 0) {
            ForEach(Buddy.allCases, id: \.self) { buddy in
                HStack(spacing: 0) {
                    ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
                        VStack(alignment: .leading) {
                            Text(buddy.menuTitle).bold()
                            DayProgress(snapshot: sample, buddy: buddy)
                        }
                        .frame(width: 342).padding()
                        .background(scheme == .light ? Color.white : Color(hex: 0x232326))
                        .environment(\.colorScheme, scheme)
                    }
                }
            }
        })
        // Use AppKit for native date fields and segmented controls.
        _ = NSApplication.shared
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var plan = sample.plan
        plan.weekdays.remove(6)
        let settings = SettingsView(plan: plan, holidays: PaydayStore(defaults: defaults).holidays,
                                    showFloating: true, celebrate: true, buddy: .kimi,
                                    preview: { _ in }, save: { _, _, _, _ in }, cancel: {})
        let window = NSWindow(contentViewController: NSHostingController(rootView: settings))
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let view = try XCTUnwrap(window.contentView)
        window.setContentSize(view.fittingSize)
        view.layoutSubtreeIfNeeded()
        print("Settings window height: \(window.frame.height) pt")
        XCTAssertLessThanOrEqual(window.frame.height, 740)
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try write("buddies-settings", bitmap)
    }
}
