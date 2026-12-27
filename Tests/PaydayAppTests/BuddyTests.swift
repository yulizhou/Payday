import AppKit
import SwiftUI
import XCTest
import PaydayCore
@testable import Payday

final class BuddyTests: XCTestCase {
    @MainActor
    func testSelectionPersists() throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PaydayStore(defaults: defaults)
        XCTAssertEqual(store.buddy, .corgi)
        var changes = 0
        store.onChange = { changes += 1 }
        store.buddy = .deepSeek
        XCTAssertEqual(changes, 1)
        store.buddy = .deepSeek
        XCTAssertEqual(changes, 1)
        XCTAssertEqual(defaults.string(forKey: "buddy"), "deepSeek")
        XCTAssertEqual(PaydayStore(defaults: defaults).buddy, .deepSeek)
        defaults.set("unknown", forKey: "buddy")
        XCTAssertEqual(PaydayStore(defaults: defaults).buddy, .corgi)
    }

    func testNegativeCheersWrap() {
        var plan = PayPlan()
        plan.monthly = 21750
        let snapshot = PaySnapshot(plan: plan, now: Date(timeIntervalSince1970: 0),
                                   timeZone: TimeZone(secondsFromGMT: 0)!)
        XCTAssertEqual(snapshot.phase, .before)
        for buddy in Buddy.allCases {
            for cheers in [-1, -100, Int.min] {
                let expected = buddy.message(snapshot, cheers: cheers.isMultiple(of: 2) ? 0 : 1)
                XCTAssertEqual(buddy.message(snapshot, cheers: cheers), expected)
            }
        }
    }

    func testFireworks() {
        XCTAssertEqual(Buddy.allCases.count, 9)
        XCTAssertEqual(Buddy.corgi.fireworks, FireworkSky.colors)
        for buddy in Buddy.allCases {
            XCTAssertFalse(buddy.fireworks.isEmpty)
        }
    }

    @MainActor
    func testClockOutCardRendering() throws {
        for buddy in Buddy.allCases {
            for time in [0.65, 1.37, 2.24] {
                _ = try cardImage(buddy, time: time)
            }
            let still = try cardImage(buddy, time: 0, still: true)
            let late = try cardImage(buddy, time: 6.25, leave: 0.25, still: true)
            XCTAssertEqual(try XCTUnwrap(still.dataProvider?.data) as Data,
                           try XCTUnwrap(late.dataProvider?.data) as Data, buddy.title)
            for entry in [0.4, 1.0, 2.5, 6.0] {
                for leave in [0.0, 0.25, 0.65, 0.9] {
                    _ = try cardImage(buddy, time: entry + leave, leave: leave)
                }
            }
        }
    }

    @MainActor
    private func cardImage(_ buddy: Buddy, time: Double, leave: Double? = nil, still: Bool = false) throws -> CGImage {
        let card = ClockOutCard(time: time, bursts: [], exitTime: leave, still: still, buddy: buddy)
        let image = try XCTUnwrap(ImageRenderer(content: card).cgImage)
        XCTAssertEqual(image.width, 432)
        XCTAssertEqual(image.height, 322)
        return image
    }

    @MainActor
    func testCelebrationBeat() throws {
        let negative = CelebrationBeat(time: -1, leave: -2)
        XCTAssertEqual(negative.time, 0)
        XCTAssertEqual(negative.leave, 0)
        XCTAssertEqual(negative.entry, 0)
        XCTAssertEqual(negative.step, 0)
        _ = try cardImage(.kimi, time: 0, leave: -1)
        XCTAssertEqual(CelebrationBeat(time: 0.1, leave: 0.6).entry, 0)
        XCTAssertFalse(CelebrationBeat(time: 1.6, leave: 0.24).caught)
        XCTAssertTrue(CelebrationBeat(time: 1.37, leave: nil).caught)
        let still = CelebrationBeat(time: 6, leave: 0.5, still: true)
        XCTAssertNil(still.leave)
        XCTAssertEqual(still.entry, 2.24)
        for buddy in Buddy.allCases {
            XCTAssertEqual(119 - buddy.spriteHeight * 3 / 2, buddy == .corgi ? 83 : 80)
        }
        for start in [-39, 36, 137] {
            XCTAssertEqual(CelebrationBeat(time: 1, leave: 0).position(from: start), start)
            XCTAssertEqual(CelebrationBeat(time: 1, leave: 0.9).position(from: start), 227)
        }
    }

    func testCelebrationGlyphs() {
        let glyphs = PixelArt.fireworkGlyphs
        XCTAssertEqual(Set(glyphs.keys), Set(Buddy.allCases).subtracting([.corgi, .gemini]))
        for (buddy, rows) in glyphs {
            XCTAssertEqual(rows.count, 11, buddy.title)
            XCTAssertTrue(rows.allSatisfy { $0.count == 11 && Set($0).isSubset(of: Set(".xoy")) }, buddy.title)
            XCTAssertTrue(rows.contains { $0.contains("x") }, buddy.title)
        }
    }

    @MainActor
    func testHomeSymbols() {
        for buddy in Buddy.allCases {
            XCTAssertNotNil(NSImage(systemSymbolName: buddy.homeSymbol, accessibilityDescription: nil), buddy.title)
        }
    }

    @MainActor
    func testStillSkyWithExtraBurst() throws {
        let shot = FireworkSky.Burst(point: CGPoint(x: 86, y: 64), start: 4, color: 0xFFCE26, paw: true)
        for buddy in Buddy.allCases {
            func pixels(_ time: Double, _ bursts: [FireworkSky.Burst]) throws -> Data {
                let sky = FireworkSky(time: time, bursts: bursts, exitTime: nil, still: true, buddy: buddy)
                let image = try XCTUnwrap(ImageRenderer(content: sky).cgImage)
                return try XCTUnwrap(image.dataProvider?.data) as Data
            }
            let early = try pixels(0, [shot])
            XCTAssertEqual(early, try pixels(8, [shot]), buddy.title)
            XCTAssertNotEqual(early, try pixels(0, []), buddy.title)
        }
    }

    // Render a logical stage rectangle with transparent background and no fireworks.
    @MainActor
    private func stagePixels(_ buddy: Buddy, _ beat: CelebrationBeat, in rect: CGRect) throws -> Data {
        let canvas = Canvas { context, _ in
            context.scaleBy(x: 2, y: 2)
            context.translateBy(x: -rect.minX, y: -rect.minY)
            PixelArt(context: context).celebrate(buddy, beat)
        }.frame(width: rect.width * 2, height: rect.height * 2)
        let image = try XCTUnwrap(ImageRenderer(content: canvas).cgImage)
        return try XCTUnwrap(image.dataProvider?.data) as Data
    }

    @MainActor
    func testCelebrationHandoffs() throws {
        for (buddy, boundary) in [(Buddy.deepSeek, 0.12), (.deepSeek, 0.32), (.claude, 0.10),
                                  (.claude, 0.28), (.grok, 0.26), (.glm, 0.24)] {
            for leave in [boundary - 0.01, boundary, boundary + 0.01] {
                _ = try cardImage(buddy, time: 2.24 + leave, leave: leave)
            }
        }
        let ground = CGRect(x: 88, y: 92, width: 48, height: 28)
        let idle = CelebrationBeat(time: 2.24, leave: nil)
        for (buddy, boundary) in [(Buddy.deepSeek, 0.32), (.claude, 0.28), (.glm, 0.24)] {
            let carried = CelebrationBeat(time: 2.24 + boundary, leave: boundary)
            XCTAssertTrue(try stagePixels(buddy, idle, in: ground).contains { $0 != 0 }, buddy.title)
            XCTAssertTrue(try stagePixels(buddy, carried, in: ground).allSatisfy { $0 == 0 }, buddy.title)
        }

        let early = CelebrationBeat(time: 0.3, leave: 0.1)
        let peel = CGRect(x: 95, y: 106, width: 34, height: 14)
        let original = try stagePixels(.gemini, idle, in: peel)
        XCTAssertTrue(original.contains { $0 != 0 })
        XCTAssertEqual(try stagePixels(.gemini, early, in: peel), original)
        XCTAssertEqual(try stagePixels(.gemini, CelebrationBeat(time: 2.49, leave: 0.25), in: peel), original)
        let behind = CGRect(x: 0, y: 90, width: 10, height: 16)
        XCTAssertTrue(try stagePixels(.gemini, early, in: behind).allSatisfy { $0 == 0 })
        let rock = CGRect(x: 96, y: 103, width: 28, height: 14)
        let leaving = CelebrationBeat(time: 1.3, leave: 0.9)
        XCTAssertEqual(try stagePixels(.grok, leaving, in: rock),
                       try stagePixels(.grok, CelebrationBeat(time: 0.4, leave: nil), in: rock))
    }

    @MainActor
    func testPianoBlackKeySpansBothWhiteKeys() throws {
        let beat = CelebrationBeat(time: 2.24, leave: nil)
        func column(_ x: Int) throws -> Data {
            try stagePixels(.kimi, beat, in: CGRect(x: x, y: 117, width: 1, height: 3))
        }
        let center = try column(27)
        XCTAssertEqual(try column(26), center)
        XCTAssertEqual(try column(28), center)
        XCTAssertNotEqual(try column(29), center)
    }

    @MainActor
    func testCelebrationsKeepTitleClear() throws {
        let title = CGRect(x: 70, y: 15, width: 77, height: 36)
        var beats = [CelebrationBeat(time: 6, leave: 0.75, still: true)]
        for entry in [0.0, 0.4, 0.95, 1.04, 1.1, 1.37, 1.72, 2.24, 4.1] {
            for leave: Double? in [nil, 0.25, 0.52, 0.75, 0.90] {
                beats.append(CelebrationBeat(time: entry + (leave ?? 0), leave: leave))
            }
        }
        for buddy in Buddy.allCases {
            for beat in beats {
                let pixels = try stagePixels(buddy, beat, in: title)
                XCTAssertTrue(pixels.allSatisfy { $0 == 0 }, "\(buddy) at \(beat)")
            }
        }
    }

    func testProgress() {
        let expected: [Buddy: [[Int]]] = [
            .deepSeek: [[0x2F479E, 0x3D62C2, 0x4F97D8, 0x2C4596], [0x5B7FE0, 0x6F9BEA, 0x86CDF0, 0x9CC4FF]],
            .claude: [[0x9C3E1A, 0xCB5A28, 0xE08434, 0x9C3E1A], [0xD86A3C, 0xF29455, 0xFFD49A, 0xFFBE8C]],
            .chatGPT: [[0x5F429F, 0x8661C8, 0xAE8BDD, 0x65479F], [0x9474D6, 0xB79CEB, 0xE8DCFF, 0xCDB8FF]],
            .gemini: [[0x2478C8, 0x7A4FD6, 0xDE4C9E, 0xB02C7C], [0x5CC8F0, 0xA78BFA, 0xFF9AD5, 0xFFA3DA]],
            .miniMax: [[0xC4283A, 0xE23B58, 0xDB4A7C, 0xB3243F], [0xFF6B62, 0xFF7F92, 0xFFA8C4, 0xFF9DAE]],
            .kimi: [[0x1E2352, 0x3F6C9A, 0x1F8A84, 0x2B3166], [0x6F86C9, 0x9CC7DC, 0xF5E3A0, 0xF1E2AE]],
            .grok: [[0x2A1420, 0x86203A, 0xA07A35, 0x6E1A30], [0xC8627A, 0xD6A184, 0xF0DDB4, 0xEBCF9A]],
            .glm: [[0x16181F, 0x5B6475, 0x2F6BF0, 0x2A3040], [0x8A93A6, 0xE8EDF6, 0x6FA8FF, 0xDCE6F7]],
        ]
        for season in [Season.spring, .summer, .autumn, .winter] {
            for (i, scheme) in [ColorScheme.light, .dark].enumerated() {
                let corgi = Buddy.corgi.progress(season: season, scheme: scheme)
                XCTAssertEqual(corgi.colors, season.progressColors)
                XCTAssertEqual(corgi.text, .teal)
                for (buddy, values) in expected {
                    let palette = buddy.progress(season: season, scheme: scheme)
                    XCTAssertEqual(palette.colors + [palette.text], values[i].map(Color.init(hex:)))
                }
            }
        }
    }

    func testSettingsTitles() {
        XCTAssertEqual(Buddy.allCases.map(\.shortTitle), [
            "柯基", "DeepSeek", "Claude", "ChatGPT", "Gemini", "MiniMax", "Kimi", "Grok", "GLM"
        ])
        XCTAssertEqual(Buddy.corgi.settingsTitle, "柯基")
        for buddy in Buddy.allCases where buddy != .corgi {
            XCTAssertEqual(buddy.settingsTitle, "\(buddy.shortTitle) · \(buddy.nickname)")
        }
    }

    @MainActor
    func testMenuIcons() {
        XCTAssertEqual(Buddy.allCases.map(\.menuTitle), [
            "柯基", "DeepSeek 娘 · 大肥鱼", "Claude 娘 · 克劳迪娅", "ChatGPT 娘 · 小白龙",
            "Gemini 娘 · 哈基米", "MiniMax 娘 · 小大", "Kimi 娘 · 月月", "Grok 娘 · 格罗克", "GLM 娘 · 狐狐"
        ])
        for buddy in Buddy.allCases {
            let icon = buddy.menuIcon
            XCTAssertTrue(icon === buddy.menuIcon)
            XCTAssertEqual(icon.size, NSSize(width: 18, height: 18))
            XCTAssertEqual(icon.representations.first?.pixelsWide, 36)
            XCTAssertEqual(icon.representations.first?.pixelsHigh, 36)
            XCTAssertFalse(icon.isTemplate)
        }
    }

    @MainActor
    func testSprites() throws {
        // Opaque pixels in the approved working B, working A and sleeping matrices.
        let counts: [Buddy: [Int]] = [
            .deepSeek: [518, 523, 487], .claude: [558, 562, 487], .chatGPT: [608, 612, 516],
            .gemini: [555, 554, 485], .miniMax: [600, 597, 494], .kimi: [607, 618, 533],
            .grok: [734, 723, 593], .glm: [657, 655, 585]
        ]
        for buddy in Buddy.allCases {
            for step in 0...3 {
                var unblinking: Data?
                for (sleeping, blink) in [(false, false), (false, true), (true, false), (true, true)] {
                    let canvas = Canvas { context, _ in
                        PixelArt(context: context).buddy(buddy, x: 2, y: 2, step: step, sleeping: sleeping, blink: blink)
                    }.frame(width: 36, height: CGFloat(buddy.spriteHeight + 4))
                    let image = try XCTUnwrap(ImageRenderer(content: canvas).cgImage)
                    let bitmap = NSBitmapImageRep(cgImage: image)
                    let pixels = try XCTUnwrap(image.dataProvider?.data) as Data
                    if !blink { unblinking = pixels }
                    else if sleeping { XCTAssertEqual(pixels, unblinking) }
                    else { XCTAssertNotEqual(pixels, unblinking) }
                    var count = 0
                    for y in 0..<image.height {
                        for x in 0..<image.width where bitmap.colorAt(x: x, y: y)?.alphaComponent == 1 {
                            XCTAssertTrue((2..<34).contains(x) && (2..<(buddy.spriteHeight + 2)).contains(y))
                            count += 1
                        }
                    }
                    XCTAssertGreaterThan(count, 300)
                    if let expected = counts[buddy] {
                        XCTAssertEqual(count, expected[sleeping ? 2 : (step == 1 || step == 2 ? 1 : 0)], buddy.title)
                    }
                }
            }
        }
    }
}
