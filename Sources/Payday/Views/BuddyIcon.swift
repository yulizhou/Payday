import AppKit
import SwiftUI

/// Application and settings artwork. The smaller menu bar mark is drawn separately.
struct BuddyIcon: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: size.width / 64, y: size.height / 64)
            let tile = Path(roundedRect: CGRect(x: 5, y: 5, width: 54, height: 54),
                            cornerRadius: 12, style: .continuous)
            ctx.fill(tile, with: .linearGradient(Gradient(colors: [Color(hex: 0x213976), Color(hex: 0x227CA6),
                Color(hex: 0x54EBD3)]), startPoint: CGPoint(x: 29, y: 5), endPoint: CGPoint(x: 32, y: 59)))
            ctx.clip(to: tile)
            ctx.stroke(tile, with: .color(.white.opacity(0.28)), lineWidth: 1.5)
            let art = PixelArt(context: ctx)
            art.sparkle(31, 13, 3, 0xFFE998)
            art.sparkle(11, 33, 2)
            art.sparkle(53, 39, 2, 0xFFDF67)
            art.sparkle(14, 48, 1)
            art.sparkle(52, 27, 1)
            ctx.scaleBy(x: 2, y: 2)
            let p = PixelArt(context: ctx)
            p.sprite([
                "..kk..............kk..",
                ".kaak............kaak.",
                ".kaoak..........kaoak.",
                ".kaooak........kaooak.",
                ".kaopaakkkkkkkkaapoak.",
                ".koppoaaaaaaaaaaoppok.",
                ".koppooooowwoooooppok.",
                ".kooooooowwwwoooooook.",
                ".koooaaaoowwooaaaoook.",
                "kaooooooowwwwoooooooak",
                "koooowkoowwwwookwooook",
                "kooookkoowwwwookkooook",
                "ksooooowwwwwwwwooooosk",
                "ksoppwwwwkkkkwwwwpposk",
                ".kwwwwwwwwkkwwwwwwwwk.",
                ".kcwwwwwkwwwwkwwwwwck.",
                "..kkcwwwwkkkkwwwwckk..",
                "....kkccwwwwwwcckk....",
                "......kkkkkkkkkk......"
            ], x: 5, y: 6, palette: [
                "a": 0xFFCB63, "o": 0xFF9031, "s": 0xDF5924, "p": 0xFF7867,
                "w": 0xFFFBEB, "c": 0xFFD6AA, "k": 0x402439
            ])
            p.sprite([
                "..kkkk..", ".kyyyyk.",
                "kywwwwyk", "kywoowyk", "kywoowyk", "koyyyyok", ".kooook.", "..kkkk.."
            ], x: 12, y: 20, palette: ["k": 0x66332A, "y": 0xFFCC1C, "w": 0xFFFA95, "o": 0xF28A0C])
        }
    }
}
