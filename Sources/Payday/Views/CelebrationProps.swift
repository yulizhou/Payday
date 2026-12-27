import SwiftUI

extension PixelArt {
    static let fireworkGlyphs: [Buddy: [String]] = [
        .deepSeek: [
            "..o.o......", "...o....x.x", "...o....xxx", ".xxxxx...x.", "xxxxxxx..x.", "x.xxxxxxxx.", "xxxxxxxxxx.",
            "xxxxxxxxx..", ".oooxxxx...", "..ooxxx....", "...........",
        ],
        .claude: [
            ".....x.....", ".x...x...x.", "..x..x..x..", "...x.x.x...", "....xxx....", "xxxxxoxxxxx", "....xxx....",
            "...x.x.x...", "..x..x..x..", ".x...x...x.", ".....x.....",
        ],
        .chatGPT: [
            ".........o.", "..y.....ooo", ".yyy.....o.", "..y..xxx...", "....xoxxx..", ".xxxoxxxxx.", "xoxxxxxxxxx",
            "xxxxxxxxxxx", ".xxxxxxxxx.", "...........", "...........",
        ],
        .miniMax: [
            "...xxxxx...", "..xoxxxxx..", ".xoxxxxxxx.", ".xx.xxx.xx.", ".xx.xxx.xx.", ".xxxxxxxxx.", ".xxxxxxxxx.",
            "xxxxxxxxxxx", "x.xx.x.xx.x", "x.x..x..x.x", "..xx...xx..",
        ],
        .kimi: [
            "....xxxx...", "..xxxx.....", ".xxxx......", ".xxx....o..", "xxxx...ooo.", "xxxx....o..", "xxxx.......",
            ".xxxx....x.", ".xxxxxxxxx.", "..xxxxxxx..", "....xxx....",
        ],
        .grok: [
            ".xx..o..xx.", "xxx..o..xxx", "xxxx.o.xxxx", "xxxxxoxxxxx", "xxxx.o.xxxx", "xxx..o..xxx", ".xx..o..xx.",
            ".....o.....", ".....o.....", ".....o.....", "....ooo....",
        ],
        .glm: [
            "x.........x", "xx.......xx", "xxx.....xxx", "xoxxxxxxxox", "xxxxxxxxxxx", "xx.xxxxx.xx", "xxxxxxxxxxx",
            ".ooxxxxxoo.", "..ooxxxoo..", "...ooxoo...", "....ooo....",
        ],
    ]

    func fireworkGlyph(_ rows: [String], x: Int, y: Int, spread: Double, color: Int, life: Double) {
        let spacing = spread > 0.90 ? 2 : spread * 2
        for (r, row) in rows.enumerated() {
            for (c, pixel) in row.enumerated() where pixel != "." {
                let tint = pixel == "o" ? 0xFFFFFF : (pixel == "y" ? 0xFFE07A : color)
                block(
                    x + Int((Double(c - 5) * spacing).rounded()) - 1,
                    y + Int((Double(r - 5) * spacing).rounded()) - 1, 2, 2, tint, opacity: life)
            }
        }
    }

    func shadow(_ x: Int, _ w: Int) { block(x, 117, w, 3, 0x231C45, opacity: 0.5) }
    func oval(_ cx: Int, _ cy: Int, _ rx: Int, _ ry: Int, _ c: Int, _ o: Double = 1) {
        for dy in -ry...ry {
            let w = Int((Double(rx) * (1 - pow(Double(dy) / (Double(ry) + 0.5), 2)).squareRoot()).rounded())
            block(cx - w, cy + dy, w * 2 + 1, 1, c, opacity: o)
        }
    }
    func note(_ x: Int, _ y: Int, _ c: Int) {
        block(x, y + 5, 3, 2, c)
        block(x + 2, y, 1, 6, c)
        block(x + 3, y, 2, 1, c)
        block(x + 4, y + 1, 1, 2, c)
    }

    func pot(_ l: Int, _ top: Int, flipped: Bool) {
        for i in 0..<13 {
            let r = flipped ? 12 - i : i
            let inset = max(0, (r - 2) / 3)
            if r < 3 {
                block(l, top + i, 34, 1, r == 2 ? 0x6F7B9B : 0xE6ECF6)
            } else {
                block(l + 3 + inset, top + i, 28 - inset * 2, 1, 0xA3AEC6)
                block(l + 6 + inset, top + i, 3, 1, 0xE6ECF6)
                block(l + 3 + inset, top + i, 1, 1, 0x181D42)
                block(l + 30 - inset, top + i, 1, 1, 0x181D42)
            }
        }
    }

    func closedBook(x: Int, y: Int) {
        let hug = ["kkkkkkkkkkkk", "kRryryryyrRk", "kRrryWyyrrRk", "kRryryryyrRk", "kRrrrrrrrrRk", "kkkkkkkkkkkk"]
        let hide: [Character: Int] = ["k": 0x47190F, "R": 0x552A1E, "r": 0x87482F, "y": 0xF4BE55, "W": 0xFFFFFF]

        sprite(hug, x: x, y: y, palette: hide)
    }

