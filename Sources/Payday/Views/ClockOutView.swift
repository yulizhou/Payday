import SwiftUI

struct ClockOutView: View {
    let automatic: Bool
    var buddy: Buddy = .corgi
    let close: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var touched = Date()
    @State private var leaving: Date?
    @State private var shotCount = 0
    @State private var shots: [FireworkSky.Burst] = []
    @State private var paused = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: paused || reduceMotion)) { tick in
            let now = max(start, tick.date)
            ClockOutCard(time: now.timeIntervalSince(start), bursts: shots,
                         exitTime: leaving.map { max(0, now.timeIntervalSince($0)) },
                         still: reduceMotion, buddy: buddy, fire: fire, restart: restart, home: home, close: close)
        }
        .task(id: touched) {
            do {
                try await Task.sleep(for: .seconds(5.8))
                guard leaving == nil else { return }
                paused = true
                if automatic {
                    try await Task.sleep(for: .seconds(6))
                    home()
                }
            } catch { return }
        }
        .task(id: leaving) {
            guard leaving != nil else { return }
            do {
                try await Task.sleep(for: .milliseconds(930))
                close()
            } catch { return }
        }
    }

    private func fire(_ point: CGPoint) {
        guard leaving == nil else { return }
        let colors = buddy.fireworks
        let time = Date.now.timeIntervalSince(start)
        let next = FireworkSky.Burst(point: CGPoint(x: point.x / 2, y: min(88, point.y / 2)),
                                    start: time, color: colors[shotCount % colors.count],
                                    paw: shotCount.isMultiple(of: 2))
        shotCount += 1
        shots = Array((shots + [next]).suffix(reduceMotion ? 1 : 7))
        touched = .now
        paused = false
    }

    private func restart() {
        start = .now
        touched = start
        leaving = nil
        shotCount = 0
        shots = []
        paused = false
    }

    private func home() {
        if reduceMotion { close(); return }
        if leaving == nil {
            leaving = .now
            paused = false
        }
    }
}

struct ClockOutCard: View {
    let time: Double
    let bursts: [FireworkSky.Burst]
    let exitTime: Double?
    let still: Bool
    var buddy: Buddy = .corgi
    var fire: (CGPoint) -> Void = { _ in }
    var restart: () -> Void = {}
    var home: () -> Void = {}
    var close: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                FireworkSky(time: time, bursts: bursts, exitTime: exitTime, still: still, buddy: buddy)
                VStack(spacing: 6) {
                    Text(still || exitTime == nil ? "下班啦！" : "回家咯！")
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(hex: 0xFFF6CA))
                        .shadow(color: Color(hex: 0x5D285C), radius: 0, y: 3)
                    Text("接下来的时间，归你啦。")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .padding(.top, 31)
                .scaleEffect(still ? 1 : 1 + 0.08 * max(0, 1 - abs(time - 1.4) * 5))
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { point in fire(point) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("下班啦！点一下夜空放烟花")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { fire(CGPoint(x: 72, y: 78)) }
            .overlay(alignment: .topTrailing) {
                Button(action: close) {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
                        .frame(width: 24, height: 24).background(.white.opacity(0.14), in: Circle())
                }.buttonStyle(.plain).foregroundStyle(.white).padding(12)
                    .help("关闭").accessibilityLabel("关闭").keyboardShortcut(.cancelAction)
            }
            HStack(spacing: 13) {
                Label("点夜空放烟花", systemImage: "sparkles")
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(Color(hex: 0xE9DDFB))
                Spacer()
                Button(action: restart) {
                    Label("重播", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                }.buttonStyle(.plain)
                Button(action: home) {
                    Label("带\(buddy.nickname)回家", systemImage: buddy.homeSymbol)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(hex: 0x452345))
                        .padding(.horizontal, 15).frame(height: 34)
                        .background(Color(hex: 0xFFDA79), in: Capsule())
                }.buttonStyle(.plain)
            }
            .padding(.horizontal, 18).frame(height: 56)
        }
        .frame(width: 432)
        .background(Color(hex: 0x272044))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

extension Buddy {
    var homeSymbol: String {
        switch self {
        case .corgi: "pawprint.fill"
        case .deepSeek: "fish.fill"
        case .claude: "book.closed.fill"
        case .chatGPT: "cloud.fill"
        case .gemini: "cat.fill"
        case .miniMax: "movieclapper.fill"
        case .kimi: "pianokeys"
        case .grok: "crown.fill"
        case .glm: "graduationcap.fill"
        }
    }
}
