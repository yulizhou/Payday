import AppKit
import SwiftUI
import XCTest
import PaydayCore
@testable import Payday

final class PaydayAppTests: XCTestCase {
    @MainActor
    func testFloatingAmountRequiresOptIn() throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(PaydayStore(defaults: defaults).showFloatingWhenHidden)
        defaults.set(false, forKey: "disableFloatingAmount")
        let store = PaydayStore(defaults: defaults)
        XCTAssertFalse(store.showFloatingWhenHidden)
        store.showFloatingWhenHidden = true
        XCTAssertTrue(PaydayStore(defaults: defaults).showFloatingWhenHidden)
        store.showFloatingWhenHidden = false
        XCTAssertFalse(PaydayStore(defaults: defaults).showFloatingWhenHidden)
    }

    func testSubcentTicksAreVisible() {
        let calendar = Calendar(identifier: .gregorian)
        var plan = PayPlan()
        plan.monthly = 4600
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 9))!
        let titles = (0...4).map { offset in
            Display.earnings(PaySnapshot(plan: plan, now: start.addingTimeInterval(Double(offset))))
        }
        XCTAssertEqual(titles, ["0.000", "0.007", "0.014", "0.021", "0.028"])
    }

    @MainActor
    func testLegacyTakeHomeKeepsDisplayedEarningsUntilSalaryIsEdited() throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacy = """
        {"monthly":30000,"actualMonthly":23000,"weekdays":[2,3,4,5,6],"start":540,"end":1080,
         "lunchEnabled":true,"lunchStart":720,"lunchEnd":780,"exceptions":{}}
        """
        defaults.set(Data(legacy.utf8), forKey: "payPlan")
        let now = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10))!
        let store = PaydayStore(defaults: defaults, now: now)
        let snapshot = try XCTUnwrap(store.snapshot)
        XCTAssertEqual(snapshot.plan.monthly, 23_000)
        XCTAssertEqual(Display.menuTitle(snapshot, hidden: false), "¥125.00")
        XCTAssertEqual(Display.earnings(snapshot), "125.00")
        var edited = snapshot.plan
        edited.monthly = 46_000
        store.save(edited)
        let reopened = try XCTUnwrap(PaydayStore(defaults: defaults, now: now).snapshot)
        XCTAssertEqual(reopened.plan, edited)
        XCTAssertEqual(Display.earnings(reopened), "250.00")
    }

    func testOnlyShowMoneyWhileWorking() {
        var plan = PayPlan()
        plan.monthly = 21_000
        func title(_ day: Int, _ hour: Int, hidden: Bool = false) -> String {
            let now = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour))!
            return Display.menuTitle(PaySnapshot(plan: plan, now: now), hidden: hidden)
        }
        XCTAssertEqual(Display.menuTitle(nil, hidden: false), "")
        XCTAssertEqual(title(1, 10), "")
        XCTAssertEqual(title(4, 8), "")
        XCTAssertEqual(title(4, 9), "¥0.00")
        XCTAssertEqual(title(4, 12, hidden: true), "")
        XCTAssertEqual(title(4, 13), "¥375.00")
        XCTAssertEqual(title(4, 18), "")
        XCTAssertEqual(title(9, 10), "")
        XCTAssertEqual(title(31, 10), "¥125.00")
        plan.exceptions[20270131] = false
        XCTAssertEqual(title(31, 10), "")
        plan.weekdays = PayPlan.singleWeekend
        XCTAssertEqual(title(9, 10), "¥109.38")
        XCTAssertEqual(title(10, 10), "")
    }

    @MainActor
    func testMonthlyRatesRollOverWithoutReopeningSettings() throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let calendar = Calendar(identifier: .gregorian)
        let december = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23))!
        let store = PaydayStore(defaults: defaults, now: december)
        var plan = PayPlan()
        plan.monthly = 21_000
        store.save(plan)
        store.update(now: december)
        XCTAssertEqual(store.snapshot?.divisor, 23)

        store.update(now: december.addingTimeInterval(3600))
        let january = try XCTUnwrap(store.snapshot)
        XCTAssertEqual(january.phase, .dayOff)
        XCTAssertEqual(january.divisor, 21)
        XCTAssertEqual(january.daily, 1000)
        XCTAssertEqual(Display.payDays(month: january.month, count: january.scheduledDays), "1 月计薪日 21 天")
        XCTAssertEqual(Display.scheduleBreakdown(january.dayCounts), "原定上班 21 天 − 休假 1 天 + 补班 1 天")

        store.update(now: calendar.date(from: DateComponents(year: 2027, month: 2, day: 1, hour: 10))!)
        XCTAssertEqual(store.snapshot?.divisor, 15)
        XCTAssertEqual(store.snapshot?.daily, 1400)
        XCTAssertEqual(store.snapshot?.earned, 175)
    }

    @MainActor
    func testLegacySuggestedDaysBecomeAutomaticButExplicitOverridesSurvive() throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let now = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2027, month: 1, day: 4))!
        var plan = PayPlan()
        plan.monthly = 21_000
        plan.exceptions[20270131] = false
        for week in [PayPlan.doubleWeekend, PayPlan.singleWeekend, [2, 3, 4, 5]] {
            plan.weekdays = week
            plan.fixedDays = plan.suggestedDays
            try defaults.set(JSONEncoder().encode(plan), forKey: "payPlan")
            var expected = plan
            expected.fixedDays = nil
            XCTAssertEqual(PaydayStore(defaults: defaults, now: now).snapshot?.plan, expected)
        }
        plan.weekdays = PayPlan.doubleWeekend
        plan.fixedDays = 22.5
        try defaults.set(JSONEncoder().encode(plan), forKey: "payPlan")
        let store = PaydayStore(defaults: defaults, now: now)
        XCTAssertEqual(store.snapshot?.divisor, 22.5)

        plan.fixedDays = 21.75
        store.save(plan)
        let saved = try XCTUnwrap(PaydayStore(defaults: defaults, now: now).snapshot)
        XCTAssertEqual(saved.scheduledDays, 20)
        XCTAssertEqual(saved.divisor, 21.75)
    }

    @MainActor
    func testMenuIconPreview() throws {
        let icon = MenuBarIcon.image()
        XCTAssertTrue(icon.isTemplate)
        XCTAssertEqual(icon.accessibilityDescription, "Payday")
        XCTAssertEqual(icon.size, NSSize(width: 18, height: 18))
        guard let output = ProcessInfo.processInfo.environment["PAYDAY_PREVIEWS"] else { return }
        var plan = PayPlan()
        plan.monthly = 21750
        func sample(_ hour: Int) -> some View {
            let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 25, hour: hour, minute: 28, second: 32))!
            let title = Display.menuTitle(PaySnapshot(plan: plan, now: date), hidden: false)
            return HStack(spacing: 4) {
                Image(nsImage: icon).renderingMode(.template)
                if !title.isEmpty { Text(title).font(.system(size: 13, weight: .medium)).monospacedDigit() }
            }.frame(width: 126, height: 38)
        }
        let preview = HStack(spacing: 0) {
            sample(11).foregroundStyle(.black).background(Color(white: 0.94))
            sample(12).foregroundStyle(.white).background(Color(white: 0.16))
        }.clipShape(RoundedRectangle(cornerRadius: 9))
        let renderer = ImageRenderer(content: preview)
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.cgImage)
        let png = try XCTUnwrap(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        let dir = URL(fileURLWithPath: output, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try png.write(to: dir.appendingPathComponent("menu-bar.png"))
    }

    @MainActor
    func testPersistenceAndPrivacy() throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PaydayStore(defaults: defaults)
        XCTAssertNil(store.snapshot)
        var plan = PayPlan()
        plan.monthly = 18_500
        store.save(plan)
        XCTAssertEqual(PaydayStore(defaults: defaults).snapshot?.plan, plan)
        store.togglePrivacy()
        store.toggleToday()
        let restored = PaydayStore(defaults: defaults)
        XCTAssertEqual(restored.snapshot?.plan.monthly, 18_500)
        XCTAssertTrue(restored.hidden)
        XCTAssertEqual(restored.snapshot?.plan.exceptions.count, 1)
        restored.toggleToday()
        XCTAssertEqual(restored.snapshot?.plan, plan)
    }

    @MainActor
    func testSettingsSingleMonthlyAmount() throws {
        guard let output = ProcessInfo.processInfo.environment["PAYDAY_PREVIEWS"] else {
            throw XCTSkip("Requires a desktop session.")
        }
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PaydayStore(defaults: defaults)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        func settle() { RunLoop.main.run(until: Date().addingTimeInterval(0.15)) }

        let directory = URL(fileURLWithPath: output, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        func edit(_ field: NSTextField, _ value: String) throws {
            field.selectText(nil)
            settle()
            let editor = try XCTUnwrap(field.currentEditor() as? NSTextView)
            XCTAssertTrue(field.window?.firstResponder === editor)
            editor.selectAll(nil)
            if value.isEmpty { editor.deleteBackward(nil) }
            else { editor.insertText(value, replacementRange: editor.selectedRange()) }
            settle()
            XCTAssertTrue(field.currentEditor() === editor)
            XCTAssertEqual(editor.string, value)
        }

        func capture(_ window: NSWindow, _ name: String, button: AnyObject) throws {
            let view = try XCTUnwrap(window.contentView)
            let screen = try XCTUnwrap(window.screen)
            print("\(name) window \(window.frame.size), content \(view.bounds.size), visible screen \(screen.visibleFrame.size)")
            XCTAssertTrue(screen.visibleFrame.contains(window.frame))
            XCTAssertTrue(window.convertToScreen(view.convert(view.bounds, to: nil)).contains(button.accessibilityFrame()))
            let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let srgb = try XCTUnwrap(bitmap.converting(to: .sRGB, renderingIntent: .default))
            let png = try XCTUnwrap(srgb.representation(using: .png, properties: [:]))
            try png.write(to: directory.appendingPathComponent(name + ".png"))
        }

        func checkCalendar(_ window: NSWindow) throws {
            func button(_ title: String, in window: NSWindow) throws -> AnyObject {
                let children = try XCTUnwrap(window.contentView?.accessibilityChildren())
                return try XCTUnwrap(children.first { ($0 as AnyObject).accessibilityLabel?() == title }) as AnyObject
            }
            XCTAssertTrue(try button("休假与补班…", in: window).accessibilityPerformPress())
            RunLoop.main.run(until: Date().addingTimeInterval(0.45))
            let sheet = try XCTUnwrap(window.attachedSheet)
            XCTAssertTrue(try button("下个月", in: sheet).accessibilityPerformPress())
            settle()
            let done = try button("完成", in: sheet)
            try capture(sheet, "calendar-next-month", button: done)
            XCTAssertTrue(done.accessibilityPerformPress())
            RunLoop.main.run(until: Date().addingTimeInterval(0.45))
            XCTAssertNil(window.attachedSheet)
        }

        func open(_ plan: PayPlan?, pressReturn: Bool = false,
                  _ interact: (NSWindow, NSTextField, AnyObject) throws -> Void) throws -> PayPlan {
            var saved: PayPlan?
            let settings = SettingsView(plan: plan, holidays: store.holidays, showFloating: false,
                                        celebrate: true, buddy: .deepSeek, preview: { _ in }, save: { plan, _, _, _ in
                saved = plan
                store.save(plan)
            }, cancel: {})
            let window = NSWindow(contentViewController: NSHostingController(rootView: settings))
            window.styleMask = [.titled, .closable]
            window.title = "Payday"
            window.titlebarAppearsTransparent = true
            window.isReleasedWhenClosed = false
            window.center()
            app.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            defer { window.close() }
            let view = try XCTUnwrap(window.contentView)
            // SwiftUI builds the accessibility tree lazily.
            settle()
            let deadline = Date().addingTimeInterval(2)
            while view.accessibilityChildren()?.isEmpty != false && Date() < deadline { settle() }
            settle()
            let children = try XCTUnwrap(view.accessibilityChildren())
            let fields = children.compactMap { $0 as? NSTextFieldCell }
            XCTAssertFalse(fields.contains { $0.accessibilityLabel() == "实际每月到手，元" })
            let salary = try XCTUnwrap(fields.first { $0.accessibilityLabel() == "月薪，元" }?.controlView as? NSTextField)
            let label = plan == nil ? "开始计薪" : "保存"
            let button = try XCTUnwrap(children.last { ($0 as AnyObject).accessibilityLabel?() == label }) as AnyObject
            try interact(window, salary, button)
            XCTAssertNil(saved)
            XCTAssertTrue(button.isAccessibilityEnabled())
            if pressReturn {
                let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36))
                XCTAssertTrue(window.performKeyEquivalent(with: event))
            } else {
                XCTAssertTrue(button.accessibilityPerformPress())
            }
            settle()
            let result = try XCTUnwrap(saved)
            XCTAssertEqual(PaydayStore(defaults: defaults).snapshot?.plan, result)
            return result
        }

        let initial = try open(nil) { _, salary, button in
            XCTAssertFalse(button.isAccessibilityEnabled())
            try edit(salary, "30000")
        }
        XCTAssertEqual(initial.monthly, 30_000)
        XCTAssertNil(initial.fixedDays)

        let edited = try open(initial, pressReturn: true) { window, salary, button in
            XCTAssertEqual(salary.stringValue, "30000")
            try capture(window, "settings", button: button)
            try checkCalendar(window)
            try edit(salary, "21750.25")
        }
        XCTAssertEqual(edited.monthly, 21_750.25)
        let snapshot = try XCTUnwrap(store.snapshot)
        let daily = Decimal(21_750.25) / Decimal(snapshot.scheduledDays)
        XCTAssertEqual(snapshot.daily, daily)
        XCTAssertEqual(snapshot.hourly, daily * 3600 / Decimal(edited.workSeconds))

        var custom = edited
        custom.weekdays = [2, 3, 4, 5, 7]
        let higher = try open(custom) { window, salary, button in
            XCTAssertEqual(salary.stringValue, "21750.25")
            try capture(window, "settings-custom", button: button)
            for invalid in ["", "abc", "0", "1.001"] {
                try edit(salary, invalid)
                XCTAssertFalse(button.isAccessibilityEnabled())
            }
            try edit(salary, "35000")
        }
        XCTAssertEqual(higher.monthly, 35_000)
    }

    @MainActor
    func testCelebrationDismissal() throws {
        guard ProcessInfo.processInfo.environment["PAYDAY_PREVIEWS"] != nil else {
            throw XCTSkip("Requires a desktop session.")
        }
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let delegate = AppDelegate(store: PaydayStore(defaults: defaults))
        let receiver = ClickReceiver()
        let target = receiver.showPanel()
        defer { target.close() }

        func show(automatic: Bool) throws -> ClockOutPanel {
            delegate.showCelebration(automatic: automatic)
            let party = try XCTUnwrap(app.windows.first { $0 is ClockOutPanel && $0.isVisible } as? ClockOutPanel)
            XCTAssertEqual(party.clickMonitors.count, 2)
            return party
        }
        for automatic in [true, false] {
            let party = try show(automatic: automatic)
            defer { if party.isVisible { party.close() } }
            if automatic { XCTAssertFalse(party.isKeyWindow) }
            // Releasing the opening click and interacting with the card must leave it visible.
            try sendMouse(.leftMouseUp, to: target)
            try click(party)
            try click(party, at: NSPoint(x: 120, y: 170))
            XCTAssertTrue(party.isVisible)
            try click(target, right: !automatic)
            XCTAssertFalse(party.isVisible, "Outside click, automatic: \(automatic)")
            XCTAssertTrue(party.clickMonitors.isEmpty)
        }
        XCTAssertEqual(receiver.clicks, [.leftMouseDown, .rightMouseDown])

        weak var replaced: ClockOutPanel?
        try autoreleasepool {
            let automatic = try show(automatic: true)
            replaced = automatic
            let preview = try show(automatic: false)
            XCTAssertFalse(automatic.isVisible)
            XCTAssertTrue(automatic.clickMonitors.isEmpty)
            XCTAssertTrue(preview.isVisible)
            let escape = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: preview.windowNumber, context: nil,
                characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53))
            app.sendEvent(escape)
            XCTAssertFalse(preview.isVisible)
            XCTAssertTrue(preview.clickMonitors.isEmpty)
        }
        let deadline = Date().addingTimeInterval(2)
        while replaced != nil && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.025))
        }
        XCTAssertNil(replaced)

        let reopened = try show(automatic: false)
        defer { if reopened.isVisible { reopened.close() } }
        try click(reopened, at: NSPoint(x: reopened.frame.width - 24, y: reopened.frame.height - 24))
        XCTAssertFalse(reopened.isVisible)
        XCTAssertTrue(reopened.clickMonitors.isEmpty)
    }

    @MainActor
    func testDashboardDismissal() throws {
        guard ProcessInfo.processInfo.environment["PAYDAY_PREVIEWS"] != nil else {
            throw XCTSkip("Requires a desktop session.")
        }
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PaydayStore(defaults: defaults)
        var plan = PayPlan()
        plan.monthly = 21750
        store.save(plan)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let delegate = AppDelegate(store: store)
        delegate.installStatusItem()

        // A panel that doesn't take key focus reproduces the missed outside click.
        let receiver = ClickReceiver()
        let target = receiver.showPanel()
        defer {
            target.close()
            delegate.closeDashboard()
            NSStatusBar.system.removeStatusItem(delegate.item)
        }

        func openDashboard() throws -> NSWindow {
            XCTAssertTrue(delegate.applicationShouldHandleReopen(app, hasVisibleWindows: false))
            RunLoop.main.run(until: Date().addingTimeInterval(0.55))
            return try XCTUnwrap(delegate.dashboardView?.window)
        }
        func waitForClose() {
            let deadline = Date().addingTimeInterval(2)
            while delegate.dashboardView != nil && Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.025))
            }
            XCTAssertNil(delegate.dashboardView)
        }
        for hidden in [false, true] {
            delegate.item.button?.isHidden = hidden
            let window = try openDashboard()
            if hidden { XCTAssertTrue(window is DashboardPanel) }
            try click(window)
            RunLoop.main.run(until: Date().addingTimeInterval(0.65))
            XCTAssertTrue(delegate.dashboardView?.window === window)
            try click(target, right: hidden)
            waitForClose()
        }
        XCTAssertEqual(receiver.clicks, [.leftMouseDown, .rightMouseDown])

        // A single click outside while the native menu is tracking must dismiss both.
        for hidden in [false, true] {
            delegate.item.button?.isHidden = hidden
            _ = try openDashboard()
            let menu = try openDashboardMenu(delegate)
            let observation = MenuObservation()
            menu.delegate = observation
            let outside = Timer(timeInterval: 0.35, repeats: false) { _ in
                MainActor.assumeIsolated {
                    XCTAssertTrue(observation.isOpen, "Menu closed before test click, hidden status button: \(hidden)")
                    do { try click(target, right: hidden) }
                    catch { XCTFail("Could not send outside click: \(error)") }
                    // Avoid leaving a blocking menu open if the assertion fails.
                    XCTAssertNil(delegate.statusMenu)
                    delegate.statusMenu?.cancelTrackingWithoutAnimation()
                }
            }
            RunLoop.main.add(outside, forMode: .common)
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            XCTAssertEqual(observation.opens, 1)
            XCTAssertFalse(observation.isOpen)
            waitForClose()
        }
        XCTAssertEqual(receiver.clicks, [.leftMouseDown, .rightMouseDown, .leftMouseDown, .rightMouseDown])
        _ = try openDashboard()
        delegate.applicationDidResignActive(Notification(name: NSApplication.didResignActiveNotification))
        waitForClose()
        XCTAssertEqual(store.snapshot?.plan, plan)
    }

    @MainActor
    func testUpdateMenuTitle() throws {
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for version in [nil, "99.1.0"] {
            defaults.set(version, forKey: "availableVersion")
            let delegate = AppDelegate(store: PaydayStore(defaults: defaults))
            for overview in [true, false] {
                let titles = delegate.actionsMenu(includeOverview: overview).items.filter { !$0.isSeparatorItem }.map(\.title)
                XCTAssertEqual(titles.suffix(3), ["下班庆祝…", version == nil ? "检查更新…" : "更新到 99.1.0…", "退出 Payday"])
            }
        }
    }

    @MainActor
    func testDashboardActionsMenu() throws {
        guard ProcessInfo.processInfo.environment["PAYDAY_PREVIEWS"] != nil else {
            throw XCTSkip("Requires a desktop session.")
        }
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PaydayStore(defaults: defaults)
        var plan = PayPlan()
        plan.monthly = 21750
        store.save(plan)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let delegate = AppDelegate(store: store)
        delegate.installStatusItem()
        defer {
            delegate.closeDashboard()
            NSStatusBar.system.removeStatusItem(delegate.item)
        }

        func pressMenuButton() throws -> NSMenu {
            let menu = try openDashboardMenu(delegate)
            let observation = MenuObservation()
            menu.delegate = observation
            let dismiss = Timer(timeInterval: 0.45, repeats: false) { _ in
                MainActor.assumeIsolated {
                    store.update()
                    XCTAssertTrue(observation.isOpen)
                    delegate.statusMenu?.cancelTrackingWithoutAnimation()
                }
            }
            RunLoop.main.add(dismiss, forMode: .common)
            RunLoop.main.run(until: Date().addingTimeInterval(0.6))
            XCTAssertEqual(observation.opens, 1)
            XCTAssertNil(delegate.statusMenu)
            return menu
        }

        XCTAssertTrue(delegate.applicationShouldHandleReopen(app, hasVisibleWindows: false))
        RunLoop.main.run(until: Date().addingTimeInterval(0.55))
        let original = try XCTUnwrap(store.snapshot)
        let menu = try pressMenuButton()
        XCTAssertEqual(menu.items.filter { !$0.isSeparatorItem }.map(\.title),
                       ["工资与作息…", original.overrideTitle, "切换角色", "下班庆祝…", "检查更新…", "退出 Payday"])
        let buddies = try XCTUnwrap(menu.item(withTitle: "切换角色")?.submenu)
        XCTAssertEqual(buddies.items.map(\.title), Buddy.allCases.map(\.menuTitle))
        XCTAssertEqual(buddies.items.filter { $0.state == .on }.map(\.title), ["柯基"])
        XCTAssertTrue(buddies.items.allSatisfy { $0.image != nil })
        buddies.performActionForItem(at: buddies.indexOfItem(withTitle: "Kimi 娘 · 月月"))
        XCTAssertEqual(store.buddy, .kimi)
        menu.performActionForItem(at: 1)
        XCTAssertEqual(store.snapshot?.isWorkday, !original.isWorkday)
        let next = try pressMenuButton()
        XCTAssertEqual(next.items[1].title, "今天恢复正常排班")
        next.performActionForItem(at: 1)
        XCTAssertEqual(store.snapshot?.plan, plan)
        let updated = try XCTUnwrap(next.item(withTitle: "切换角色")?.submenu)
        XCTAssertEqual(updated.items.filter { $0.state == .on }.map(\.title), [Buddy.kimi.menuTitle])
        next.performActionForItem(at: next.indexOfItem(withTitle: "下班庆祝…"))
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        let party = try XCTUnwrap(app.windows.first { $0 is ClockOutPanel && $0.isVisible })
        let status = try XCTUnwrap(delegate.item.button?.window)
        try sendMouse(.otherMouseDown, to: status)
        try sendMouse(.otherMouseUp, to: status)
        XCTAssertFalse(party.isVisible)
        XCTAssertTrue(delegate.applicationShouldHandleReopen(app, hasVisibleWindows: false))
        RunLoop.main.run(until: Date().addingTimeInterval(0.55))
        try selectSettings(pressMenuButton(), on: delegate)
    }

    @MainActor
    func testDashboardActivatesForFirstMenuClick() throws {
        guard ProcessInfo.processInfo.environment["PAYDAY_PREVIEWS"] != nil else {
            throw XCTSkip("Requires a desktop session.")
        }
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PaydayStore(defaults: defaults)
        var plan = PayPlan()
        plan.monthly = 21750
        store.save(plan)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let otherApp = NSWorkspace.shared.frontmostApplication.flatMap { $0 == .current ? nil : $0 }
            ?? NSWorkspace.shared.runningApplications.first { $0.activationPolicy == .regular && !$0.isHidden && $0 != .current }
        let delegate = AppDelegate(store: store)
        delegate.installStatusItem()
        func pumpEvents(until condition: () -> Bool, timeout: TimeInterval = 1.5) {
            let deadline = Date().addingTimeInterval(timeout)
            while !condition() && Date() < deadline {
                if let event = app.nextEvent(matching: .any, until: Date().addingTimeInterval(0.025),
                                             inMode: .default, dequeue: true) {
                    app.sendEvent(event)
                }
            }
        }

        defer {
            delegate.closeDashboard()
            NSStatusBar.system.removeStatusItem(delegate.item)
            if let otherApp {
                otherApp.activate()
                pumpEvents(until: { !NSRunningApplication.current.isActive && !app.isActive })
            }
        }

        for hidden in [false, true] {
            if let otherApp {
                otherApp.activate()
                pumpEvents(until: { !NSRunningApplication.current.isActive && !app.isActive })
            }
            delegate.item.button?.isHidden = hidden
            delegate.handleStatusClick(.leftMouseUp, modifiers: [])
            let window = try XCTUnwrap(delegate.dashboardView?.window)
            if hidden { XCTAssertTrue(window is DashboardPanel) }
            // Opening the dashboard from an inactive accessory process must activate
            // the app before the user clicks "…", or WindowServer activation arrives
            // during menu tracking and dismisses the first popup menu immediately.
            pumpEvents(until: { NSRunningApplication.current.isActive && app.isActive && window.isKeyWindow })
            XCTAssertTrue(NSRunningApplication.current.isActive, "hidden status button: \(hidden)")
            XCTAssertTrue(app.isActive, "hidden status button: \(hidden)")
            XCTAssertTrue(window.isKeyWindow, "hidden status button: \(hidden)")

            let menu = try openDashboardMenu(delegate)
            let observation = MenuObservation()
            menu.delegate = observation
            let dismiss = Timer(timeInterval: 0.35, repeats: false) { _ in
                MainActor.assumeIsolated {
                    XCTAssertTrue(observation.isOpen, "Menu dismissed early on first click, hidden status button: \(hidden)")
                    delegate.statusMenu?.cancelTrackingWithoutAnimation()
                }
            }
            RunLoop.main.add(dismiss, forMode: .common)
            pumpEvents(until: { delegate.statusMenu == nil }, timeout: 1.0)
            dismiss.invalidate()
            XCTAssertEqual(observation.opens, 1)
            XCTAssertFalse(observation.isOpen)
            XCTAssertNil(delegate.statusMenu)

            delegate.closeDashboard()
            pumpEvents(until: { delegate.dashboardView == nil }, timeout: 2.0)
            XCTAssertNil(delegate.dashboardView)
        }
    }

    @MainActor
    func testMenuAndDashboard() throws {
        guard let output = ProcessInfo.processInfo.environment["PAYDAY_PREVIEWS"] else {
            throw XCTSkip("Set PAYDAY_PREVIEWS to run the AppKit integration test in a desktop session.")
        }
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let calendar = Calendar(identifier: .gregorian)
        let december = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25))!
        let store = PaydayStore(defaults: defaults, now: december)
        var plan = PayPlan()
        plan.monthly = 23_000
        store.save(plan)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let delegate = AppDelegate(store: store)
        delegate.installStatusItem()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let button = try XCTUnwrap(delegate.item.button)
        XCTAssertGreaterThan(button.bounds.width, 0)
        XCTAssertNotNil(button.window)
        defer {
            delegate.closeDashboard()
            NSStatusBar.system.removeStatusItem(delegate.item)
        }
        button.performClick(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.35))
        let view = try XCTUnwrap(delegate.dashboardView)
        XCTAssertTrue(view.window?.isVisible == true)
        func at(_ hour: Int, _ minute: Int, _ second: Int = 0) {
            let parts = DateComponents(year: 2026, month: 12, day: 25, hour: hour, minute: minute, second: second)
            store.update(now: calendar.date(from: parts)!)
        }
        func render(_ name: String) throws {
            // Allow the rolling digits to settle before exporting a still image.
            RunLoop.main.run(until: Date().addingTimeInterval(0.85))
            view.layoutSubtreeIfNeeded()
            XCTAssertEqual(view.bounds.width, 384, accuracy: 1)
            XCTAssertGreaterThan(view.bounds.height, 380)
            let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            // Keep the local monitor's ICC profile out of public screenshots.
            let srgb = try XCTUnwrap(bitmap.converting(to: .sRGB, renderingIntent: .default))
            let png = try XCTUnwrap(srgb.representation(using: .png, properties: [:]))
            let dir = URL(fileURLWithPath: output, isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try png.write(to: dir.appendingPathComponent(name + ".png"))
        }
        at(8, 59, 59)
        XCTAssertEqual(button.title, "")
        XCTAssertEqual(button.imagePosition, .imageOnly)
        XCTAssertTrue(button.image?.isTemplate == true)
        at(9, 0)
        XCTAssertEqual(button.imagePosition, .imageLeading)
        XCTAssertEqual(button.title, "¥0.00")
        at(9, 0, 1)
        XCTAssertEqual(button.title, "¥0.03")
        at(9, 0, 2)
        XCTAssertEqual(button.title, "¥0.07")
        at(11, 28, 32)
        try render("working")
        store.togglePrivacy()
        XCTAssertEqual(button.title, "¥•••")
        try render("hidden")
        store.togglePrivacy()
        at(12, 0)
        XCTAssertEqual(button.title, "")
        XCTAssertEqual(button.imagePosition, .imageOnly)
        XCTAssertEqual(button.accessibilityValue() as? String, "午休中")
        at(12, 48)
        XCTAssertEqual(button.title, "")
        try render("lunch")
        at(13, 0)
        XCTAssertEqual(button.title, "¥375.00")
        XCTAssertEqual(button.imagePosition, .imageLeading)
        at(15, 28, 32)
        try render("afternoon")
        at(18, 0)
        XCTAssertEqual(button.title, "")
        XCTAssertEqual(button.imagePosition, .imageOnly)
        XCTAssertEqual(store.snapshot?.earned, 1000)
        try render("finished")
        store.update(now: calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 11, minute: 28))!)
        XCTAssertEqual(store.snapshot?.scheduledDays, 21)
        try render("january")
        XCTAssertTrue(delegate.dashboardView?.window?.isVisible == true)
        button.performClick(nil)
        // AppKit keeps isShown true until the popover's close animation finishes.
        let deadline = Date().addingTimeInterval(2)
        while delegate.dashboardView != nil && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.025))
        }
        XCTAssertNil(delegate.dashboardView)
        XCTAssertTrue(delegate.applicationShouldHandleReopen(app, hasVisibleWindows: false))
        RunLoop.main.run(until: Date().addingTimeInterval(0.35))
        XCTAssertTrue(delegate.dashboardView?.window?.isVisible == true)
        let menu = try trackMenu(delegate, store: store)
        let overview = try XCTUnwrap(menu.item(withTitle: "查看今日收入"))
        menu.performActionForItem(at: menu.index(of: overview))
        RunLoop.main.run(until: Date().addingTimeInterval(0.35))
        XCTAssertTrue(delegate.dashboardView?.window?.isVisible == true)
        let controlMenu = try trackMenu(delegate, store: store, controlClick: true)
        try selectSettings(controlMenu, on: delegate)

        var activated = false
        let amount = AmountPanel { activated = true }
        defer { amount.close() }
        amount.show("¥375.00")
        XCTAssertTrue(amount.isVisible)
        XCTAssertTrue(amount.contentView?.accessibilityPerformPress() == true)
        XCTAssertTrue(activated)
        amount.show("¥•••")
        XCTAssertEqual(amount.contentView?.accessibilityLabel(), "Payday ¥•••")
        amount.orderOut(nil)
        XCTAssertFalse(amount.isVisible)
    }

    @MainActor
    func testMenuBeforeSalaryIsSet() throws {
        guard ProcessInfo.processInfo.environment["PAYDAY_PREVIEWS"] != nil else {
            throw XCTSkip("Requires a desktop session.")
        }
        let suite = "Payday.tests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PaydayStore(defaults: defaults)
        let delegate = AppDelegate(store: store)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        delegate.installStatusItem()
        defer { NSStatusBar.system.removeStatusItem(delegate.item) }
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let menu = try trackMenu(delegate, store: store)
        XCTAssertNil(menu.item(withTitle: "查看今日收入"))
        XCTAssertEqual(menu.items.first?.title, "工资与作息…")
        XCTAssertNotNil(menu.item(withTitle: "切换角色")?.submenu)
        try selectSettings(menu, on: delegate)
        delegate.item.button?.performClick(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertTrue(delegate.settingsWindow?.isVisible == true)
        let editing = try trackMenu(delegate, store: store)
        XCTAssertNil(editing.item(withTitle: "切换角色"))
        XCTAssertNil(editing.item(withTitle: "查看今日收入"))
        delegate.settingsWindow?.close()
        XCTAssertNil(store.snapshot)
    }

    @MainActor
    private func openDashboardMenu(_ delegate: AppDelegate) throws -> NSMenu {
        let view = try XCTUnwrap(delegate.dashboardView)
        let window = try XCTUnwrap(view.window)
        // Deliver a complete click to the test window only, without moving the system pointer.
        let point = NSPoint(x: view.bounds.maxX - 30, y: view.isFlipped ? 30 : view.bounds.maxY - 30)
        try click(window, at: view.convert(point, to: nil))
        return try XCTUnwrap(delegate.statusMenu)
    }

    @MainActor
    private func selectSettings(_ menu: NSMenu, on delegate: AppDelegate) throws {
        let settings = try XCTUnwrap(menu.item(withTitle: "工资与作息…"))
        menu.performActionForItem(at: menu.index(of: settings))
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertTrue(delegate.settingsWindow?.isVisible == true)
        delegate.settingsWindow?.close()
    }

    @MainActor
    private func trackMenu(_ delegate: AppDelegate, store: PaydayStore, controlClick: Bool = false) throws -> NSMenu {
        let observation = MenuObservation()
        delegate.handleStatusClick(controlClick ? .leftMouseUp : .rightMouseUp,
                                   modifiers: controlClick ? [.control] : [])
        let menu = try XCTUnwrap(delegate.statusMenu)
        menu.delegate = observation
        XCTAssertNil(delegate.item.menu)
        // Deliver a tick during native menu tracking, then dismiss the menu ourselves.
        let update = Timer(timeInterval: 0.4, repeats: false) { _ in
            MainActor.assumeIsolated { store.update(now: Date().addingTimeInterval(1)) }
        }
        let dismiss = Timer(timeInterval: 1.4, repeats: false) { _ in
            MainActor.assumeIsolated {
                XCTAssertTrue(observation.isOpen)
                XCTAssertNotNil(delegate.statusMenu)
                delegate.statusMenu?.cancelTrackingWithoutAnimation()
            }
        }
        RunLoop.main.add(update, forMode: .common)
        RunLoop.main.add(dismiss, forMode: .common)
        RunLoop.main.run(until: Date().addingTimeInterval(1.65))
        XCTAssertEqual(observation.opens, 1)
        XCTAssertFalse(observation.isOpen)
        XCTAssertNil(delegate.statusMenu)
        XCTAssertNil(delegate.dashboardView)
        XCTAssertNil(delegate.item.menu)
        return menu
    }
}

