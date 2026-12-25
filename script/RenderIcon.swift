import AppKit
import SwiftUI

@main @MainActor
enum RenderIcon {
    static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for size in [16, 32, 128, 256, 512] {
            for scale in 1...2 {
                let pixels = CGFloat(size * scale)
                let renderer = ImageRenderer(content: BuddyIcon().frame(width: pixels, height: pixels))
                guard let image = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { fatalError("Cannot render icon") }
                let suffix = scale == 1 ? "" : "@2x"
                try png.write(to: folder.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
            }
        }
    }
}
