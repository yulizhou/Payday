import SwiftUI
import PaydayCore

struct ScheduleCalendar: View {
    @Environment(\.dismiss) private var dismiss
    @State private var plan: PayPlan
    @State private var date = Date.now
    private let holidays: HolidayStore
    private let apply: ([Int: Bool]) -> Void
    private let calendar = Calendar(identifier: .gregorian)
    private let teal = Color(hex: 0x087E80)

    init(plan: PayPlan, holidays: HolidayStore, apply: @escaping ([Int: Bool]) -> Void) {
        _plan = State(initialValue: plan)
        self.holidays = holidays
        self.apply = apply
    }

    var body: some View {
        let month = WorkMonth(containing: date, holidays: holidays.calendar)
        let counts = month.dayCounts(for: plan)
        let selected = calendar.component(.day, from: date)
        let key = month.key(selected)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("休假与补班").font(.title2.bold())
                Spacer()
                Text(Display.payDays(month: month.month, count: counts.workdays)).font(.headline)
            }
            HStack(spacing: 10) {
                Text("\(String(month.year)) 年 \(month.month) 月").font(.headline)
                Spacer()
                Button { move(-1) } label: { Image(systemName: "chevron.left") }.accessibilityLabel("上个月")
                Button("今天") { date = .now }
                Button { move(1) } label: { Image(systemName: "chevron.right") }.accessibilityLabel("下个月")
            }
            // Measure all six weeks before the sheet chooses its height.
            Grid(horizontalSpacing: 3, verticalSpacing: 4) {
                GridRow {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { weekday in
                        Text(Display.weekdayNames[weekday - 1]).font(.caption).foregroundStyle(.secondary)
                    }
                }
                ForEach(0..<6, id: \.self) { row in
                    GridRow {
                        ForEach(0..<7, id: \.self) { column in
                            let day = row * 7 + column - month.mondayOffset + 1
                            if month.days.contains(day) {
                                dayCell(month, day: day, selected: day == selected)
                            } else {
                                Color.clear.frame(height: 38)
                            }
                        }
                    }
                }
            }
            Text(Display.scheduleBreakdown(counts))
                .font(.system(size: 12)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
            Divider()
            HStack {
                Text("\(month.month) 月 \(selected) 日 · 周\(Display.weekdayNames[month.weekday(selected) - 1])")
                    .font(.headline)
                Spacer()
                Text(defaultLabel(month, day: selected)).foregroundStyle(.secondary)
            }
            Picker("修改当天排班", selection: Binding<Bool?>(
                get: { plan.exceptions[key] },
                set: { plan.exceptions[key] = $0 }
            )) {
                Text("按日历").tag(nil as Bool?)
                Text("休假").tag(false as Bool?)
                Text("上班").tag(true as Bool?)
            }.labelsHidden().pickerStyle(.segmented)
            Text(calendarStatus(month))
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("完成") {
                    apply(plan.exceptions)
                    dismiss()
                }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(width: 400)
        .background(.regularMaterial)
    }

    private func calendarStatus(_ month: WorkMonth) -> String {
        guard month.holidays.years.contains(month.year) else {
            return "仅同步今年和明年。该年按每周排班和手动设置计算。"
        }
        if holidays.checking { return "正在检查今年和明年的节假日与调休…" }
        if let file = holidays.downloaded(month.year) {
            let date = file.updated.formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN")))
            return "\(file.source.rawValue) · \(date) 更新 · 每月自动检查"
        }
        return month.holidays.includes(month.year)
            ? "使用内置节假日与调休，每月自动检查更新。"
            : "暂无该年假期数据，按每周排班和手动设置计算。"
    }

    private func move(_ offset: Int) {
        if let next = calendar.date(byAdding: .month, value: offset, to: date) { date = next }
    }

    private func defaultLabel(_ month: WorkMonth, day: Int) -> String {
        switch month.holidays.schedule(on: month.key(day)) {
        case .holiday(let name): return name + "放假"
        case .makeup: return "调休上班"
        case nil: return plan.weekdays.contains(month.weekday(day)) ? "原定上班" : "原定休息"
        }
    }

    private func dayCell(_ month: WorkMonth, day: Int, selected: Bool) -> some View {
        let key = month.key(day)
        let manual = plan.exceptions[key] != nil
        let working = month.isWorkday(day, for: plan)
        let special = manual || month.holidays.schedule(on: key) != nil
        let color: Color = working ? teal : .pink
        let badge = manual ? (working ? "上班" : "休假") : (working ? "班" : "休")
        let label = manual ? "手动" + badge : defaultLabel(month, day: day)
        return Button {
            let offset = day - calendar.component(.day, from: date)
            if let next = calendar.date(byAdding: .day, value: offset, to: date) { date = next }
        } label: {
            VStack(spacing: 0) {
                Text(String(day)).font(.system(size: 14, weight: special || selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.white : (working ? Color.primary : Color.secondary))
                if special {
                    Text(badge).font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(selected ? Color.white : color)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 38, maxHeight: 38)
            .background(selected ? teal : (special ? color.opacity(0.10) : Color.clear),
                        in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel("\(month.month)月\(day)日，\(label)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
