import SwiftUI

struct CelebrationBeat {
    let time: Double
    let leave: Double?
    let still: Bool

    init(time: Double, leave: Double?, still: Bool = false) {
        self.time = still ? 2.24 : max(0, time)
        self.leave = still ? nil : leave.map { max(0, $0) }
        self.still = still
    }

    var entry: Double { max(0, time - (leave ?? 0)) }
    var caught: Bool { entry >= 1.37 }
    var exit: Double { leave ?? 0 }
    var step: Int { Int(time * (entry < 1.37 || leave != nil ? 11 : 4)) % 4 }

    var exitFraction: Double { progress(exit, 0, 0.9) }
    var exitTravel: Double { exitFraction * exitFraction }

    // Freeze the approach on the frame where Home was pressed.
    func position(from start: Int) -> Int {
        mix(start, 227, exitTravel)
    }
}

private func progress(_ time: Double, _ start: Double, _ end: Double) -> Double {
    min(1, max(0, (time - start) / (end - start)))
}

private func mix(_ from: Int, _ to: Int, _ fraction: Double) -> Int {
    from + Int((Double(to - from) * fraction).rounded())
}

private func arc(_ fraction: Double, _ height: Int) -> Int {
    mix(0, height, 4 * fraction * (1 - fraction))
}

extension PixelArt {
    enum ActorOverlay {
        case book
        case shades(y: Int)
    }

    private func actorGrid(x: Int, y: Int) -> PixelArt {
        var art = self
        art.context.translateBy(x: CGFloat(x), y: CGFloat(y))
        art.context.scaleBy(x: 1.5, y: 1.5)
        return art
    }

    func actor(
        _ buddy: Buddy, x: Int, foot: Int, step: Int, sleeping: Bool = false,
        blink: Bool = false, overlay: ActorOverlay? = nil
    ) {
        let runner = actorGrid(x: x, y: foot - buddy.spriteHeight * 3 / 2)
        runner.buddy(buddy, x: 0, y: 0, step: step, sleeping: sleeping, blink: blink)
        switch overlay {
        case .book: runner.closedBook(x: 9, y: 17)
        case .shades(let y): runner.shades(y: y)
        case nil: break
        }
    }

    func celebrate(_ buddy: Buddy, _ beat: CelebrationBeat) {
        switch buddy {
        case .corgi: race(beat)
        case .deepSeek: dinner(beat)
        case .claude: finalChapter(beat)
        case .chatGPT: cloudRide(beat)
        case .gemini: drift(beat)
        case .miniMax: curtainCall(beat)
        case .kimi: piano(beat)
        case .grok: axeStrike(beat)
        case .glm: teleport(beat)
        }
    }

    private func race(_ beat: CelebrationBeat) {
        let t = beat.time
        let exitTime = beat.leave
        let leave = exitTime ?? 0
        let running = t < 2.12 || exitTime != nil
        let jump = min(1, max(0, (t - 0.9) / 0.94))
        let height = 4 * 28 * jump * (1 - jump)
        let frame = Int(t * (running ? 11 : 4)) % 4
        let travel = min(1, t / 2.12)
        let x = Int(-39 + 176 * travel + (266 - 176 * travel) * pow(leave / 0.9, 2))
        let bounce = running && frame % 2 == 1 ? 2 : 0
        let foot = 119 - Int(height) - bounce
        let y = foot - Buddy.corgi.spriteHeight * 3 / 2
        let caught = t >= 1.37
        // The finish flag stays put as the buddy jumps past it.
        block(111, 79, 2, 40, 0x362453)
        block(111, 78, 1, 40, 0xFFEDD2)
        for row in 0..<4 {
            for col in 0..<6 {
                block(
                    113 + col * 3, 79 + row * 3 + (col / 3), 3, 3,
                    (row + col) % 2 == 0 ? 0xFFFADE : 0x3D305E)
            }
        }
        sparkle(111, 77, 2, 0xFFEC8D)
        block(x + 4 + Int(height / 4), 117, 41 - Int(height / 2), 3, 0x231C45, opacity: 0.5)
        if running && height < 5 {
            for i in 0..<3 {
                block(x - i * 5 - frame, 114 - i * 2, 4 - i, 1, 0xFFDD8C, opacity: 0.9)
            }
        }
        actor(.corgi, x: x, foot: foot, step: frame, blink: !running && frame == 2)
        if !caught {
            coin(x: 104, y: 69)
            sparkle(102, 67, 1 + frame % 2)
        } else {
            coin(x: x + 31, y: y + 18)
            if t < 1.85 { sparkle(x + 45, y + 15, 3) }
            if !running {
                heart(x: x + 38, y: 69 - frame)
                sparkle(x + 50, 77, 2)
            }
        }
    }

