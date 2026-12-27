import SwiftUI
import PaydayCore

enum Buddy: String, CaseIterable {
    case corgi, deepSeek, claude, chatGPT, gemini, miniMax, kimi, grok, glm

    var shortTitle: String {
        switch self {
        case .corgi: "柯基"
        case .deepSeek: "DeepSeek"
        case .claude: "Claude"
        case .chatGPT: "ChatGPT"
        case .gemini: "Gemini"
        case .miniMax: "MiniMax"
        case .kimi: "Kimi"
        case .grok: "Grok"
        case .glm: "GLM"
        }
    }

    var nickname: String {
        switch self {
        case .corgi: "小狗"
        case .deepSeek: "大肥鱼"
        case .claude: "克劳迪娅"
        case .chatGPT: "小白龙"
        case .gemini: "哈基米"
        case .miniMax: "小大"
        case .kimi: "月月"
        case .grok: "格罗克"
        case .glm: "狐狐"
        }
    }

    var settingsTitle: String { self == .corgi ? shortTitle : "\(shortTitle) · \(nickname)" }
    var title: String { self == .corgi ? shortTitle : "\(shortTitle) 娘" }
    var menuTitle: String { self == .corgi ? title : "\(title) · \(nickname)" }
    var spriteHeight: Int { self == .corgi ? 24 : 26 }

    func progress(season: Season, scheme: ColorScheme) -> (colors: [Color], text: Color) {
        let palette: ([Int], Int)
        switch self {
        case .corgi: return (season.progressColors, .teal)
        case .deepSeek:
            palette = scheme == .dark ? ([0x5B7FE0, 0x6F9BEA, 0x86CDF0], 0x9CC4FF)
                                      : ([0x2F479E, 0x3D62C2, 0x4F97D8], 0x2C4596)
        case .claude:
            palette = scheme == .dark ? ([0xD86A3C, 0xF29455, 0xFFD49A], 0xFFBE8C)
                                      : ([0x9C3E1A, 0xCB5A28, 0xE08434], 0x9C3E1A)
        case .chatGPT:
            palette = scheme == .dark ? ([0x9474D6, 0xB79CEB, 0xE8DCFF], 0xCDB8FF)
                                      : ([0x5F429F, 0x8661C8, 0xAE8BDD], 0x65479F)
        case .gemini:
            palette = scheme == .dark ? ([0x5CC8F0, 0xA78BFA, 0xFF9AD5], 0xFFA3DA)
                                      : ([0x2478C8, 0x7A4FD6, 0xDE4C9E], 0xB02C7C)
        case .miniMax:
            palette = scheme == .dark ? ([0xFF6B62, 0xFF7F92, 0xFFA8C4], 0xFF9DAE)
                                      : ([0xC4283A, 0xE23B58, 0xDB4A7C], 0xB3243F)
        case .kimi:
            palette = scheme == .dark ? ([0x6F86C9, 0x9CC7DC, 0xF5E3A0], 0xF1E2AE)
                                      : ([0x1E2352, 0x3F6C9A, 0x1F8A84], 0x2B3166)
        case .grok:
            palette = scheme == .dark ? ([0xC8627A, 0xD6A184, 0xF0DDB4], 0xEBCF9A)
                                      : ([0x2A1420, 0x86203A, 0xA07A35], 0x6E1A30)
        case .glm:
            palette = scheme == .dark ? ([0x8A93A6, 0xE8EDF6, 0x6FA8FF], 0xDCE6F7)
                                      : ([0x16181F, 0x5B6475, 0x2F6BF0], 0x2A3040)
        }
        return (palette.0.map(Color.init(hex:)), Color(hex: palette.1))
    }

    var fireworks: [Int] {
        switch self {
        case .corgi: FireworkSky.colors
        case .deepSeek: [0x81EFFF, 0xA4BEFF, 0xFFF2AC, 0x75AAFF]
        case .claude: [0xFFAB76, 0xFFE3A5, 0xFF907C, 0xFFF3D6]
        case .chatGPT: [0xD6B3FF, 0xF4E8FF, 0xB2DEFF, 0xFFC4FA]
        case .gemini: [0x7BE5FF, 0xFF9AD5, 0xC5A4FF, 0xFFF48D]
        case .miniMax: [0xFF8681, 0xFFA8C4, 0xFFE89B, 0xFF89BA]
        case .kimi: [0xF5E3A0, 0x86FFEB, 0xA4D9FF, 0xD7CDFF]
        case .grok: [0xFFD884, 0xFF819D, 0xFFECD1, 0xFFA993]
        case .glm: [0x80BFFF, 0xF0F6FF, 0xACB8FF, 0x7DEAFF]
        }
    }

