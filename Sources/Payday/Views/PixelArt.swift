import SwiftUI

extension Color {
    init(hex value: Int) {
        self.init(.sRGB, red: Double(value >> 16 & 255) / 255,
                  green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }
}

/// Integer coordinates keep the landscape and sprites aligned to the same pixel grid.
struct PixelArt {
    var context: GraphicsContext

    // Disable anti-aliasing at >= 1 pt per cell so adjacent pixels never show seams at fractional scales,
    // while keeping smooth downsampling when icons are rendered below 1 pt per cell (e.g. 16x16@1x).
    private var fillStyle: FillStyle {
        let scale = min(abs(context.transform.a), abs(context.transform.d))
        return FillStyle(antialiased: scale < 1)
    }

    func block(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Int, opacity: Double = 1) {
        let rect = CGRect(x: x, y: y, width: w, height: h)
        context.fill(Path(rect), with: .color(Color(hex: color).opacity(opacity)), style: fillStyle)
    }

    func sprite(_ rows: [String], x: Int, y: Int, palette: [Character: Int]) {
        var paths: [Int: Path] = [:]
        var order: [Int] = []
        for (dy, row) in rows.enumerated() {
            let pixels = Array(row)
            var dx = 0
            while dx < pixels.count {
                guard let color = palette[pixels[dx]] else { dx += 1; continue }
                var end = dx + 1
                while end < pixels.count && palette[pixels[end]] == color { end += 1 }
                if paths[color] == nil { order.append(color) }
                paths[color, default: Path()].addRect(CGRect(x: x + dx, y: y + dy, width: end - dx, height: 1))
                dx = end
            }
        }
        let style = fillStyle
        for color in order {
            context.fill(paths[color]!, with: .color(Color(hex: color)), style: style)
        }
    }

    func sparkle(_ x: Int, _ y: Int, _ size: Int, _ color: Int = 0xFFFEDE) {
        block(x, y - size, 1, size * 2 + 1, color)
        block(x - size, y, size * 2 + 1, 1, color)
        if size > 2 { block(x - 1, y - 1, 3, 3, color) }
    }

    func coin(x: Int, y: Int) {
        sprite([
            "...ooooo...", ".ooyyyyyo..", ".oywwwwyyo.", "oywwyyyysso", "oywyyoyyyso",
            "oywyyoyyyso", "oywyyoyyyso", "oyyyyoyyyso", "oyyyyyyysso", ".oyyyyysso.",
            "..ossssss..", "...ooooo..."
        ], x: x, y: y, palette: ["o": 0xBA601B, "y": 0xFFCE26, "w": 0xFFF8A6, "s": 0xF69718])
    }

    func heart(x: Int, y: Int) {
        sprite([".rr.rr.", "rwwrrrr", "rwrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."],
               x: x, y: y, palette: ["r": 0xFF5462, "w": 0xFFBAB5])
    }

    // A 32 x 24 sprite with independently animated tail, paws, face and scarf.
    func dog(x: Int, y: Int, step: Int, sleeping: Bool, blink: Bool) {
        let palette: [Character: Int] = [
            "k": 0x4E2E32, "o": 0xF79030, "s": 0xD96624, "a": 0xFFB64D,
            "w": 0xFFFCED, "c": 0xF5D6AD, "p": 0xFF8978, "r": 0xE94443, "d": 0x962E38
        ]
        let wag = step == 1 || step == 2
        sprite([
            ".kkk...", "kwwwkk.", "kwwaook", "kwoossk", ".koossk", "..kosk.", "...kk.."
        ], x: x, y: y + (sleeping ? 15 : (wag ? 9 : 11)), palette: palette)
        let legs = sleeping ? [
            "....kwwwwck....kwwwwwk......", ".....kkkkk......kkkkk......."
        ] : (step % 2 == 0 ? [
            ".....kcckkwwk...kck..kwwk...", ".....kkk.kwwk...kkk..kwwk...", "..........kk..........kk...."
        ] : [
            "....kwwkk.kck....kck..kwwk..", "...kwwk...kk....kcck...kwwk.", "....kk...........kk.....kk.."
        ])
        sprite(legs, x: x, y: y + (sleeping ? 22 : 21), palette: palette)
        sprite([
            ".........kkkkkkkkkkk........", ".......kkaaaaaaooooskk......",
            "......kaooooooooooosssk.....", ".....kaooooooooooosssssk....",
            ".....koooooooooooosssssk....", "....koooooooossooowwwwwk....",
            "....koooooooossswwwwwwwk....", "....ksoooooosswwwwwwwwk.....",
            ".....ksssoosswwwwwwwck......", "......kkkkkkkkkkkkkkk......."
        ], x: x, y: y + (sleeping ? 13 : 11), palette: palette)
        if !sleeping {
            sprite([
                "kk...kkkkkkk...", "krkkkrrrrrrrkk.", ".krrrrdddrrrrrk", "krrrkk...kkrrk.", "kkk........kk.."
            ], x: x + 9, y: y + 12 + (wag ? 1 : 0), palette: palette)
        }
        let headY = y + (sleeping ? 7 : 0)
        let headX = x + 13
        sprite([
            "..kk.........kk....",
            ".kaak.......kaak...",
            ".kaoak.....kaoak...",
            ".kopookkkkkoopok...",
            ".koppoaaaaaoopok...",
            ".kooooooowooooook..",
            ".kaooooowwwooooook.",
            "kaooawooowoooaaoook",
            "kooooooowwwooooosok",
            "koooooowwwwwooooosk",
            "ksoooowwwwwwwwoossk",
            "ksoppwwwwwkkwwwppsk",
            ".kwwwwwwwkkkkwwwwk.",
            ".kcwwwwwkwwwwkwwwk.",
            "..kcwwwwwkppkwwwk..",
            "...kkccwwwkkwwwk...",
            ".....kkkkkkkkkk...."
        ], x: headX, y: headY, palette: palette)
        for eye in [5, 14] {
            block(headX + eye, headY + 9, 2, 1, 0x392833)
            if !blink && !sleeping {
                block(headX + eye, headY + 8, 2, 3, 0x392833)
                block(headX + eye, headY + 8, 1, 1, 0xFFFFFF)
            } else {
                block(headX + eye - 1, headY + 8, 1, 1, 0x392833)
            }
        }
        if sleeping {
            block(headX + 7, headY + 13, 7, 3, 0xFFFCED)
            block(headX + 9, headY + 14, 3, 1, 0x4E2E32)
        }
    }
}