    private func dinner(_ b: CelebrationBeat) {
        let t = b.entry
        let leave = b.exit
        let run = progress(t, 0, 0.95)
        let x = b.position(from: mix(-39, 137, run))
        let bounce = run < 1 ? Int(abs(sin(t * 16)) * 4) : 0
        let pop = progress(t, 1.37, 1.94)
        let coinY = mix(96, 86, pop) - arc(pop, 16)
        let wearingPot = b.caught && leave >= 0.32
        let foot = 119 - mix(bounce, b.step % 2, progress(leave, 0, 0.12))
        shadow(x + 4, 40)
        actor(.deepSeek, x: x, foot: foot, step: b.step, sleeping: wearingPot)
        guard t >= 0.95, b.caught || b.leave == nil else { return }
        if b.caught && leave < 0.18 {
            let remaining = 1 - progress(leave, 0.12, 0.18)
            let radius = mix(0, 12, remaining)
            let height = mix(0, 8, remaining)
            oval(115, 104, radius + 1, height, 0xC9D4EE, remaining)
            oval(114, 103, radius, height, 0xFFFFFF, remaining)
        }
        if wearingPot {
            coin(x: x + 33, y: foot - 22)
        } else if leave >= 0.12 {
            let u = progress(leave, 0.12, 0.32)
            pot(mix(98, x + 3, u), mix(106, foot - 33, u) - arc(u, 22), flipped: u > 0.4)
            for (a, y) in [(104, 108), (112, 100), (121, 104), (127, 96)] {
                block(a, y + mix(0, 10, u) - arc(u, 6), 2, 1, 0xFFFFFF, opacity: 1 - u)
            }
            coin(x: mix(110, x + 33, u), y: mix(coinY, foot - 22, u) - arc(u, 12))
        } else {
            let fall = progress(t, 0.95, 1.37)
            let top = mix(52, 106, fall * fall)
            shadow(98, 34)
            if b.caught {
                coin(x: 110, y: coinY)
                for (a, y) in [(94, 95), (99, 89), (131, 93), (127, 85), (133, 99)] {
                    let hop = Int((2 * sin(t * 7 + Double(a))).rounded())
                    block(mix(114, a, pop), mix(100, y + hop, pop) - arc(pop, 22), 2, 1, 0xFFFFFF)
                }
                if t < 1.5 {
                    sparkle(95, 105, 3)
                    sparkle(134, 104, 3)
                }
            }
            pot(98, top, flipped: false)
        }
    }

    private func finalChapter(_ b: CelebrationBeat) {
        let t = b.entry
        let leave = b.exit
        let x = b.position(from: mix(-39, 137, progress(t, 0, 1.12)))
        let hug = b.caught && leave >= 0.28
        shadow(x + 4, 40)
        actor(
            .claude, x: x, foot: 119, step: Int(b.time * 6) % 4,
            blink: b.leave == nil && t.truncatingRemainder(dividingBy: 3.4) > 3.24,
            overlay: hug ? .book : nil)
        guard t >= 0.95, b.caught || b.leave == nil else { return }
        let open = progress(t, 0.95, 1.26) * (1 - progress(leave, 0, 0.10))
        let flight = progress(leave, 0.10, 0.28)
        if open > 0 {
            openBook(width: mix(7, 19, open))
        } else if !hug {
            let book = actorGrid(x: mix(104, x + 14, flight), y: mix(108, 106, flight) - arc(flight, 16))
            book.closedBook(x: 0, y: 0)
        }
        let pages = [(96, 88), (88, 76), (126, 84), (131, 72), (102, 66)]
        for (i, point) in pages.enumerated() {
            let start = 1.08 + Double(i) * 0.04
            guard t >= start else { continue }
            let u = progress(t, start, 1.85)
            let sway = sin((t - 2.24) * 2 + Double(i))
            let a = mix(110, point.0, u) + Int((2 * sway).rounded())
            let y = mix(100, point.1, u) - arc(u, 18) + Int((2 * sin((t - 2.24) * 2)).rounded())
            if b.leave == nil { page(a, y) } else if leave < 0.22 { sparkle(a, y, leave < 0.1 ? 2 : 1, 0xFFE3A5) }
        }
        if b.caught {
            let rise = progress(t, 1.37, 1.96)
            coin(x: mix(107, x + 34, flight), y: mix(mix(96, 86, rise) - arc(rise, 6), 97, flight))
        }
    }

