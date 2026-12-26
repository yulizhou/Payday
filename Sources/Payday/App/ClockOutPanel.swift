import SwiftUI
import AppKit

/// Keep an automatic celebration out of the keyboard focus chain.
@MainActor
final class ClockOutPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { close() }

    init(automatic: Bool, buddy: Buddy = .corgi) {
        let size = CGSize(width: 432, height: 322)
        let screen = NSScreen.main?.visibleFrame ?? NSRect(origin: .zero, size: size)
        let point = NSPoint(x: screen.maxX - size.width - 16, y: screen.maxY - size.height - 12)
        super.init(contentRect: NSRect(origin: point, size: size), styleMask: [.nonactivatingPanel, .borderless],
                   backing: .buffered, defer: false)
        title = "Payday · 下班啦"
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        level = .floating
        becomesKeyOnlyIfNeeded = true
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        let view = ClockOutView(automatic: automatic, buddy: buddy, close: { [weak self] in self?.close() })
        contentView = NSHostingView(rootView: view)
        setFrameOrigin(point)
    }
}
