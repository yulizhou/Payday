import SwiftUI
import PaydayCore

struct SettingsView: View {
    private enum Week { case five, six, custom }
    @State private var week: Week
    @State private var showCalendar = false
    @State private var now = Date.now
    @State private var celebrate: Bool
    @State private var buddy: Buddy
    let preview: (Buddy) -> Void
    @State private var showFloating: Bool
    @State private var draft: PayPlan
    @State private var salary: String
    @State private var actual: String?
    @State private var editedDays: [Int: String]
    @State private var automatic: Bool
    @FocusState private var focusSalary: Bool
    @FocusState private var focusActual: Bool
    let firstRun: Bool
    let holidays: HolidayStore
    let save: (PayPlan, Bool, Bool, Buddy) -> Void
    let cancel: () -> Void

    init(plan: PayPlan?, holidays: HolidayStore, showFloating: Bool, celebrate: Bool,
         buddy: Buddy = .corgi, preview: @escaping (Buddy) -> Void,
         save: @escaping (PayPlan, Bool, Bool, Buddy) -> Void, cancel: @escaping () -> Void) {
        self.holidays = holidays
        self.preview = preview
        _buddy = State(initialValue: buddy)
        _celebrate = State(initialValue: celebrate)
        let initial = plan ?? PayPlan()
        _showFloating = State(initialValue: showFloating)
        _draft = State(initialValue: initial)
        _salary = State(initialValue: plan?.monthly.description ?? "")
        _actual = State(initialValue: plan?.actualMonthly?.description)
        let type: Week = initial.weekdays == PayPlan.doubleWeekend ? .five
            : initial.weekdays == PayPlan.singleWeekend ? .six : .custom
        _week = State(initialValue: type)
        _editedDays = State(initialValue: [initial.weekdays.count: (initial.fixedDays ?? initial.suggestedDays).description])
        _automatic = State(initialValue: initial.fixedDays == nil)
        self.firstRun = plan == nil
        self.save = save
        self.cancel = cancel
    }

    // Keep the user's draft for each workweek when they compare schedules before saving.
    private var days: String {
        get { editedDays[draft.weekdays.count] ?? draft.suggestedDays.description }
        nonmutating set { editedDays[draft.weekdays.count] = newValue }
    }

    private var actualText: Binding<String> {
        Binding(get: { actual ?? salary },
                set: { actual = $0 == salary ? nil : $0 })
    }

    private var customActual: String? {
        guard let actual, !actual.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return actual
    }

    private var result: PayPlan {
        var plan = draft
        plan.monthly = PayPlan.parseNumber(salary) ?? 0
        let takeHome = customActual.map { PayPlan.parseNumber($0) ?? 0 }
        plan.actualMonthly = takeHome == plan.monthly ? nil : takeHome
        plan.fixedDays = automatic ? nil : (PayPlan.parseNumber(days) ?? 0)
        return plan
    }

    private var hint: String? {
        if salary.isEmpty { return "填入月薪，就能看到日薪、时薪和秒薪。" }
        if PayPlan.parseNumber(salary) == nil { return "月薪请输入数字，最多保留两位小数。" }
        if let customActual, PayPlan.parseNumber(customActual) == nil {
            return "实际每月到手请输入数字，最多保留两位小数。"
        }
        if !automatic && PayPlan.parseNumber(days) == nil { return "天数请输入数字，最多保留两位小数。" }
        return result.validationError
    }