    private func cloudRide(_ b: CelebrationBeat) {
        let t = b.entry
        let dive = progress(t, 0, 1.37)
        let x = b.position(from: mix(-48, 137, 1 - pow(1 - dive, 2)))
        let float = Int((2 * dive * sin((t - 2.24) * 3)).rounded())
        let approach = mix(95, 106, dive) + arc(dive, 6) + float
        // An early departure starts higher, so it needs less climb to clear the title.
        let foot = approach - mix(0, mix(5, 14, dive), b.exitTravel)
        let dy = foot - 106
        block(x + 2, 118, 46, 2, 0x231C45, opacity: 0.35)
        for (a, y, r) in [(-4, 108, 5), (8, 105, 7), (24, 104, 8), (40, 105, 7), (52, 108, 5)] {
            oval(x + a, y + dy + 1, r + 1, r, 0xAD97DC)
        }
        actor(.chatGPT, x: x, foot: foot, step: b.step)
        for (a, y, r) in [(-4, 108, 5), (8, 107, 6), (24, 107, 7), (40, 107, 6), (52, 108, 5)] {
            oval(x + a, y + dy, r, r - 1, 0xF6F0FF)
        }
        for (a, y, r) in [(-39, 112, 4), (-25, 104, 3), (-53, 106, 2)] {
            oval(x + a - Int(b.exit * 36), y + dy + Int(b.exit * 16), r + 2, r, 0xF6F0FF, 0.7 * (1 - b.exitFraction))
        }
        let angle = b.caught ? (b.time - 1.37) * .pi / 0.87 : 0
        let cx = x + 24 + Int((35 * cos(angle)).rounded())
        let cy = foot - 22 + Int((13 * sin(angle)).rounded())
        for i in 0..<8 {
            let g = Double(i) * .pi / 4
            block(cx + Int(cos(g) * 12), cy + Int(sin(g) * 9), 1, 1, 0xFFF2AC)
        }
        coin(x: cx - 5, y: cy - 6)
    }

    private func drift(_ b: CelebrationBeat) {
        let t = b.entry
        let skid = progress(t, 0.52, 1.12)
        let start = mix(-44, 89, progress(t, 0, 0.52)) + mix(0, 48, skid) + arc(skid, 17)
        let x = b.position(from: start)
        let foot = 117 - mix(arc(skid, 7), 0, progress(b.exit, 0, 0.16)) - arc(progress(b.exit, 0.12, 0.48), 6)
        shadow(x + 4, 40)
        if t >= 0.52 {
            let length = mix(0, 80, skid)
            for (k, color) in [0x7BE5FF, 0xB69CFF, 0xFF9AD5].enumerated() {
                for a in stride(from: 1, through: 5 - length + k * 5, by: -4) {
                    let opacity = min(0.95, Double(a + 83) / 60)
                    block(x + a, foot - 23 + k * 3 + ((x + a) / 8 % 2), 4, 3, color, opacity: opacity)
                }
            }
            for (a, y, size) in [(-67, 90, 1), (-55, 107, 1), (-39, 87, 2), (-15, 89, 1)] where a >= 5 - length {
                sparkle(x + a, y, size + b.step % 2)
            }
        }
        banana(x: 95)
        if b.caught && b.leave != nil {
            var secondPeel = self
            secondPeel.context.opacity = 1 - progress(b.exit, 0.32, 0.72)
            secondPeel.banana(x: start + 10)
        }
        actor(.gemini, x: x, foot: foot, step: b.step)
        if b.caught {
            let sway = Int(sin((b.time - 2.24) * 6).rounded())
            coin(x: x + 20 + sway, y: foot - 50)
            sparkle(x + 14, foot - 47, 1)
            sparkle(x + 36, foot - 47, 1)
        } else if b.leave == nil {
            let u = progress(t, 0.52, 1.37)
            coin(x: mix(107, 157, u), y: mix(94, 67, u) - arc(u, 27))
        }
    }

