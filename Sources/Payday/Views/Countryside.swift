import SwiftUI

/// The same hillside through the year, on the 192 × 106 grid used by Meadow.
struct Countryside {
    let season: Season
    let period: DayPeriod

    private struct Palette {
        let far, near, shrubs, turf, edge, detail: Int
    }

    private var colors: Palette {
        switch season {
        case .spring: Palette(far: 0xAAA8DD, near: 0x88CABA, shrubs: 0x4AA787,
                             turf: 0x68BB72, edge: 0xBFE978, detail: 0x97D959)
        case .summer: Palette(far: 0x82C6DB, near: 0x5AABB5, shrubs: 0x258E87,
                             turf: 0x58C35B, edge: 0xACE650, detail: 0x86D442)
        case .autumn: Palette(far: 0xD5A596, near: 0xC77660, shrubs: 0x9D4940,
                             turf: 0xE08C38, edge: 0xFFD761, detail: 0xF9B240)
        case .winter: Palette(far: 0x9EB7DF, near: 0x749DD3, shrubs: 0x426DA3,
                             turf: 0xAFD9F6, edge: 0xF6FFFF, detail: 0xD7F2FF)
        }
    }

    func draw(_ p: PixelArt) {
        let palette = colors
        hills(p, palette)
        fence(p)
        trees(p)
        ground(p, palette)
        switch season {
        case .spring:
            for (x, y) in [(4,93), (13,100), (31,92), (44,98), (54,96), (63,92),
                           (77,97), (82,94), (99,94), (110,98), (173,99), (186,93)] {
                daisy(p, x: x, y: y, color: x.isMultiple(of: 2) ? 0xFF7DA0 : 0xFFF5E1)
            }
        case .summer:
            for (x, y) in [(4,94), (35,97), (52,92), (69,97), (107,95), (179,97), (186,93)] {
                daisy(p, x: x, y: y, color: 0xFFFFCE)
            }
            sunflower(p, x: 80, y: 85)
            sunflower(p, x: 92, y: 81)
            sunflower(p, x: 102, y: 90)
        case .autumn:
            for x in stride(from: 2, to: 192, by: 9) {
                let y = 95 + (x * 7) % 9
                p.block(x, y, 4, 1, x % 2 == 0 ? 0xDF4C18 : 0xFFED87)
                p.block(x + 2, y - 1, 2, 1, 0xFFB03F)
            }
            for (x, y) in [(34, 91), (87,87), (98,90)] {
                p.sprite(["...rrr...", "..rwwrr..", ".rrrrrrr.", "rwrrrrwwr", "rrrrrrrrr",
                          "..wwwww..", "...ccc...", "...www...", "...www..."],
                         x: x, y: y, palette: ["r": 0xCD3422, "w": 0xFFF3CE, "c": 0xD18353])
            }
        case .winter:
            snowman(p, x: 81, y: 74)
            for x in [6, 36, 70, 112, 178] { p.sparkle(x, 99 + x % 4, 1, 0xFFFFFF) }
        }

        // Fade the light across the valley instead of cutting across the horizon.
        let tint: Color
        switch period {
        case .night: tint = Color(hex: 0x161747).opacity(0.36)
        case .dusk: tint = Color(hex: 0xAC3966).opacity(0.16)
        case .earlyMorning: tint = Color(hex: 0xFFCCAD).opacity(0.17)
        default: return
        }
        p.context.fill(Path(CGRect(x: 0, y: 55, width: 192, height: 51)),
                       with: .linearGradient(Gradient(colors: [.clear, tint]),
                                             startPoint: CGPoint(x: 0, y: 55), endPoint: CGPoint(x: 0, y: 82)))
    }

    private func hills(_ p: PixelArt, _ colors: Palette) {
        let snow = season == .winter
        let far = period == .night ? 0x7564AE : (period == .dusk ? 0xBA7EAF : colors.far)
        let near = period == .night ? 0x515897 : (period == .dusk ? 0x945484 : colors.near)
        for col in stride(from: 0, to: 192, by: 2) {
            let t = Double(col)
            let top = 76 + Int(6 * sin(t / 8) + 4 * sin(t / 17))
            let ridge = 82 + Int(4 * sin(t / 10 + 2) + 4 * sin(t / 24))
            p.block(col, top, 2, 98 - top, far)
            p.block(col, top, 2, snow ? 3 : 1, 0xFFFFFF, opacity: snow ? 0.8 : 0.28)
            p.block(col, ridge, 2, 98 - ridge, near)
            if snow { p.block(col, ridge, 2, 2, 0xD8E9FF) }
            let shrub = 88 + Int(3 * sin(t / 4) + 2 * sin(t / 1.8))
            p.block(col, shrub, 2, 98 - shrub, colors.shrubs)
        }
        for x in [3, 12, 35, 52, 58, 65, 100, 110, 116, 181, 189] {
            let y = 72 + (x * 7) % 12
            p.block(x, y, 2, 94 - y, colors.shrubs)
            for i in 1...3 {
                p.block(x - i, y + i * 3, 2 + i * 2, 4, colors.shrubs)
                p.block(x - i, y + i * 3, snow ? 2 + i * 2 : i, 1, 0xFFFFFF, opacity: snow ? 0.86 : 0.22)
            }
        }
    }

    private func fence(_ p: PixelArt) {
        for y in [85, 90] {
            p.block(26, y, 49, 3, 0xA65A43)
            p.block(26, y, 49, 2, 0xF1AF6B)
            if season == .winter { p.block(26, y - 1, 49, 2, 0xF6FFFF) }
        }
        for x in [30, 49, 68] {
            p.block(x, 81, 4, 13, 0xAF604B)
            p.block(x, 81, 3, 13, 0xFFCE86)
            p.block(x + 1, 80, 2, 1, 0xFFE4A5)
            p.block(x + 1, 85, 1, 1, 0xAF6545)
            if season == .winter { p.block(x - 1, 80, 6, 2, 0xF6FFFF) }
        }
    }

