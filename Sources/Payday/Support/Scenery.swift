import SwiftUI
import PaydayCore

// Use exactly the same local date as the income display, including after a time zone change.
extension PaySnapshot {
    var season: Season {
        switch month {
        case 3...5: .spring
        case 6...8: .summer
        case 9...11: .autumn
        default: .winter
        }
    }

    var period: DayPeriod {
        switch hour {
        case 5..<8: .earlyMorning
        case 8..<11: .morning
        case 11..<13: .noon
        case 13..<17: .afternoon
        case 17..<19: .dusk
        default: .night
        }
    }
}

enum Season: String {
    case spring = "春季", summer = "夏季", autumn = "秋季", winter = "冬季"

    var progressColors: [Color] {
        let colors: [Int] = switch self {
        case .spring: [0xE9578C, 0xFFA093]
        case .summer: [0x0FB7A5, 0x76DA50]
        case .autumn: [0xED6231, 0xFFBC42]
        case .winter: [0x557FEA, 0x4CCFE4]
        }
        return colors.map { Color(hex: $0) }
    }

    func emblem(_ p: PixelArt) {
        switch self {
        case .spring:
            p.sprite(["...ppp...", "...php...", "ppppppppp", "phppppphp", ".ppyyypp.",
                      "..ppypp..", ".phppphp.", ".ppp.ppp.", "..p...p.."], x: 0, y: 0,
                     palette: ["p": 0xEB5089, "h": 0xFFBCDA, "y": 0xFFF6A5])
        case .summer:
            p.sprite(["....y....", ".yy.y.yy.", ".yyyyyyy.", "..yoooy..", "yyyoaoyyy",
                      "..yoooy..", ".yyyyyyy.", ".yy.y.yy.", "....y...."], x: 0, y: 0,
                     palette: ["y": 0xFFDB31, "o": 0xC36816, "a": 0xFFB724])
        case .autumn:
            p.sprite(["....r....", "...ror...", ".r.rrr.r.", ".rorrror.", "rrrorrrrr",
                      ".rrrorrr.", "...ror...", "..r.r.r..", "....r...."], x: 0, y: 0,
                     palette: ["r": 0xE95627, "o": 0xFFB33A])
        case .winter:
            p.sprite(["....s....", "...sss...", "..w.s.w..", ".s..s..s.", "sssswssss",
                      ".s..s..s.", "..w.s.w..", "...sss...", "....s...."], x: 0, y: 0,
                     palette: ["s": 0xFAFFFF, "w": 0xB9EBFF])
        }
    }
}

enum DayPeriod: String {
    case earlyMorning = "早上", morning = "上午", noon = "中午"
    case afternoon = "下午", dusk = "傍晚", night = "晚上"

    var ink: Color {
        switch self {
        case .night: Color(hex: 0xFFF9E9)
        case .dusk: Color(hex: 0x442653)
        case .earlyMorning: Color(hex: 0x483054)
        default: Color(hex: 0x103752)
        }
    }

    var sky: [Int] {
        switch self {
        case .earlyMorning: [0xA0BAF4, 0xFFD4CF, 0xFFF1B0]
        case .morning: [0x6EC1FA, 0xA3E7FF, 0xFFFFDF]
        case .noon: [0x55D9ED, 0x98F1F1, 0xFFFFC3]
        case .afternoon: [0x83B4F6, 0xB7DFFC, 0xFFE395]
        case .dusk: [0xC099E5, 0xFFA498, 0xFFD067]
        case .night: [0x101C48, 0x273C7E, 0x856DB7]
        }
    }

    var sun: (x: Int, y: Int) {
        switch self {
        case .earlyMorning: (129, 50)
        case .morning: (127, 40)
        case .noon: (137, 35)
        case .afternoon: (149, 42)
        case .dusk: (161, 44)
        case .night: (137, 39)
        }
    }
}
