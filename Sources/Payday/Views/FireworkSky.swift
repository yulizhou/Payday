import SwiftUI

/// A small waterfront town at dusk. The track is 216 pixels wide with its ground at y = 119.
struct FireworkSky: View {
    let time: Double
    let bursts: [Burst]
    let exitTime: Double?
    let still: Bool
    var buddy: Buddy = .corgi

    struct Burst {
        let point: CGPoint
        let start: Double
        let color: Int
        let paw: Bool
    }

    var body: some View {
        ZStack {
            TownAtDusk()
            Canvas { context, size in
                context.scaleBy(x: 2, y: 2)
                let art = PixelArt(context: context)
                let beat = CelebrationBeat(time: time, leave: exitTime, still: still)
                let colors = buddy.fireworks
                for (i, original) in Self.finale.prefix(still ? 4 : Self.finale.count).enumerated() {
                    let shot = buddy == .corgi ? original : Burst(point: original.point, start: original.start,
                                                                  color: colors[i % colors.count], paw: original.paw)
                    firework(art, shot: shot, age: still ? 0.72 : beat.time - shot.start, seed: i)
                }
                for shot in bursts {
                    firework(art, shot: shot, age: still ? 0.66 : time - shot.start, seed: 7)
                }
                art.celebrate(buddy, beat)
            }
        }
        .frame(width: 432, height: 266)
        .accessibilityHidden(true)
    }

    nonisolated static let colors = [0xFFDF72, 0x73FFF0, 0xFF95B0, 0xF8C5FF]
    static let finale = [
        Burst(point: CGPoint(x: 38, y: 37), start: 1.37, color: 0xFFDF72, paw: true),
        Burst(point: CGPoint(x: 173, y: 33), start: 1.82, color: 0x74FFF1, paw: true),
        Burst(point: CGPoint(x: 21, y: 60), start: 2.55, color: 0xFF91A8, paw: false),
        Burst(point: CGPoint(x: 194, y: 54), start: 3.05, color: 0xFFDC6C, paw: false),
        Burst(point: CGPoint(x: 46, y: 30), start: 3.75, color: 0x88F3FF, paw: true),
        Burst(point: CGPoint(x: 164, y: 35), start: 4.06, color: 0xFFE27D, paw: true)
    ]

    private func firework(_ p: PixelArt, shot: Burst, age: Double, seed: Int) {
        let x = Int(shot.point.x), y = Int(shot.point.y)
        if age < 0 && age > -0.52 {
            let h = y + Int(Double(96 - y) * pow(age / 0.52, 2))
            p.block(x, h, 1, 8, shot.color, opacity: 0.64)
            p.sparkle(x, h, 1)
            return
        }
        guard age >= 0, age < 1.55 else { return }
        let life = min(1, (1.55 - age) * 1.8)
        let spread = 1 - exp(-3.6 * age)
        let drop = 7 * age * age
        if age < 0.15 { p.sparkle(x, y, 3, 0xFFFEDE) }
        if shot.paw, let rows = PixelArt.fireworkGlyphs[buddy] {
            p.fireworkGlyph(rows, x: x, y: y + Int(drop), spread: spread, color: shot.color, life: life)
        } else if shot.paw && buddy == .gemini {
            let cy = y + Int(drop)
            let radius = max(1, Int(14 * spread))
            for dy in -radius...radius {
                let width = (radius - abs(dy)) / (1 + abs(dy))
                p.block(x - width, cy + dy, width * 2 + 1, 1, shot.color, opacity: life)
            }
            p.block(x - radius / 2, cy, radius / 2 * 2 + 1, 1, 0xFFFFFF, opacity: life)
            p.block(x, cy - radius / 2, 1, radius / 2 * 2 + 1, 0xFFFFFF, opacity: life)
        } else if shot.paw {
            for (dx,dy,r) in [(-10,-4,2),(-4,-10,2),(4,-10,2),(10,-4,2),(0,2,4),(-4,5,3),(4,5,3)] {
                let cx = x + Int(Double(dx) * spread), cy = y + Int(Double(dy) * spread + drop)
                let radius = max(1, Int(Double(r) * spread + 0.5))
                p.block(cx - radius, cy - radius + 1, radius * 2 + 1, radius * 2 - 1, shot.color, opacity: life)
                p.block(cx - radius + 1, cy - radius, radius * 2 - 1, radius * 2 + 1, shot.color, opacity: life)
                p.block(cx - 1, cy - 1, 2, 1, 0xFFFFFF, opacity: life)
            }
        }
        let count = shot.paw ? 24 : 18
        for i in 0..<count {
            let angle = Double(i) * 2 * .pi / Double(count) + Double(seed)
            let speed = Double((shot.paw ? 21 : 8) + (i * 11 + seed) % 8)
            let distance = speed * spread
            let px = x + Int(cos(angle) * distance)
            let py = y + Int(sin(angle) * distance + drop)
            let size = i % 3 == 0 ? 2 : 1
            p.block(px, py, size, size, i % 5 == 0 ? 0xFFFBDF : shot.color, opacity: life)
            if !shot.paw || age < 0.65 {
                p.block(px - Int(cos(angle) * 3), py - Int(sin(angle) * 3), 1, 1, shot.color, opacity: life * 0.7)
            }
        }
    }
}

private struct TownAtDusk: View {
    var body: some View {
        Canvas { ctx, _ in
            ctx.scaleBy(x: 2, y: 2)
            let p = PixelArt(context: ctx)
            let colors = [0x141446, 0x47347E, 0xBB588D, 0xFF996F, 0xFFD896]
            ctx.fill(Path(CGRect(x: 0, y: 0, width: 216, height: 133)),
                     with: .linearGradient(Gradient(colors: colors.map { Color(hex: $0) }),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: 95)))
            for i in 0..<80 {
                p.block((i * 73 + 19) % 216, (i * i * 3 + i * 5) % 72, 1, 1, 0xFFFED5,
                        opacity: Double(2 + i % 6) / 8)
            }
            for (x, y) in [(7,39),(61,12),(49,61),(139,11),(184,56),(211,22)] { p.sparkle(x, y, 1) }
            // Skyline, warm windows and their reflections in the river.
            for i in 0..<33 {
                let x = i * 7
                let h = 7 + (i * i + 5 * i) % 17
                p.block(x, 96 - h, 8, h, i % 2 == 0 ? 0x624476 : 0x88517C)
                if i % 6 == 0 { p.block(x + 3, 90 - h, 1, 7, 0x683E69) }
                for y in stride(from: 98 - h, to: 95, by: 4) {
                    p.block(x + 2, y, 2, 2, 0xFFDB82)
                    if (i + y) % 3 == 0 { p.block(x + 5, y, 1, 2, 0xFF9780) }
                }
            }
            p.block(0, 96, 216, 22, 0x594781)
            for i in 0..<75 {
                p.block((i * 19) % 216, 96 + (i * 13) % 17, 2 + i % 8, 1, i % 3 == 0 ? 0xFFBD80 : 0xAF69A1)
            }
            for x in stride(from: 0, to: 216, by: 14) { p.block(x, 104, 2, 12, 0x2E2555) }
            p.block(0, 104, 216, 2, 0x302454)
            p.block(0, 116, 216, 17, 0x272044)
            p.block(0, 116, 216, 2, 0xFFAC6E)
            p.block(0, 118, 216, 3, 0xA95972)
            for x in stride(from: 0, to: 216, by: 12) { p.block(x, 124, 6, 1, 0x724569) }
        }.drawingGroup()
    }
}
