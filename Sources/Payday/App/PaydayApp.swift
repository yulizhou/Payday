import AppKit
import SwiftUI
import PaydayCore

@main @MainActor
enum PaydayApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate(store: PaydayStore())
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSPopoverDelegate {
    private let store: PaydayStore

    init(store: PaydayStore) {
        self.store = store
    }

    private let popover = NSPopover()
    private var panel: DashboardPanel?
    private var dashboardClickMonitors: [Any] = []
    var dashboardView: NSView? {
        if popover.isShown { return popover.contentViewController?.view }
        if let panel, panel.isVisible { return panel.contentView }
        return nil
    }
    private var celebration: ClockOutPanel?
    private(set) var updateWindow: NSWindow?
    private var finishingInstall = false
    private(set) var settingsWindow: NSWindow?
    private(set) var statusMenu: NSMenu?
    private(set) var item: NSStatusItem!
    private var timer: Timer?
    private var amountPanel: AmountPanel?
    private var missedFrames = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        store.updates.onBeginInstall = { [weak self] in
            self?.statusMenu?.cancelTrackingWithoutAnimation()
            self?.statusMenu = nil
            self?.timer?.invalidate()
            self?.amountPanel?.orderOut(nil)
            self?.celebration?.close()
            self?.closeDashboard()
        }
        store.updates.onInstallReverted = { [weak self] in self?.schedule() }
        store.updates.onFinishInstall = { [weak self] in
            self?.finishingInstall = true
            NSApp.terminate(nil)
        }
        if CommandLine.arguments.contains("--updated") {
            store.updates.markUpdated()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.openUpdates(triggerCheck: false)
            }
        }
        installCommands()
        store.onClockOut = { [weak self] in self?.showCelebration(automatic: true) }
        installStatusItem()
        schedule()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(resume),
            name: NSWorkspace.didWakeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(resume),
            name: .NSSystemClockDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(resume),
            name: .NSSystemTimeZoneDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(checkHolidays),
            name: .NSCalendarDayChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(checkUpdatesIfDue),
            name: .NSCalendarDayChanged, object: nil)
        if store.snapshot == nil { openSettings() }
        if CommandLine.arguments.contains("--verify") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) { [weak self] in
                let bounds = self?.item.button?.window?.frame ?? .zero
                let screen = NSScreen.screens.first { $0.frame.contains(NSPoint(x: bounds.midX, y: bounds.midY)) }
                let onScreen = self?.item.isVisible == true && self?.item.button?.visibleRect.isEmpty == false && screen != nil
                let state = onScreen ? "on screen" : "no visible frame"
                let loaded = self?.store.snapshot != nil
                FileHandle.standardOutput.write(Data("Payday menu bar button: \(state), plan loaded: \(loaded)\n".utf8))
            }
        }
    }

    func installStatusItem() {
        // Provide an initial position near the clock. A user-dragged position takes precedence.
        UserDefaults.standard.register(defaults: ["NSStatusItem Preferred Position Item-0": 190.0])
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = MenuBarIcon.image()
            button.imagePosition = .imageOnly
            button.setAccessibilityIdentifier("Payday")
            button.setAccessibilityLabel("Payday")
            button.setAccessibilityCustomActions([
                NSAccessibilityCustomAction(name: "显示快捷菜单") { [weak self] in
                    self?.showMenu()
                    return self != nil
                }
            ])
            // One action on release. A second expanded-interface session can close the
            // menu or popover while AppKit is still processing the same click.
            button.target = self
            button.action = #selector(click)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        }
        popover.behavior = .transient
        popover.delegate = self
        store.onChange = { [weak self] in self?.refreshTitle() }
        refreshTitle()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openOverview()
        return true
    }

    @objc private func resume() {
        guard !store.updates.isInstalling else { return }
        store.update()
        schedule()
    }

    @objc private func checkHolidays() {
        guard !store.updates.isInstalling else { return }
        Task { [store] in
            await store.holidays.checkIfDue()
            guard !store.updates.isInstalling else { return }
            store.update()
        }
    }

    @objc private func checkUpdatesIfDue() {
        guard !CommandLine.arguments.contains("--verify") else { return }
        // Resuming the timer after rollback must not replace the error or backup path.
        if updateWindow != nil, case .failed = store.updates.phase { return }
        Task { [store] in await store.updates.checkIfDue() }
    }

    private func schedule() {
        guard !store.updates.isInstalling else { return }
        checkUpdatesIfDue()
        checkHolidays()
        timer?.invalidate()
        let next = floor(Date().timeIntervalSinceReferenceDate) + 1
        let pulse = Timer(fireAt: Date(timeIntervalSinceReferenceDate: next), interval: 1, target: self,
                          selector: #selector(tick), userInfo: nil, repeats: true)
        pulse.tolerance = 0.05
        RunLoop.main.add(pulse, forMode: .common)
        timer = pulse
    }

    @objc private func tick() {
        // Menu bar managers can deliberately hide the item. Keep its title unchanged.
        if store.showFloatingWhenHidden, store.snapshot?.phase == .working, item.button?.visibleRect.isEmpty == true {
            missedFrames = min(4, missedFrames + 1)
        } else {
            missedFrames = 0
        }
        store.update()
    }

    private func refreshTitle() {
        guard !store.updates.isInstalling else { return }
        guard let button = item.button else { return }
        let title = Display.menuTitle(store.snapshot, hidden: store.hidden)
        if button.title != title {
            button.title = title
            let position: NSControl.ImagePosition = title.isEmpty ? .imageOnly : .imageLeading
            if button.imagePosition != position { button.imagePosition = position }
        }
        let value = title.isEmpty ? (store.snapshot?.phase.label ?? "设置工资") : (store.hidden ? "金额已隐藏" : title + " 元")
        if button.accessibilityValue() as? String != value { button.setAccessibilityValue(value) }
        let help = store.snapshot.map { "Payday · " + $0.phase.label + " · 点击查看详情" } ?? "Payday · 设置你的月薪和作息"
        if button.toolTip != help { button.toolTip = help }
        if !title.isEmpty, store.showFloatingWhenHidden, missedFrames >= 4, dashboardView == nil, settingsWindow == nil, celebration == nil {
            if amountPanel == nil {
                amountPanel = AmountPanel { [weak self] in self?.showDashboard() }
            }
            amountPanel?.show(title)
        } else if amountPanel?.isVisible == true {
            amountPanel?.orderOut(nil)
        }
    }

    @objc private func click() {
        let event = NSApp.currentEvent
        handleStatusClick(event?.type, modifiers: event?.modifierFlags ?? [])
    }

    func handleStatusClick(_ type: NSEvent.EventType?, modifiers: NSEvent.ModifierFlags) {
        if store.updates.isInstalling { openUpdates(triggerCheck: false); return }
        if type == .rightMouseUp || modifiers.contains(.control) {
            showMenu(at: NSEvent.mouseLocation)
        } else if dashboardView != nil {
            closeDashboard()
        } else {
            openOverview()
        }
    }

    @objc private func openOverview() {
        if store.updates.isInstalling { openUpdates(triggerCheck: false); return }
        if store.snapshot == nil || settingsWindow != nil {
            openSettings()
        } else {
            showDashboard()
        }
    }

    private func showDashboard() {
        guard !store.updates.isInstalling else { return }
        guard let button = item.button, dashboardView == nil else { return }
        store.update()
        amountPanel?.orderOut(nil)
        let dashboard = Dashboard(store: store, showMenu: { [weak self] in self?.showDashboardMenu(below: $0) },
                                   celebrate: { [weak self] in self?.previewCelebration() })
        let host = NSHostingController(rootView: dashboard)
        let size = host.view.fittingSize
        host.view.setFrameSize(size)
        activateApp()
        if !button.isHiddenOrHasHiddenAncestor, !button.visibleRect.isEmpty {
            popover.contentViewController = host
            popover.contentSize = size
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            if popover.isShown {
                host.view.window?.makeKey()
                monitorDashboardClicks()
                return
            }
            popover.contentViewController = nil
        }
        // A hidden or crowded menu bar may not supply an anchor when reopening the app.
        let fallback = DashboardPanel(host: host, size: size, screen: button.window?.screen ?? NSScreen.main)
        panel = fallback
        fallback.delegate = self
        fallback.makeKeyAndOrderFront(nil)
        monitorDashboardClicks()
    }

    private func monitorDashboardClicks() {
        stopMonitoringDashboardClicks()
        let buttons: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        // Global monitors only see clicks delivered to other apps. Local clicks must
        // still reach their target, including the status button's mouse-up toggle.
        let outside = NSEvent.addGlobalMonitorForEvents(matching: buttons) { [weak self] _ in
            self?.dismissDashboardIfNeeded()
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: buttons) { [weak self] event in
            if let self, event.window !== dashboardView?.window, event.window !== item.button?.window {
                dismissDashboardIfNeeded()
            }
            return event
        }
        dashboardClickMonitors = [outside, local].compactMap { $0 }
    }

    private func stopMonitoringDashboardClicks() {
        dashboardClickMonitors.forEach { NSEvent.removeMonitor($0) }
        dashboardClickMonitors.removeAll()
    }

    private func dismissDashboardIfNeeded() {
        guard !dashboardClickMonitors.isEmpty else { return }
        // The status-bar shortcut menu is shown only after the dashboard closes.
        // Any menu still attached here belongs to the dashboard's "…" button.
        statusMenu?.cancelTrackingWithoutAnimation()
        statusMenu = nil
        closeDashboard()
    }

    func applicationDidResignActive(_ notification: Notification) {
        dismissDashboardIfNeeded()
    }

    func closeDashboard() {
        stopMonitoringDashboardClicks()
        if popover.isShown { popover.close() }
        panel?.close()
    }

    func windowDidResignKey(_ notification: Notification) {
        // A menu can take focus from the fallback panel without an outside click.
        if statusMenu == nil, let window = notification.object as? NSWindow, window === panel {
            dismissDashboardIfNeeded()
        }
    }

    func popoverWillClose(_ notification: Notification) {
        stopMonitoringDashboardClicks()
    }

    func popoverDidClose(_ notification: Notification) {
        if !popover.isShown {
            popover.contentViewController = nil
        }
    }

    private func activateApp() {
        // Cooperative NSApp.activate() does not activate an accessory app from a
        // status-bar click. Leaving the process inactive lets the first click inside
        // the dashboard trigger app activation mid-popUp and dismiss the "…" menu.
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func openSettings() {
        if store.updates.isInstalling { openUpdates(triggerCheck: false); return }
        closeDashboard()
        activateApp()
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            return
        }

        let settings = SettingsView(plan: store.snapshot?.plan, holidays: store.holidays,
                                    showFloating: store.showFloatingWhenHidden,
                                    celebrate: store.celebrateAtEnd, buddy: store.buddy,
                                    preview: { [weak self] in self?.showCelebration(automatic: false, buddy: $0) }) {
            [weak self] plan, showFloating, celebrate, buddy in
            guard let self else { return }
            store.showFloatingWhenHidden = showFloating
            store.celebrateAtEnd = celebrate
            store.buddy = buddy
            store.save(plan)
            settingsWindow?.close()
            DispatchQueue.main.async { [weak self] in self?.showDashboard() }
        } cancel: { [weak self] in self?.settingsWindow?.close() }

        let window = NSWindow(contentViewController: NSHostingController(rootView: settings))
        window.styleMask = [.titled, .closable]
        window.title = "Payday"
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        settingsWindow = window
        store.updates.settingsWindowOpen = true
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func checkForUpdates() { openUpdates() }

    func openUpdates(triggerCheck: Bool = true) {
        closeDashboard()
        activateApp()
        if updateWindow == nil {
            let view = UpdateView(updates: store.updates) { [weak self] in self?.updateWindow?.performClose(nil) }
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.styleMask = [.titled, .closable]
            window.title = "Payday 更新"
            window.titlebarAppearsTransparent = true
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            updateWindow = window
        }
        updateWindow?.makeKeyAndOrderFront(nil)
        if triggerCheck {
            Task { [store] in await store.updates.check() }
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender !== updateWindow || !store.updates.isInstalling
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if store.updates.isInstalling && !finishingInstall { return .terminateCancel }
        store.updates.terminateCleanup()
        return .terminateNow
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === celebration { celebration = nil }
        if window === settingsWindow {
            settingsWindow = nil
            store.updates.settingsWindowOpen = false
        }
        if window === updateWindow {
            store.updates.cancel()
            store.updates.cleanupStaging()
            updateWindow = nil
        }
        if window === panel {
            stopMonitoringDashboardClicks()
            panel = nil
        }
    }

    @objc private func previewCelebration() { showCelebration(automatic: false) }

    func showCelebration(automatic: Bool, buddy: Buddy? = nil) {
        guard !store.updates.isInstalling else { return }
        closeDashboard()
        celebration?.close()
        let party = ClockOutPanel(automatic: automatic, buddy: buddy ?? store.buddy)
        celebration = party
        party.delegate = self
        if automatic {
            party.orderFrontRegardless()
        } else {
            party.makeKeyAndOrderFront(nil)
        }
        party.monitorOutsideClicks()
    }

    @objc private func privacy() {
        guard !store.updates.isInstalling else { return }
        store.togglePrivacy()
    }
    @objc private func changeToday() {
        guard !store.updates.isInstalling else { return }
        store.toggleToday()
    }

    @objc private func chooseBuddy(_ item: NSMenuItem) {
        guard !store.updates.isInstalling else { return }
        if let buddy = item.representedObject as? Buddy { store.buddy = buddy }
    }

    func actionsMenu(includeOverview: Bool) -> NSMenu {
        let menu = NSMenu(title: "Payday")
        if includeOverview, store.snapshot != nil {
            if settingsWindow == nil {
                menu.addItem(withTitle: "查看今日收入", action: #selector(openOverview), keyEquivalent: "").target = self
            }
            menu.addItem(withTitle: store.hidden ? "显示金额" : "隐藏金额",
                         action: #selector(privacy), keyEquivalent: "").target = self
            menu.addItem(.separator())
        }
        menu.addItem(withTitle: "工资与作息…", action: #selector(openSettings), keyEquivalent: ",").target = self
        if let snapshot = store.snapshot, settingsWindow == nil {
            menu.addItem(withTitle: snapshot.overrideTitle, action: #selector(changeToday), keyEquivalent: "").target = self
        }
        if settingsWindow == nil {
            let buddies = NSMenu(title: "切换角色")
            for buddy in Buddy.allCases {
                let item = buddies.addItem(withTitle: buddy.menuTitle, action: #selector(chooseBuddy(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = buddy
                item.state = buddy == store.buddy ? .on : .off
                item.image = buddy.menuIcon
            }
            menu.addItem(withTitle: buddies.title, action: nil, keyEquivalent: "").submenu = buddies
        }
        menu.addItem(withTitle: "下班庆祝…", action: #selector(previewCelebration), keyEquivalent: "").target = self
        menu.addItem(.separator())
        let title = store.updates.newVersion.map { "更新到 \($0)…" } ?? "检查更新…"
        menu.addItem(withTitle: title, action: #selector(checkForUpdates), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出 Payday", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    private func showDashboardMenu(below button: CGRect) {
        guard statusMenu == nil, let view = dashboardView else { return }
        let menu = actionsMenu(includeOverview: false)
        let y = view.isFlipped ? button.maxY + 4 : view.bounds.maxY - button.maxY - 4
        present(menu, at: NSPoint(x: button.maxX - menu.size.width, y: y), in: view)
    }

    private func showMenu(at location: NSPoint? = nil) {
        guard statusMenu == nil, let button = item.button else { return }
        closeDashboard()
        // Keep the status button independent of NSMenu tracking. Pop up on the
        // clicked display, even if the button's backing window is on another one.
        let menu = actionsMenu(includeOverview: true)
        let edge = button.isFlipped ? button.bounds.maxY : button.bounds.minY
        let point = location ?? NSPoint(x: button.bounds.minX, y: edge)
        present(menu, at: point, in: location == nil ? button : nil)
    }

    private func present(_ menu: NSMenu, at point: NSPoint, in view: NSView?) {
        statusMenu = menu
        DispatchQueue.main.async { [weak self] in
            guard let self, self.statusMenu === menu else { return }
            let dashboard = view === self.dashboardView ? view?.window : nil
            let before = dashboard.map { _ in Self.mouseDownCount }
            let selected = menu.popUp(positioning: nil, at: point, in: view)
            guard self.statusMenu === menu else { return }
            self.statusMenu = nil

            // NSMenu's nested event loop can consume a click before either monitor
            // sees it. A changed count distinguishes a click from Escape or cancellation.
            if !selected, let dashboard, dashboard === self.dashboardView?.window,
               let before, before != Self.mouseDownCount,
               !dashboard.frame.contains(NSEvent.mouseLocation) {
                self.closeDashboard()
            }
        }
    }

    private static var mouseDownCount: UInt32 {
        [CGEventType.leftMouseDown, .rightMouseDown, .otherMouseDown].reduce(0) {
            $0 &+ CGEventSource.counterForEventType(.combinedSessionState, eventType: $1)
        }
    }

    /// Accessory apps need an Edit menu for the standard text field shortcuts.
    private func installCommands() {
        let main = NSMenu()
        let appMenu = NSMenu()
        main.addItem(withTitle: "Payday", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "工资与作息…", action: #selector(openSettings), keyEquivalent: ",").target = self
        appMenu.addItem(withTitle: "检查更新…", action: #selector(checkForUpdates), keyEquivalent: "").target = self
        appMenu.addItem(withTitle: "退出 Payday", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "编辑")
        main.addItem(withTitle: "编辑", action: nil, keyEquivalent: "").submenu = edit
        for (name, selector, key) in [("撤销", "undo:", "z"), ("重做", "redo:", "Z"),
                                       ("剪切", "cut:", "x"), ("复制", "copy:", "c"),
                                       ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")] {
            edit.addItem(withTitle: name, action: NSSelectorFromString(selector), keyEquivalent: key)
        }
        NSApp.mainMenu = main
    }
}
