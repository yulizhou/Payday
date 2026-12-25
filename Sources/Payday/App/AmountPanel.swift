import AppKit

/// A draggable button for displays where the system cannot fit another status item.
final class AmountPanel: NSPanel {
    private let pill = AmountPill()
    private var positioned = false

    init(open: @escaping () -> Void) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 90, height: 30),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .floating
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .ignoresCycle]
        title = "Payday 今日收入"
        pill.open = open
        contentView = pill
    }

    func show(_ title: String) {
        guard let screen = screen ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        pill.setTitle(title)
        let width = max(84, ceil(pill.label.intrinsicContentSize.width) + 30)
        if !positioned || width != frame.width || !area.contains(frame) {
            let right = positioned ? frame.maxX : area.maxX - 12
            let top = positioned ? frame.maxY : area.maxY - 8
            let x = max(area.minX, min(right, area.maxX) - width)
            let y = max(area.minY, min(top, area.maxY) - 30)
            setFrame(NSRect(x: x, y: y, width: width, height: 30), display: true)
            positioned = true
        }
        if !isVisible { orderFrontRegardless() }
    }
}

private final class AmountPill: NSVisualEffectView {
    let label = NSTextField(labelWithString: "")
    var open: (() -> Void)?
    private var start = NSPoint.zero
    private var origin = NSPoint.zero
    private var dragged = false

    init() {
        super.init(frame: .zero)
        material = .popover
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 15
        layer?.masksToBounds = true
        toolTip = "点击查看今日收入，拖动可移动位置"
        label.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        label.textColor = .labelColor
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([label.centerXAnchor.constraint(equalTo: centerXAnchor),
                                     label.centerYAnchor.constraint(equalTo: centerYAnchor)])
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    required init?(coder: NSCoder) { nil }

    func setTitle(_ text: String) {
        guard label.stringValue != text else { return }
        label.stringValue = text
        setAccessibilityLabel("Payday " + text)
    }

    override func accessibilityPerformPress() -> Bool { open?(); return true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { bounds.contains(point) ? self : nil }
    override func mouseDown(with event: NSEvent) {
        start = NSEvent.mouseLocation
        origin = window?.frame.origin ?? .zero
        dragged = false
    }
    override func mouseDragged(with event: NSEvent) {
        let point = NSEvent.mouseLocation
        let dx = point.x - start.x, dy = point.y - start.y
        guard dragged || abs(dx) + abs(dy) > 3 else { return }
        dragged = true
        window?.setFrameOrigin(NSPoint(x: origin.x + dx, y: origin.y + dy))
    }
    override func mouseUp(with event: NSEvent) {
        if !dragged { open?() }
    }
}
