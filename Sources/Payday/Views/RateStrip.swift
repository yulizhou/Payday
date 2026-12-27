import SwiftUI
import PaydayCore

struct RateStrip: View {
    let snapshot: PaySnapshot
    var hidden = false
    var showsMonth = false

    var body: some View {
        VStack(spacing: 10) {
            if showsMonth {
                HStack(spacing: 6) {
                    Image(systemName: "calendar").foregroundStyle(.secondary)
                    Text(Display.payDays(month: snapshot.month, count: snapshot.scheduledDays))
                        .fontWeight(.semibold)
                    Spacer()
                    Text(monthDetail).font(.system(size: 12)).foregroundStyle(.secondary)
                }
                .font(.system(size: 13))
                .padding(.horizontal, 14)
                Divider().padding(.horizontal, 14)
            }
            HStack(spacing: 0) {
                metric("日薪", snapshot.daily)
                Divider().frame(height: 26)
                metric("时薪", snapshot.hourly)
                Divider().frame(height: 26)
                metric("秒薪", snapshot.perSecond, digits: 5)
            }
        }
        .padding(.vertical, 13)
        .background(Color.primary.opacity(0.048), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .help("\(Display.scheduleBreakdown(snapshot.dayCounts))\n每天计薪 \(Display.duration(snapshot.plan.workSeconds))，本月按 \(snapshot.divisor.description) 天折算")
    }

    private var monthDetail: String {
        if let fixed = snapshot.plan.fixedDays { return "日薪按固定 \(fixed.description) 天折算" }
        guard snapshot.hasHolidayData else { return "暂无节假日数据" }
        let total = snapshot.dayCounts.total
        return "全月 \(total) 天 · 休息 \(total - snapshot.scheduledDays) 天"
    }

    private func metric(_ name: String, _ value: Decimal, digits: Int = 2) -> some View {
        VStack(spacing: 4) {
            Text(name).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            Text(hidden ? "••••" : Display.rate(value, digits: digits))
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
