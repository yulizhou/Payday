import AppKit

/// Reopening from Finder must work even if macOS has hidden the menu item.
final class DashboardPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { close() }

    init(host: NSViewController, size: NSSize, screen: NSScreen?) {
        let frame = screen?.visibleFrame ?? NSRect(origin: .zero, size: size)
        let origin = NSPoint(x: max(frame.minX, frame.maxX - size.width - 12),
                             y: max(frame.minY, frame.maxY - size.height - 8))
        super.init(contentRect: NSRect(origin: origin, size: size),
                   styleMask: [.borderless], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        level = .floating
        hasShadow = true
        title = "Payday"
        host.view.wantsLayer = true
        host.view.layer?.cornerRadius = 18
        host.view.layer?.masksToBounds = true
        contentViewController = host
        setFrameOrigin(origin)
    }
}
