import Foundation
import PaydayCore

enum Display {
    static func menuTitle(_ snapshot: PaySnapshot?, hidden: Bool) -> String {
        guard let snapshot, snapshot.phase == .working else { return "" }
        return hidden ? "¥•••" : "¥" + earnings(snapshot, grouped: false)
    }

    static func amount(_ value: Decimal, digits: Int = 2, grouped: Bool = true) -> String {
        let style = Decimal.FormatStyle(locale: Locale(identifier: "en_US"))
            .grouping(grouped ? .automatic : .never)
            .precision(.fractionLength(digits))
            .rounded(rule: .toNearestOrAwayFromZero)
        return value.formatted(style)
    }

    static func earnings(_ snapshot: PaySnapshot, grouped: Bool = true) -> String {
        // Show fractions of a cent for slow rates so that adjacent ticks stay distinct.
        var digits = 2
        var increment = snapshot.perSecond * 100
        if snapshot.phase == .working || snapshot.phase == .lunch {
            while increment > 0 && increment < 1 && digits < 5 {
                digits += 1
                increment *= 10
            }
        }
        return amount(snapshot.earned, digits: digits, grouped: grouped)
    }

    static func rate(_ value: Decimal, digits: Int = 2) -> String {
        if digits > 2 && value > 0 && value < 0.00001 { return "<¥0.00001" }
        return "¥" + amount(value, digits: digits)
    }

    static func time(_ minutes: Int) -> String {
        String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }

    static func countdown(_ seconds: Int) -> String {
        String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }

    static func duration(_ seconds: Int) -> String {
        let h = seconds / 3600, m = seconds / 60 % 60
        return (h == 0 ? "" : "\(h) 小时") + (m == 0 ? "" : " \(m) 分钟")
    }

    static func payDays(month: Int, count: Int) -> String {
        "\(month) 月计薪日 \(count) 天"
    }

    static func scheduleBreakdown(_ counts: WorkMonth.DayCounts) -> String {
        "原定上班 \(counts.regular) 天 − 休假 \(counts.removed) 天 + 补班 \(counts.added) 天"
    }

    static let weekdayNames = ["日", "一", "二", "三", "四", "五", "六"]
}

extension Phase {
    var label: String {
        switch self {
        case .before: "未上班"
        case .working: "计薪中"
        case .lunch: "午休中"
        case .finished: "已下班"
        case .dayOff: "休息日"
        }
    }
}
