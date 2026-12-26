import SwiftUI
import PaydayCore

/// Keep the landscape independent of the per-second earnings and the sprite timeline.
struct Meadow: View {
    let season: Season
    let period: DayPeriod
    let phase: Phase
    var buddy: Buddy = .corgi
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var sleeping: Bool {
        phase == .lunch || phase == .dayOff || (period == .night && phase != .working)
    }

    var body: some View {
        ZStack {
            Landscape(season: season, period: period)
            TimelineView(.animation(minimumInterval: 0.2, paused: reduceMotion)) { tick in
                let frame = reduceMotion ? 2 : Int(tick.date.timeIntervalSinceReferenceDate * 5)
                Canvas { ctx, _ in
                    ctx.scaleBy(x: 2, y: 2)
                    let p = PixelArt(context: ctx)
                    breeze(p, frame: frame)
                    drawBuddy(p, frame: frame)
                }
            }
        }
        .frame(width: 384, height: 212)
        .clipped()
        .accessibilityHidden(true)
    }

    private func drawBuddy(_ p: PixelArt, frame: Int) {
        let step = frame % 4
        let offset = [0, 1, 2, 1][step]
        var ctx = p.context
        ctx.translateBy(x: 114, y: 47)
        let art = PixelArt(context: ctx)
        let shadow = season == .winter ? 0x5167AF : 0x3A354A
        art.block(10, 48, 41, 2, shadow, opacity: 0.38)
        art.block(16, 50, 28, 1, shadow, opacity: 0.22)
        if sleeping {
            let z = ["wwwww", "...w.", "..w..", ".w...", "wwwww"]
            let ink = period == .night ? 0xFFF2BC : 0x464067
            art.sprite(z, x: 54, y: 19 - offset, palette: ["w": ink])
            art.sprite(z, x: 61, y: 11 - offset, palette: ["w": ink])
        } else {
            art.coin(x: 58, y: 20 - offset)
            art.sparkle(56, 16, 1 + step % 2)
            art.sparkle(71, 27, 2 - step % 2)
        }
        ctx.scaleBy(x: 1.5, y: 1.5)
        let lift: Int
        if buddy == .corgi {
            lift = sleeping ? (frame % 14 < 6 ? 1 : 0) : offset
        } else {
            lift = sleeping ? 0 : [0, 1, 0, 1][step]
        }
        PixelArt(context: ctx).buddy(buddy, x: 3, y: 33 - buddy.spriteHeight - lift, step: step,
                                     sleeping: sleeping, blink: frame % 19 == 0)
    }

    private func breeze(_ p: PixelArt, frame: Int) {
        let t = Double(frame % 1800) / 5
        if season == .summer {
            for (i, x) in [39, 73, 108].enumerated() {
                let u = t * .pi / 3 + Double(i * 4)
                let bx = x + Int(7 * cos(u)), by = 74 + Int(4 * sin(u * 2)) + i * 2
                if period == .night || period == .dusk {
                    p.block(bx - 1, by - 1, 5, 5, 0xFFF576, opacity: 0.2)
                    p.block(bx, by, 2, 2, 0xFFF8A2, opacity: 0.7 + 0.3 * sin(u * 2))
                } else {
                    let w = (frame + i).isMultiple(of: 2) ? 1 : 2
                    let color = [0xFF7992, 0xFFF7C2, 0x73F2FF][i]
                    p.block(bx - w, by - 1, w, 3, color)
                    p.block(bx + 1, by - 1, w, 3, color)
                    p.block(bx, by, 1, 2, 0x81466F)
                }
            }
            return
        }
        // Keep the open sky behind the amount clear. Petals and leaves start near the canopy.
        let snow = season == .winter
        for i in 0..<(snow ? 32 : 10) {
            let distance = snow ? 84 : 39
            let progress = (Double(i) * 0.38197 + t / Double([6, 9, 12][i % 3])).truncatingRemainder(dividingBy: 1)
            let wave = sin(progress * .pi * 3 + Double(i))
            let y = (snow ? 20 : 61) + Int(progress * Double(distance))
            let origin = snow ? (i * 67) % 192 : (i * 43) % 108
            let x = origin + Int(wave * 4 + progress * (snow ? 6 : 17))
            if (x < 114 && y < 65) || (x > 119 && x < 169 && y > (buddy == .corgi ? 56 : 52)) { continue }
            if snow {
                if i.isMultiple(of: 6) { p.sparkle(x, y, 1, 0xFFFFFF) }
                else { p.block(x, y, 1 + i % 2, 1 + i % 2, 0xFFFFFF, opacity: 0.82) }
            } else {
                let spring = season == .spring
                let color = spring ? 0xFF86B4 : (i.isMultiple(of: 2) ? 0xFF7023 : 0xFFBB2E)
                p.block(x, y, 2, 1, color)
                p.block(x + (wave > 0 ? 1 : -1), y - 1, 2, 1, spring ? 0xFFE5EB : 0xFFD780)
            }
        }
    }
}

private struct Landscape: View {
    let season: Season
    let period: DayPeriod