    private func curtainCall(_ b: CelebrationBeat) {
        let t = b.entry
        let run = progress(t, 0, 1.06)
        let x = b.position(from: mix(-39, 137, run))
        spotlight(x: x + 26, strength: 1 - progress(b.exit, 0.62, 0.9))
        if t >= 0.95 && (b.caught || b.leave == nil) {
            clapper(open: 1 - progress(t, 1.27, 1.37) + progress(t, 1.55, 1.96))
        }
        let bow = mix(arc(progress(t, 1.57, 2.1), 3), 0, progress(b.exit, 0, 0.14))
        let moving = run < 1 || b.exit > 0.1
        actor(
            .miniMax, x: x, foot: 119 + bow - (moving ? b.step % 2 : 0), step: b.step,
            blink: bow > 1 || (t > 2.12 && b.leave == nil && b.step == 2))
        if b.caught {
            let pop = progress(t, 1.37, 2.02)
            let u = progress(b.exit, 0, 0.32)
            coin(x: mix(117, x + 34, u), y: mix(104 - arc(pop, 34), 97, u) - arc(u, 12))
            for (i, a) in [(0, -3), (1, 53), (2, 57)] {
                sparkle(x + a, [74, 82, 100][i], Int(b.time * 5) % 3 == i ? 2 : 1, 0xFFE89B)
            }
        }
    }

    private func piano(_ b: CelebrationBeat) {
        let t = b.entry
        let steps = 5 * progress(t, 0, 1.37)
        let x = b.position(from: mix(-39, 137, steps / 5))
        let jump = arc(steps - floor(steps), 11)
        let leaving = b.exitFraction * 3
        let foot = 117 - mix(jump, 0, min(1, leaving)) - arc(leaving - floor(leaving), 8)
        let colors = Buddy.kimi.fireworks
        let rhythm = Int(b.time * 5)
        let keyCount = min(25, 1 + Int(t * 24 + b.exit * 30))
        for i in 0..<keyCount {
            let key = 20 + i * 8
            let underfoot = abs(key - x - 20) < 6
            let lit: Bool
            if b.leave != nil {
                lit = underfoot || (key > x + 20 && i % 3 == 0)
            } else if b.caught {
                lit = t < 1.6 || (i + rhythm) % 4 == 0
            } else {
                lit = underfoot && jump < 5
            }
            block(key, 117, 7, 5, lit ? colors[i % 4] : 0xE6EAF4)
        }
        for i in 0..<keyCount where i % 7 != 2 && i % 7 != 6 {
            block(26 + i * 8, 117, 3, 3, 0x1C1B47)
        }
        actor(.kimi, x: x, foot: foot, step: b.step, sleeping: t >= 1.65 && b.leave == nil)
        let notes = [(48, 103), (71, 95), (88, 101), (112, 86), (127, 72)]
        for (i, point) in notes.enumerated() where steps >= Double(i + 1) {
            let hit = Double(i + 1) * 1.37 / 5
            let rise = progress(t, hit, hit + 0.55)
            let bob = Int((2 * sin(b.time * 4 + Double(i))).rounded())
            let u = progress(b.exit, Double(i) * 0.08, 0.9)
            note(mix(20 + i * 35, point.0, rise), mix(110, point.1 + bob, rise) - mix(0, 18, u), colors[i % 4])
        }
        if b.caught {
            let u = progress(b.exit, 0, 0.28)
            let coinY = mix(98 - arc(progress(t, 1.37, 1.94), 12), foot - 16, u)
            coin(x: mix(121, x + 34, u), y: coinY)
            if b.leave == nil {
                block(131, coinY - 10, 1, 14, 0xFFF0B8)
                block(132, coinY - 10, 3, 2, 0xFFF0B8)
            }
        }
    }