    func openBook(width: Int) {
        let inset = 19 - width
        shadow(92 + inset, 42 - 2 * inset)
        block(92 + inset, 114, 42 - 2 * inset, 4, 0x87482F)
        block(92 + inset, 118, 42 - 2 * inset, 1, 0x47190F)
        for i in inset..<19 {
            let h = 14 - abs(i - 10) / 3
            block(94 + i, 114 - h, 1, h, i % 6 == 5 ? 0xE8CDB4 : 0xFFF7EA)
            block(131 - i, 114 - h, 1, h, i % 6 == 5 ? 0xE8CDB4 : 0xFFF7EA)
        }
        for r in 0..<3 {
            block(97 + inset, 105 + r * 3, max(1, 11 - inset), 1, 0xC4A48C)
            block(118, 105 + r * 3, max(1, 11 - inset), 1, 0xC4A48C)
        }
        block(112, 100, 2, 14, 0xE8CDB4)
        block(114, 98, 3, 12, 0xF0672A)
    }

    func page(_ x: Int, _ y: Int) {
        block(x, y, 6, 4, 0xFFF7EA)
        block(x + 1, y + 1, 4, 1, 0xC4A48C)
        block(x + 6, y - 1, 1, 4, 0xE8CDB4)
    }

    func banana(x: Int) {
        let peel: [Character: Int] = ["y": 0xFFD938, "d": 0xE2A22C, "k": 0x5A2E1C, "w": 0xFFF6C4]
        shadow(x - 1, 36)
        sprite(
            [
                "...............kkkk...............", "...............kddk...............",
                "..............kywwyk..............", ".............kyywwyyk.............",
                "...........kkyyywwyyykk...........", ".........kkyyyyywwyyyyykk.........",
                ".......kkyyyyyyywwyyyyyyykk.......", ".....kkyyyyyddyyywyyddyyyyykk.....",
                "...kkyyyyyddkkdyywydkkddyyyyykk...", "..kyyyyyddkk..kyywyk..kkddyyyyyk..",
                ".kyyyyddkk....kyywyk....kkddyyyyk.", ".kyyddkk......kyyyyk......kkddyyk.",
                ".kkkkk........kdyydk........kkkkk.", "...............kkkk...............",
            ], x: x, y: 106, palette: peel)
    }

    func spotlight(x: Int, strength: Double) {
        for i in 0..<56 {
            let w = 24 + i * 5 / 7
            block(x - w / 2, 63 + i, w, 1, 0xFFF2C4, opacity: 0.26 * strength)
        }
        oval(x, 118, 32, 2, 0xFFF2C4, 0.55 * strength)
    }

    func clapper(open: Double) {
        shadow(98, 32)
        block(97, 98, 34, 21, 0x2C2433)
        block(99, 100, 30, 17, 0x43374C)
        for i in 0..<5 {
            block(97 + i * 7, 93, 4, 5, 0xFFFFFF)
            block(101 + i * 7, 93, i == 4 ? 2 : 3, 5, 0x2C2433)
        }
        for i in 0..<34 { block(97 + i, 89 - Int(Double(i) * open / 4), 1, 4, i / 4 % 2 == 0 ? 0xFFFFFF : 0x2C2433) }
        block(101, 103, 14, 1, 0xFFA8C4)
        block(101, 107, 10, 1, 0xFFA8C4)
        block(101, 111, 12, 1, 0xFFA8C4)
    }

    func shades(y: Int) {
        let shades = ["kkkkkkkkkkkk", "kBLBBkkRpRRk", "kBBBBkkRRRRk", ".kkkk..kkkk."]
        sprite(
            shades, x: 12, y: y, palette: ["k": 0x2C1428, "B": 0x2459D8, "L": 0x8FD0FF, "R": 0xE0304E, "p": 0xFFA3A0])
    }

    func boulder(gap: Int) {
        shadow(88, 46)
        for i in 0..<20 {
            let width = 9 + i / 2
            let edge = gap + min(gap, i / 6)
            block(110 - edge - width, 99 + i, width, 1, i < 4 ? 0x9A93B8 : 0x6F6890)
            block(110 + edge, 99 + i, width, 1, 0x5B5479)
            if gap > 0 {
                block(110 - edge, 99 + i, 2, 1, 0xC9C3E0)
                block(108 + edge, 99 + i, 2, 1, 0xC9C3E0)
            }
        }
    }

    func cyberEgg(lift: Int, charge: Int) {
        shadow(100, 30)
        for dy in 0..<17 {
            let w = Int(14 * (1 - pow(Double(dy) / 18, 3)).squareRoot())
            block(115 - w, 102 + dy, w * 2 + 1, 1, 0xFFC98F)
            block(115 - w + 2, 102 + dy, max(1, w - 4), 1, 0xFFE6C4)
        }
        for i in 0..<14 { block(101 + i * 2, 101 + (i % 2) * 2, 2, 3, 0xFFE6C4) }
        if charge >= 1 { block(106, 109, 8, 1, 0x2F6BF0) }
        if charge >= 2 {
            block(113, 109, 1, 4, 0x2F6BF0)
            block(113, 113, 8, 1, 0x2F6BF0)
        }
        if charge >= 3 {
            block(120, 112, 3, 3, 0x7DEAFF)
            block(104, 108, 3, 3, 0x7DEAFF)
        }
        for dy in 0..<10 {
            let w = Int(13 * (1 - pow(Double(9 - dy) / 11, 2)).squareRoot())
            block(115 - w, 92 - lift + dy, w * 2 + 1, 1, dy < 3 ? 0xFFE6C4 : 0xFFC98F)
        }
        for i in 0..<13 where i % 2 == 0 { block(103 + i * 2, 102 - lift, 2, 2, 0xFFC98F) }
    }
}