    var body: some View {
        let month = WorkMonth(containing: now, holidays: holidays.calendar)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 11) {
                BuddyIcon().frame(width: 50, height: 50)
                VStack(alignment: .leading, spacing: 4) {
                    Text(firstRun ? "今天能赚多少？" : "工资与作息")
                        .font(.system(size: 21, weight: .bold))
                    Text("Payday 只把工资和作息保存在这台 Mac 上。")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
            VStack(spacing: 7) {
                HStack {
                    Text("月薪").fontWeight(.medium)
                    Spacer()
                    Text("¥").foregroundStyle(.secondary)
                    TextField("请输入月薪", text: $salary)
                        .focused($focusSalary).multilineTextAlignment(.trailing)
                        .frame(width: 155).accessibilityLabel("月薪，元")
                }
                HStack {
                    Text("实际每月到手").fontWeight(.medium)
                    Spacer()
                    Text("¥").foregroundStyle(.secondary)
                    TextField("与月薪相同", text: actualText)
                        .focused($focusActual).multilineTextAlignment(.trailing)
                        .frame(width: 155).accessibilityLabel("实际每月到手，元")
                        .accessibilityHint("默认与月薪相同，清空即可恢复")
                        .help("默认与月薪相同，清空即可恢复")
                        .onChange(of: focusActual) { _, focused in
                            if !focused && customActual == nil { actual = nil }
                        }
                }
                Divider()
                HStack {
                    Text("每周排班").fontWeight(.medium)
                    Spacer()
                    Picker("每周排班", selection: $week) {
                        Text("双休").tag(Week.five)
                        Text("单休").tag(Week.six)
                        Text("自定义").tag(Week.custom)
                    }.pickerStyle(.segmented).labelsHidden().frame(width: 196)
                        .onChange(of: week) { _, choice in
                            if choice == .five { draft.weekdays = PayPlan.doubleWeekend }
                            if choice == .six { draft.weekdays = PayPlan.singleWeekend }
                        }
                }
                if week == .custom { weekdaySelector }
                HStack {
                    Text("日薪折算").fontWeight(.medium)
                    Spacer()
                    Picker("日薪折算", selection: $automatic) {
                        Text("按当月排班").tag(true)
                        Text("固定天数").tag(false)
                    }.pickerStyle(.segmented).labelsHidden().frame(width: 196)
                }
                HStack {
                    Text(Display.payDays(month: month.month, count: month.workdayCount(for: draft)))
                        .fontWeight(.medium)
                    Spacer()
                    if automatic {
                        Text(month.holidays.includes(month.year) ? "已计入节假日和调休" : "暂无节假日数据，按排班计算")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                    } else {
                        Text("每月按").foregroundStyle(.secondary)
                        TextField(draft.suggestedDays.description, text: Binding(get: { days }, set: { days = $0 }))
                            .multilineTextAlignment(.trailing)
                            .frame(width: 68).accessibilityLabel("折算天数")
                        Text("天折算").foregroundStyle(.secondary)
                    }
                }.frame(height: 23)
            }
            .padding(.horizontal, 11).padding(.vertical, 9)
            .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 15))
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(week == .five ? "周一至周五" : week == .six ? "周一至周六" : "每周工作 \(draft.weekdays.count) 天")
                        .fontWeight(.medium)
                    Spacer()
                    if draft.workSeconds > 0 && draft.workSeconds < 86400 {
                        Text("每天计薪 " + Display.duration(draft.workSeconds))
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }
                HStack {
                    Text("上班时间").fontWeight(.medium)
                    Spacer()
                    timeRange($draft.start, $draft.end, label: "上班")
                }
                HStack {
                    Toggle("午休", isOn: $draft.lunchEnabled)
                        .toggleStyle(.switch).controlSize(.small).fontWeight(.medium)
                    Spacer()
                    timeRange($draft.lunchStart, $draft.lunchEnd, label: "午休")
                        .disabled(!draft.lunchEnabled)
                        .opacity(draft.lunchEnabled ? 1 : 0.5)
                }
                Divider()
                HStack {
                    Label("中国大陆节假日", systemImage: "calendar")
                    Spacer()
                    Button("休假与补班…") { showCalendar = true }
                }
            }
            .padding(.horizontal, 11).padding(.vertical, 9)
            .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 15))
            Group {
                if let hint {
                    HStack {
                        Image(systemName: salary.isEmpty ? "sparkles" : "exclamationmark.circle.fill")
                        Text(hint)
                    }.foregroundStyle(salary.isEmpty ? Color.secondary : Color.orange)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 14))
                } else {
                    RateStrip(snapshot: PaySnapshot(plan: result, now: now, holidays: holidays.calendar))
                }
            }.frame(height: 58)
            BuddyPicker(selection: $buddy)
            HStack {
                Toggle("下班时自动庆祝", isOn: $celebrate).toggleStyle(.checkbox)
                Spacer()
                Button { preview(buddy) } label: { Label("预览下班动画", systemImage: "sparkles") }
            }
            Toggle("计薪时菜单栏放不下金额，显示悬浮窗", isOn: $showFloating)
                .toggleStyle(.checkbox)
            HStack {
                Spacer()
                Button("取消", action: cancel).keyboardShortcut(.cancelAction)
                Button(firstRun ? "开始计薪" : "保存") {
                    if hint == nil { save(result, showFloating, celebrate, buddy) }
                }
                .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                .disabled(hint != nil)
            }.controlSize(.large)
        }
        .textFieldStyle(.roundedBorder)
        .padding(.horizontal, 22).padding(.top, 10).padding(.bottom, 12)
        .frame(width: 424)
        .background(.regularMaterial)
        .onAppear { focusSalary = firstRun }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in now = .now }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in now = .now }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemClockDidChange)) { _ in now = .now }
        .sheet(isPresented: $showCalendar) {
            ScheduleCalendar(plan: draft, holidays: holidays) { draft.exceptions = $0 }
        }
    }

    private var weekdaySelector: some View {
        HStack(spacing: 7) {
            ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                let selected = draft.weekdays.contains(day)
                let label = Display.weekdayNames[day - 1]
                Button {
                    if selected { draft.weekdays.remove(day) } else { draft.weekdays.insert(day) }
                } label: {
                    Text(label)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(selected ? Color.white : .secondary)
                        .frame(maxWidth: .infinity, minHeight: 29)
                        .background(selected ? Color(hex: 0x137E83) : .primary.opacity(0.07),
                                    in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("周" + label)
                .accessibilityValue(selected ? "工作" : "休息")
            }
        }
    }

    private func timeRange(_ start: Binding<Int>, _ end: Binding<Int>, label: String) -> some View {
        HStack(spacing: 7) {
            timeField(start, label: label + "开始")
            Text("至").foregroundStyle(.secondary)
            timeField(end, label: label + "结束")
        }
    }

    private func timeField(_ minutes: Binding<Int>, label: String) -> some View {
        // The field and its accessibility value must use the same local clock.
        let calendar = Calendar(identifier: .gregorian)
        let base = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        let binding = Binding<Date>(
            get: { calendar.date(byAdding: .minute, value: minutes.wrappedValue, to: base) ?? base },
            set: { value in
                minutes.wrappedValue = calendar.component(.hour, from: value) * 60 + calendar.component(.minute, from: value)
            }
        )
        return DatePicker(label, selection: binding, displayedComponents: .hourAndMinute)
            .datePickerStyle(.field).labelsHidden().fixedSize()
            .environment(\.locale, Locale(identifier: "en_GB"))
    }
}

private struct BuddyPicker: View {
    @Binding var selection: Buddy
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text("陪伴角色").fontWeight(.medium)
                Spacer()
                Text(selection.menuTitle).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 5) {
                ForEach(Buddy.allCases, id: \.self) { buddy in
                    card(buddy)
                }
            }
        }
    }

    private func card(_ buddy: Buddy) -> some View {
        let selected = buddy == selection
        let tint = buddy == .corgi ? Color(hex: 0xE88725) : buddy.progress(season: .spring, scheme: scheme).text
        let shape = RoundedRectangle(cornerRadius: 8)
        return Button {
            selection = buddy
        } label: {
            HStack(spacing: 5) {
                Canvas { context, _ in
                    PixelArt(context: context).buddy(buddy, x: 0, y: 26 - buddy.spriteHeight,
                                                     step: 2, sleeping: false, blink: false)
                }.frame(width: 32, height: 26)
                Text(buddy.title).font(.system(size: 11, weight: .medium))
                    .lineLimit(1).minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(selected ? tint.opacity(0.14) : Color.primary.opacity(0.045), in: shape)
            .overlay(shape.strokeBorder(selected ? tint : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(buddy.menuTitle)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(buddy.menuTitle)
    }
}