    private func axeStrike(_ b: CelebrationBeat) {
        let t = b.entry
        let leap = progress(t, 0.86, 1.37)
        let start = mix(-42, 72, progress(t, 0, 0.86)) + mix(0, 65, leap)
        let x = b.position(from: start)
        let foot = 119 - mix(arc(leap, 27), 0, progress(b.exit, 0, 0.32))
        shadow(x + 4, 40)
        let blast = progress(b.exit, 0.2, 0.85)
        if !b.caught || blast == 0 {
            boulder(gap: b.caught ? mix(2, 5, progress(t, 1.37, 1.56)) : 0)
        }
        let shock = progress(t, 1.37, 2.09)
        if b.caught {
            if b.exit < 0.2 {
                for i in 0..<44 {
                    let w = i < 10 || i > 34 ? 1 : 3
                    block(130 - i, 70 + i, w, 1, 0xFFECD1, opacity: t < 1.7 ? 1 : 0.72)
                }
            }
            for i in 0..<(blast > 0 ? 16 : 4) {
                let dx = (i % 2 == 0 ? -1 : 1) * (13 + i % 5 * 2)
                let lift = blast > 0 ? arc(blast, 24 + i * 2) : arc(shock, 18 + i * 4)
                let y = 113 + i % 4 - lift
                let size = blast > 0 ? 3 + i % 5 : 3
                block(110 + dx + mix(0, dx * 3, blast), y, size, size - 1, 0x9A93B8, opacity: 1 - blast)
            }
        }
        let shades = mix(7, 12, progress(b.exit, 0, 0.26))
        actor(.grok, x: x, foot: foot, step: b.step, overlay: b.caught ? .shades(y: shades) : nil)
        if b.caught {
            let u = progress(b.exit, 0, 0.32)
            coin(x: mix(105, x + 34, u), y: mix(84 - arc(shock, 12), 105, u) - arc(u, 26))
        }
    }

    private func teleport(_ b: CelebrationBeat) {
        let t = b.entry
        let phase = min(3, t / 0.31)
        let flash = progress(phase - floor(phase), 0, 0.26)
        let start = mix(-40, 137, (floor(phase) + flash) / 3)
        let x = b.position(from: start)
        if phase < 3 && b.leave == nil {
            let fade = 1 - (phase - floor(phase))
            for i in 1...3 {
                var ghost = self
                ghost.context.opacity = fade * 0.45
                ghost.context.addFilter(.colorMultiply(Color(hex: 0x50BCFF)))
                ghost.actor(.glm, x: x - 14 * i, foot: 119, step: b.step)
                block(x - 14 * i, 85 + i * 7, 16, 1, 0x7DEAFF, opacity: fade)
            }
        }
        let shutdown = b.caught && b.exit >= 0.24
        if t >= 0.95 && !shutdown && (b.caught || b.leave == nil) {
            let close = progress(b.exit, 0, 0.24)
            var layer = context
            layer.opacity = 1 - close
            let lift = mix(0, 18, progress(t, 1.37, 1.7) * (1 - close))
            layer.drawLayer { context in
                let egg = PixelArt(context: context)
                egg.cyberEgg(lift: lift, charge: Int(progress(t, 0.95, 1.32) * 3))
                if b.caught {
                    for i in 0..<6 {
                        let y = 88 + i * 5 - Int(b.time * 15) % 5
                        egg.block(94, y, 1, 3, 0x80BFFF)
                        egg.block(134, y - 2, 1, 3, 0x80BFFF)
                    }
                }
            }
        }
        shadow(x + 4, 40)
        actor(.glm, x: x, foot: 119, step: b.step, sleeping: shutdown)
        if b.caught {
            let u = progress(b.exit, 0, 0.24)
            coin(x: mix(110, x + 34, u), y: mix(mix(103, 91, progress(t, 1.37, 1.85)), 97, u) - arc(u, 13))
        }
    }
}
