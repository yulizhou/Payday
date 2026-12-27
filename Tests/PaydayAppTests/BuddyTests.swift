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
        for buddy in [Buddy.corgi, .kimi] {
            for still in [false, true] {
                let card = ClockOutCard(time: 2.24, bursts: [], exitTime: nil, still: still, buddy: buddy)
                let image = try XCTUnwrap(ImageRenderer(content: card).cgImage)
                XCTAssertEqual(image.width, 432)
                XCTAssertEqual(image.height, 322)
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
