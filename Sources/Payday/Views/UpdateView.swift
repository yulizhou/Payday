import SwiftUI
import PaydayCore

struct UpdateView: View {
    @Bindable var updates: UpdateStore
    let close: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            BuddyIcon().frame(width: 58, height: 58)
            VStack(spacing: 14) {
                status
            }
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 112)
            .background(.background.opacity(0.65), in: RoundedRectangle(cornerRadius: 14))
            Divider()
            HStack {
                Text("当前版本 \(updates.currentVersionDisplay)" + (updates.currentBuild.map { " (\($0))" } ?? ""))
                    .foregroundStyle(.secondary)
                Spacer()
                Toggle("每天自动检查更新", isOn: $updates.automatic).toggleStyle(.checkbox)
            }.font(.caption)
        }
        .padding(20)
        .frame(width: 360)
        .fixedSize(horizontal: false, vertical: true)
        .background(.regularMaterial)
        .disabled(updates.isInstalling)
    }

    @ViewBuilder private var status: some View {
        switch updates.phase {
        case .idle, .checking:
            spinner("正在检查更新…")
        case .current:
            Text("已是最新版")
            HStack {
                Button("重新检查") { Task { await updates.check() } }
                done
            }
        case .available(let release):
            Text("Payday \(release.version.description) 可以更新了")
            HStack {
                Link("查看更新内容", destination: release.page)
                Button("更新并重启") { updates.start() }.buttonStyle(.borderedProminent)
            }
        case .downloading(let release, let progress):
            Text("正在下载 Payday \(release.version.description)")
            if progress < 0 {
                ProgressView().progressViewStyle(.linear)
            } else {
                HStack {
                    ProgressView(value: progress)
                    Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                }
            }
            Button("取消") { updates.cancel() }
        case .verifying:
            spinner("正在校验安装包…")
            Button("取消") { updates.cancel() }
        case .ready:
            Text(updates.settingsWindowOpen ? "已下载好。保存或关闭「工资与作息」后即可重启" : "已下载好，重启即可更新")
            Button("重启") { Task { await updates.install() } }
                .buttonStyle(.borderedProminent).disabled(updates.settingsWindowOpen)
        case .installing:
            spinner("正在重启…")
        case .updated(let version):
            Text("已更新到 \(version)")
            done
        case .failed(let error, let release):
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(error.localizedDescription).textSelection(.enabled)
            HStack {
                Link(error.linkTitle, destination: release?.page ?? Release.releasesPage)
                if error.canRetry { Button("重试") { Task { await updates.check() } } }
                done
            }
        }
    }

    private var done: some View {
        Button("好", action: close).keyboardShortcut(.defaultAction)
    }

    private func spinner(_ text: String) -> some View {
        HStack {
            ProgressView().controlSize(.small)
            Text(text)
        }
    }
}