    private func trees(_ p: PixelArt) {
        let colors: [Int]
        switch season {
        case .spring: colors = [0xAC456C, 0xE65D8F, 0xFF99B6, 0xFFCDD9, 0xFFF1EC]
        case .summer: colors = [0x176555, 0x269555, 0x54C449, 0x9ADB46, 0xDFF561]
        case .autumn: colors = [0x932F2E, 0xCF3B21, 0xF56519, 0xFFAB24, 0xFFDD50]
        case .winter:
            fir(p, x: 4, y: 70, tiers: 3)
            fir(p, x: 21, y: 66, tiers: 4)
            fir(p, x: 38, y: 77, tiers: 2)
            return
        }
        p.block(14, 78, 6, 17, 0x803E3F)
        p.block(14, 82, 2, 12, 0xCE7846)
        for i in 0..<7 {
            p.block(7 + i, 80 + i, 4, 3, 0x803E3F)
            p.block(19 + i, 86 - i, 4, 3, 0x803E3F)
        }
        for (x, y, r) in [(4,79,9), (29,79,8), (17,79,7), (8,75,8), (26,74,7), (17,73,7)] {
            for dy in -r...r {
                let half = Int(sqrt(Double(r * r + r - dy * dy)))
                let shade = dy < -r / 2 ? 3 : dy < r / 4 ? 2 : dy < r - 1 ? 1 : 0
                p.block(x - half, y + dy, half * 2 + 1, 1, colors[shade])
                p.block(x - half, y + dy, min(half, 2), 1, colors[min(4, shade + 1)])
            }
        }
        for i in 0..<50 {
            let x = (i * 17) % 35
            let y = 70 + ((i * 19 + i * i) % 13) + abs(x - 17) / 5
            p.block(x, y, 2, 1, colors[(i % 4) + 1])
            if i % 4 == 0 { p.block(x + 1, y - 1, 1, 3, colors[4]) }
        }
    }

    private func fir(_ p: PixelArt, x: Int, y: Int, tiers: Int) {
        p.block(x - 2, y + 7, 5, 94 - y - 7, 0x685376)
        for i in 0..<tiers {
            let top = y + i * 6
            for row in 0..<10 {
                let w = 1 + row * (6 + i * 2) / 10
                p.block(x - w, top + row, 2 * w + 1, 1, row < 7 ? 0x258793 : 0x225378)
                if row < 6 {
                    p.block(x - w, top + row, 2 * w + 1, 1, row < 5 ? 0xF6FFFF : 0xBEDFFC)
                }
            }
            p.block(x - 4 - i, top + 6, 3, 1, 0xF6FFFF)
        }
    }

    private func ground(_ p: PixelArt, _ colors: Palette) {
        p.block(0, 94, 192, 12, colors.turf)
        p.block(0, 94, 192, 4, colors.edge)
        for x in stride(from: 0, to: 192, by: 3) {
            let tuft = season == .winter ? Int(2 + 2 * sin(Double(x) / 8)) : x * 19 % 5
            p.block(x, 94 - tuft, 3, tuft, colors.edge)
            p.block(x, 98, 3, tuft, colors.detail)
            p.block(x + 1, 101 + (x * 7 % 5), 2, 1, x % 2 == 0 ? colors.shrubs : colors.edge, opacity: 0.5)
        }
    }

    private func daisy(_ p: PixelArt, x: Int, y: Int, color: Int) {
        p.block(x, y, 1, 5, 0x35885A)
        p.block(x - 2, y + 3, 2, 1, 0x35885A)
        p.block(x - 2, y - 1, 5, 3, color)
        p.block(x - 1, y - 2, 3, 5, color)
        p.block(x, y, 1, 1, 0xFFB321)
    }

    private func sunflower(_ p: PixelArt, x: Int, y: Int) {
        p.block(x, y, 2, 97 - y, 0x176C40)
        p.block(x - 4, y + 4, 4, 2, 0x73DA47)
        p.block(x + 2, y + 6, 4, 2, 0x73DA47)
        p.sprite(["..y.y.y..", ".yyyyyyy.", "yyyoooyyy", ".yoaaaoy.",
                  "yyoaaaoyy", ".yoaaaoy.", "yyyoooyyy", ".yyyyyyy.", "..y.y.y.."],
                 x: x - 4, y: y - 4, palette: ["y": 0xFFEA32, "o": 0xFFAB21, "a": 0x9D511E])
    }

    private func snowman(_ p: PixelArt, x: Int, y: Int) {
        p.sprite(["......rrr......", ".....rrrrr.....", "....rrrrrrr....", "...rdddddddr...",
                  "....wwwwwww....", "...wwkwwwwkw...", "...wwwwwooooo..", "....wpwwwpw....",
                  "....crrrrrc....", "...rrrrrrrrr...", "k..wcccccwrw..k", ".kkwwwwkwwrwkk.",
                  "..wwwwwwwwrrw..", "..wwwwwkwwwrw..", "..wwwwwwwwwww..", "..wwwwwkwwwwc..",
                  "...cwwwwwwwc...", "....ccccccc...."],
                 x: x, y: y, palette: ["r": 0xEE414A, "d": 0xA62D50, "w": 0xFFFFFF, "c": 0xC2E1FF,
                                       "o": 0xFF842D, "p": 0xFFB2BA, "k": 0x3E385F])
    }
}
