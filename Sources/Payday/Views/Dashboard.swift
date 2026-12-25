import SwiftUI
import PaydayCore

struct Dashboard: View {
    let store: PaydayStore
    let showMenu: (CGRect) -> Void
    let celebrate: () -> Void
    @State private var cheers = 0

    var body: some View {
        if let snapshot = store.snapshot {
            VStack(spacing: 0) {
                EarningsHero(snapshot: snapshot, hidden: store.hidden, cheers: $cheers,
                             hasUpdate: store.updates.newVersion != nil,
                             togglePrivacy: store.togglePrivacy, showMenu: showMenu)
                DayProgress(snapshot: snapshot)
                    .padding(.horizontal, 21)
                    .padding(.vertical, 17)
                RateStrip(snapshot: snapshot, hidden: store.hidden)
                    .padding(.horizontal, 16)
                HStack(spacing: 9) {
                    Canvas { ctx, _ in
                        ctx.scaleBy(x: 2, y: 2)
                        PixelArt(context: ctx).heart(x: 0, y: 0)
                    }.frame(width: 14, height: 14).accessibilityHidden(true)
                    Text(message(snapshot))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.85)
                    Spacer()
                    if snapshot.phase == .finished {
                        Button("再庆祝一次", action: celebrate).buttonStyle(.link)
                    }
                }
                .frame(minHeight: 24)
                .padding(.horizontal, 21).padding(.vertical, 12)
            }
            .frame(width: 384)
            .background(.regularMaterial)
        }
    }

    private func message(_ s: PaySnapshot) -> String {
        let lines: [String]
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
        return lines[cheers % lines.count]
    }
}

extension PaySnapshot {
    var overrideTitle: String {
        if plan.exceptions[dayKey] != nil { return "今天恢复正常排班" }
        return isWorkday ? "今天改为休息日" : "今天改为工作日"
    }
}

struct EarningsHero: View {
    let snapshot: PaySnapshot
    let hidden: Bool
    @Binding var cheers: Int
    var hasUpdate = false
    let togglePrivacy: () -> Void
    let showMenu: (CGRect) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            Meadow(season: snapshot.season, period: snapshot.period, phase: snapshot.phase)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 9) {
                    HStack(spacing: 6) {
                        Circle().fill(statusTint).frame(width: 7, height: 7)
                        Text(snapshot.phase.label).font(.system(size: 12, weight: .bold))
                    }
                    .padding(.horizontal, 10).frame(height: 25)
                    .foregroundStyle(Color(hex: 0x12365A))
                    .background(.white.opacity(0.76), in: Capsule())
                    Text("\(snapshot.month)月\(snapshot.day)日  周\(Display.weekdayNames[snapshot.weekday - 1])")
                        .font(.system(size: 12, weight: .semibold))
                    HStack(spacing: 5) {
                        Canvas { ctx, _ in
                            ctx.scaleBy(x: 1.5, y: 1.5)
                            snapshot.season.emblem(PixelArt(context: ctx))
                        }.frame(width: 14, height: 14).accessibilityHidden(true)
                        Text("\(snapshot.season.rawValue) · \(snapshot.period.rawValue)")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    Spacer()
                    action(hidden ? "eye.slash.fill" : "eye.fill", hidden ? "显示金额" : "隐藏金额", togglePrivacy)
                    GeometryReader { menuButton in
                        action("ellipsis", hasUpdate ? "设置与更多操作，有新版本" : "设置与更多操作") {
                            showMenu(menuButton.frame(in: .global))
                        }
                        .overlay(alignment: .topTrailing) {
                            if hasUpdate {
                                Circle().fill(.orange).frame(width: 7, height: 7)
                                    .overlay(Circle().stroke(.white, lineWidth: 1))
                                    .allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                    }.frame(width: 29, height: 29)
                }.lineLimit(1).padding(.trailing, 15)
                Text("今天已赚")
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.top, 16)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("¥").font(.system(size: 30, weight: .bold, design: .rounded))
                    Text(hidden ? "••••" : Display.earnings(snapshot))
                        .font(.system(size: 47, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: false))
                        .animation(reduceMotion || hidden ? nil : .easeOut(duration: 0.18), value: snapshot.earned)
                        .id("\(hidden)-\(snapshot.phase)")
                }
                .lineLimit(1).minimumScaleFactor(0.46)
                .frame(width: 208, height: 55, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            .foregroundStyle(snapshot.period.ink)
            .padding(.top, 15).padding(.leading, 20)
            Button {
                cheers += 1
            } label: {
                Color.clear.frame(width: 150, height: 100).contentShape(Rectangle())
                    .overlay(alignment: .top) {
                        if cheers > 0 && !reduceMotion { FloatingHeart().id(cheers) }
                    }
            }.buttonStyle(.plain).offset(x: 230, y: 110)
                .accessibilityLabel("摸摸小狗，换一句鼓励").help("摸摸小狗")
        }
    }

    private var statusTint: Color {
        switch snapshot.phase {
        case .working: Color(hex: 0x0BAB69)
        case .lunch: Color(hex: 0xEF8E1C)
        default: Color(hex: 0x7773DD)
        }
    }

    private func action(_ icon: String, _ title: String, _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 29, height: 29)
                .background(.white.opacity(snapshot.period == .night ? 0.17 : 0.55), in: Circle())
                .contentShape(Circle())
        }.buttonStyle(.plain).help(title).accessibilityLabel(title)
    }
}

private struct DayProgress: View {
    let snapshot: PaySnapshot

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("工作进度").font(.system(size: 14, weight: .semibold))
                Text((floor(snapshot.progress * 1000) / 10).formatted(.number.precision(.fractionLength(0...1))) + "%")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.teal)
                Spacer()
                Text(countdownTitle).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                if snapshot.countdown > 0 {
                    Text(Display.countdown(snapshot.countdown))
                        .font(.system(size: 15, weight: .bold, design: .rounded)).monospacedDigit()
                }
            }
            GeometryReader { geo in
                let width = geo.size.width * snapshot.progress
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.08))
                    if width > 0 {
                        Capsule().fill(LinearGradient(colors: snapshot.season.progressColors,
                                                      startPoint: .leading, endPoint: .trailing))
                            .frame(width: width)
                    }
                }
            }.frame(height: 9)
            HStack {
                Text(Display.time(snapshot.plan.start))
                Spacer()
                if snapshot.plan.lunchEnabled {
                    Image(systemName: "cup.and.saucer.fill")
                    Text("\(Display.time(snapshot.plan.lunchStart)) – \(Display.time(snapshot.plan.lunchEnd))")
                } else {
                    Text("无午休")
                }
                Spacer()
                Text(Display.time(snapshot.plan.end))
            }
            .font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
        }
    }

    private var countdownTitle: String {
        switch snapshot.phase {
        case .before: "距上班"
        case .working: "距下班"
        case .lunch: "午休剩余"
        case .finished: "已完成 " + Display.duration(snapshot.elapsed)
        case .dayOff: "今天不计薪"
        }
    }
}

private struct FloatingHeart: View {
    @State private var rising = false
    var body: some View {
        Image(systemName: "heart.fill")
            .foregroundStyle(Color(hex: 0xFF5067))
            .font(.system(size: 18))
            .offset(y: rising ? -32 : 10)
            .opacity(rising ? 0 : 1)
            .onAppear { withAnimation(.easeOut(duration: 0.8)) { rising = true } }
    }
}