    var body: some View {
        Canvas { ctx, _ in
            ctx.scaleBy(x: 2, y: 2)
            let p = PixelArt(context: ctx)
            let gradient = Gradient(colors: period.sky.map { Color(hex: $0) })
            ctx.fill(Path(CGRect(x: 0, y: 0, width: 192, height: 106)),
                     with: .linearGradient(gradient, startPoint: .zero, endPoint: CGPoint(x: 0, y: 83)))
            let pos = period.sun
            if period == .night {
                moon(p, x: pos.x, y: pos.y)
            } else {
                sun(p, x: pos.x, y: pos.y)
            }
            cloud(p, x: -16, y: 64)
            cloud(p, x: 41, y: 67)
            switch period {
            case .earlyMorning, .dusk:
                cloud(p, x: pos.x - 5, y: pos.y + 5)
                for (x, y, width) in [(72,66,39), (117,58,20), (164,28,23), (172,25,10)] {
                    p.block(x, y, width, 1, 0xFFF1CC, opacity: 0.8)
                }
            case .night:
                cloud(p, x: 160, y: 44)
            default:
                cloud(p, x: 104, y: 54)
                cloud(p, x: 161, y: period == .noon ? 46 : 34)
            }
            Countryside(season: season, period: period).draw(p)
        }
        .drawingGroup()
    }

    private func sun(_ p: PixelArt, x: Int, y: Int) {
        let low = period == .dusk || period == .earlyMorning
        let gold = low ? 0xFF8659 : 0xFFB72D
        let light = low ? 0xFFDA72 : (period == .noon ? 0xFFF471 : 0xFFE164)
        if !low {
            for (dx, dy, w, h) in [(-1,-17,2,3),(-1,14,2,3),(-17,-1,3,2),(14,-1,3,2),
                                     (-13,-13,3,3),(10,-13,3,3),(-13,10,3,3),(10,10,3,3)] {
                p.block(x + dx, y + dy, w, h, 0xFFF9B3)
            }
        }
        let r = low ? 12 : 11
        halo(p, x: x, y: y, radius: r + 4, color: 0xFFF5B3)
        for dy in -r...r {
            let half = Int(sqrt(Double(r * (r + 1) - dy * dy)))
            p.block(x - half, y + dy, half * 2 + 1, 1, dy > r - 3 ? gold : light)
        }
        p.block(x - 5, y + 2 - r, 7, 1, 0xFFF9B3)
        p.block(x - 7, y + 3 - r, 3, 1, 0xFFF9B3)
        for dx in [-5, 4] {
            if low {
                p.block(x + dx - 1, y - 1, 4, 1, 0x874437)
                p.block(x + dx, y - 2, 2, 1, 0x874437)
            } else { p.block(x + dx, y - 2, 2, 3, 0x744336) }
        }
        for dx in [-8, 5] { p.block(x + dx, y + 2, 3, 2, 0xFF9766) }
        p.block(x - 1, y + 4, 3, 1, 0x744336)
        for dx in [-2, 2] { p.block(x + dx, y + 3, 1, 1, 0x744336) }
        if !low {
            p.sparkle(x - 22, y - 6, 2)
            p.sparkle(x + 23, y - 4, 1)
        }
    }

    private func halo(_ p: PixelArt, x: Int, y: Int, radius: Int, color: Int) {
        for dy in -radius...radius {
            let half = Int(sqrt(Double(radius * (radius + 1) - dy * dy)))
            p.block(x - half, y + dy, half * 2 + 1, 1, color, opacity: period == .night ? 0.09 : 0.18)
        }
    }

    private func moon(_ p: PixelArt, x: Int, y: Int) {
        for i in 0..<75 {
            let sx = (i * 73 + 5) % 192, sy = (i * 31 + i * i) % 75
            if (sx < 113 && sy < 63) || sy < 22 || (abs(sx - x) < 15 && abs(sy - y) < 15) { continue }
            p.block(sx, sy, 1, 1, 0xFFF8E0, opacity: Double(i % 5 + 3) / 8)
        }
        for (sx, sy) in [(114,31), (120,53), (153,26), (163,41), (182,28), (81,69)] {
            p.sparkle(sx, sy, 1 + sx % 2, 0xFFECAC)
        }
        halo(p, x: x, y: y, radius: 16, color: 0xA8BCFF)
        // Carve a crescent out of the disc, leaving the true gradient visible through it.
        for dy in -13...13 {
            let half = Int(sqrt(Double(182 - dy * dy)))
            let cut = 132 - (dy + 5) * (dy + 5)
            let right = cut > 0 ? min(half, 6 - Int(sqrt(Double(cut)))) : half
            p.block(x - half, y + dy, right + half + 1, 1, dy > 10 ? 0xFFBB65 : 0xFFF4B5)
        }
        p.block(x - 10, y, 4, 1, 0x683B50)
        p.block(x - 9, y + 1, 2, 1, 0x683B50)
        p.block(x - 10, y + 3, 3, 2, 0xFFA874)
        p.sparkle(x + 7, y - 4, 2, 0xFFF6B1)
    }

    private func cloud(_ p: PixelArt, x: Int, y: Int) {
        let color: Int = switch period {
        case .night: 0x6668AC
        case .dusk: 0xFFE4BC
        case .earlyMorning: 0xFFF7EB
        default: 0xF6FDFF
        }
        for (dx, dy, w, h) in [(0,9,50,2),(4,7,40,4),(6,5,12,4),(9,4,7,3),
                                (15,2,14,7),(18,0,8,4),(26,4,8,6),(30,6,9,4)] {
            p.block(x + dx, y + dy, w, h, color)
        }
        p.block(x + 6, y + 10, 39, 2, period == .night ? 0x515692 : 0xDDBEDF, opacity: 0.44)
        p.block(x + 12, y + 13, 24, 1, color, opacity: 0.75)
    }
}