    func message(_ s: PaySnapshot, cheers: Int) -> String {
        func encouragement(night: String, morning: String, before: String, dayOff: String,
                           lunch: String, finished: String, working: [String]) -> [String] {
            switch s.phase {
            case .before:
                switch s.period {
                case .night: [night, before]
                case .earlyMorning, .morning: [morning, before]
                default: [before, "喝口水，慢慢来。"]
                }
            case .dayOff: [dayOff, "今天的时间，留给自己。"]
            case .lunch: [lunch, "吃好，睡好，下午见。"]
            case .finished: [finished, "辛苦啦，今晚好好放松。"]
            case .working: working
            }
        }

        let lines: [String]
        switch self {
        case .corgi:
            switch s.phase {
            case .before:
                switch s.period {
                case .night: lines = ["还没到上班时间，再歇一会儿吧。", "不着急，小狗也在休息。"]
                case .earlyMorning, .morning: lines = ["先吃好早饭，今天慢慢来。", "早上好，先给自己倒杯水。"]
                default: lines = ["离上班还有一会儿，先歇歇。", "喝口水，慢慢来。"]
                }
            case .dayOff: lines = ["今天想怎么过，就怎么过。", "小狗放假，你也放假。"]
            case .lunch: lines = ["午饭慢慢吃，小狗替你看着时间。", "吃好，睡好，下午见。"]
            case .finished: lines = ["今天辛苦了，剩下的时间归你。", "收工！去过自己的生活吧。"]
            case .working:
                let next = s.progress < 0.25 ? "开工啦，每一秒都算数！" :
                    s.progress < 0.5 ? "四分之一到手了，喝口水吧。" :
                    s.progress < 0.75 ? "已经过半，起来伸个懒腰吧。" : "最后一段啦，下班在招手！"
                lines = [next, "摸摸小狗，给自己加点油。", "眼睛看远一点，肩膀放松一点。", "小狗说，你今天干得漂亮！"]
            }
        case .deepSeek:
            lines = encouragement(night: "铁盆收好啦，安心睡吧。", morning: "早饭吃饱，干劲才足！",
                                  before: "铁盆还没响，先歇一会儿。", dayOff: "今天只管干饭和晒太阳。",
                                  lunch: "铁盆敲响，开饭啦！", finished: "收工！去吃惦记了一天的菜。",
                                  working: ["攒一勺干劲，搞定眼前这件事！", "大肥鱼替你敲盆加油！"])
        case .claude:
            lines = encouragement(night: "皮书合上了，今晚做个好梦。", morning: "早安，慢慢翻开新的一页。",
                                  before: "夹好书签，先喝口茶。", dayOff: "今天随心翻几页就好。",
                                  lunch: "给皮书夹个书签，午安。", finished: "今天这一章，收尾得真漂亮。",
                                  working: ["一页一页来，你写得很好。", "克劳迪娅为你折了个书角。"])
        case .chatGPT:
            lines = encouragement(night: "小白龙铺好云朵，晚安啦。", morning: "早安，云端的阳光正好。",
                                  before: "乘朵云，慢悠悠地出发吧。", dayOff: "今天去云海里兜个风吧。",
                                  lunch: "云朵松软，正好打个盹。", finished: "下班啦，乘云回家！",
                                  working: ["小白龙陪你飞过这片云。", "抬头看看，云后面有光。"])
        case .gemini:
            lines = encouragement(night: "香蕉弯弯，月亮也困啦。", morning: "一根香蕉，满格元气！",
                                  before: "哈基米陪你慢慢热身。", dayOff: "今天的香蕉留给野餐吧。",
                                  lunch: "剥根香蕉，给下午充电。", finished: "元气收好，回家玩啦！",
                                  working: ["哈基米给你递根加油香蕉！", "伸个懒腰，元气又回来啦！"])
        case .miniMax:
            lines = encouragement(night: "剧组熄灯啦，安心睡吧。", morning: "早安，今天你是主角。",
                                  before: "开机前，先放松一下肩膀。", dayOff: "剧组放假，自由活动！",
                                  lunch: "剧组开饭，慢慢吃吧。", finished: "今天杀青啦，给自己鼓掌！",
                                  working: ["这条拍得漂亮，继续保持！", "小大给你打板，下一幕加油！"])
        case .kimi:
            lines = encouragement(night: "月光落在琴键上，晚安。", morning: "早安，听一段轻快的前奏。",
                                  before: "月月陪你慢慢找节奏。", dayOff: "今天弹首喜欢的曲子吧。",
                                  lunch: "琴声放轻，午睡一会儿吧。", finished: "收起琴谱，踏着月光回家。",
                                  working: ["跟着自己的节拍，慢慢来。", "月月弹一段，给你伴奏。"])
        case .grok:
            lines = encouragement(night: "大斧靠墙放好，安心休息。", morning: "早安，迎着风出发吧！",
                                  before: "先松松手腕，大斧不急着挥。", dayOff: "大斧也放假，去吹吹风吧。",
                                  lunch: "放下大斧，吃饱再出发。", finished: "收斧回家，今天真够飒！",
                                  working: ["挥起大斧，劈开眼前的难题！", "格罗克为你开路，放心走！"])
        case .glm:
            lines = encouragement(night: "眼罩戴好，狐狐陪你入梦。", morning: "早安，赛博鸡蛋煮好啦！",
                                  before: "学霸也要留点发呆时间。", dayOff: "今天不刷题，陪狐狐晒太阳。",
                                  lunch: "吃颗赛博鸡蛋，戴眼罩午睡。", finished: "今天交卷啦，奖励一颗赛博鸡蛋！",
                                  working: ["狐狐陪你，一次解一道题。", "学霸提醒你，看看远处吧。"])
        }
        let index = ((cheers % lines.count) + lines.count) % lines.count
        return lines[index]
    }

    @MainActor private static var icons: [Buddy: NSImage] = [:]

    @MainActor var menuIcon: NSImage {
        if let icon = Self.icons[self] { return icon }
        let renderer = ImageRenderer(content: Canvas { context, _ in
            context.scaleBy(x: 0.5, y: 0.5)
            PixelArt(context: context).buddy(self, x: 2, y: (36 - spriteHeight) / 2,
                                             step: 2, sleeping: false, blink: false)
        }.frame(width: 18, height: 18))
        renderer.scale = 2
        guard let icon = renderer.nsImage else {
            return NSImage(size: NSSize(width: 18, height: 18))
        }
        icon.isTemplate = false
        Self.icons[self] = icon
        return icon
    }
}