@MainActor
private func sendMouse(_ type: NSEvent.EventType, to window: NSWindow, at point: NSPoint = NSPoint(x: 20, y: 20)) throws {
    let down = type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown
    let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point,
        modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
        windowNumber: window.windowNumber, context: nil, eventNumber: 0,
        clickCount: 1, pressure: down ? 1 : 0))
    NSApp.sendEvent(event)
}

@MainActor
private func click(_ window: NSWindow, at point: NSPoint = NSPoint(x: 20, y: 20), right: Bool = false) throws {
    try sendMouse(right ? .rightMouseDown : .leftMouseDown, to: window, at: point)
    try sendMouse(right ? .rightMouseUp : .leftMouseUp, to: window, at: point)
}

private final class ClickReceiver: NSView {
    var clicks: [NSEvent.EventType] = []

    func showPanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 50, y: 100, width: 48, height: 48),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.contentView = self
        panel.orderFrontRegardless()
        return panel
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { clicks.append(event.type) }
    override func rightMouseDown(with event: NSEvent) { clicks.append(event.type) }
}

@MainActor private final class MenuObservation: NSObject, NSMenuDelegate {
    var opens = 0
    var isOpen = false
    func menuWillOpen(_ menu: NSMenu) {
        opens += 1
        isOpen = true
    }
    func menuDidClose(_ menu: NSMenu) { isOpen = false }
}
