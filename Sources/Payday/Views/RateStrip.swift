import SwiftUI
import PaydayCore

struct RateStrip: View {
    let snapshot: PaySnapshot
    var hidden = false

    var body: some View {
        HStack(spacing: 0) {
            metric("日薪", snapshot.daily)
            Divider().frame(height: 26)
            metric("时薪", snapshot.hourly)
            Divider().frame(height: 26)
            metric("秒薪", snapshot.perSecond, digits: 5)
        }
        .padding(.vertical, 13)
        .background(Color.primary.opacity(0.048), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .help("每天计薪\(Display.duration(snapshot.plan.workSeconds))，本月按 \(snapshot.divisor.description) 天折算")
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
