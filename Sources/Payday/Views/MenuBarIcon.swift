import AppKit

enum MenuBarIcon {
    /// A single open stroke for the dial, with a small glint at two o'clock.
    static func image() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let dial = NSBezierPath()
            dial.lineWidth = 1.65
            dial.lineCapStyle = .round
            dial.lineJoinStyle = .round
            let center = NSPoint(x: 8.4, y: 8.4)
            dial.appendArc(withCenter: center, radius: 7.15, startAngle: 85, endAngle: 365)
            dial.move(to: NSPoint(x: center.x, y: 12.4))
            dial.line(to: center)
            dial.line(to: NSPoint(x: 11.25, y: 6.65))
            dial.stroke()

            let star = NSBezierPath()
            star.move(to: NSPoint(x: 14.35, y: 17.75))
            star.curve(to: NSPoint(x: 17.75, y: 14.35), controlPoint1: NSPoint(x: 15, y: 15.1), controlPoint2: NSPoint(x: 15.1, y: 15))
            star.curve(to: NSPoint(x: 14.35, y: 10.95), controlPoint1: NSPoint(x: 15.1, y: 13.7), controlPoint2: NSPoint(x: 15, y: 13.6))
            star.curve(to: NSPoint(x: 10.95, y: 14.35), controlPoint1: NSPoint(x: 13.7, y: 13.6), controlPoint2: NSPoint(x: 13.6, y: 13.7))
            star.curve(to: NSPoint(x: 14.35, y: 17.75), controlPoint1: NSPoint(x: 13.6, y: 15), controlPoint2: NSPoint(x: 13.7, y: 15.1))
            star.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Payday"
        return image
    }
}
