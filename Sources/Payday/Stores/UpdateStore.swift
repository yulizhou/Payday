import Foundation
import Observation
import os
import PaydayCore

enum UpdateError: LocalizedError, Equatable, Sendable {
    case network, notFound, invalidRelease, checksumMismatch, verificationFailed
    case unsupportedOS(String)
    case invalidLocation, permissionDenied, anotherInstanceRunning, bundleChanged
    case launchFailed(currentVersion: String)
    case rollbackFailed(backupPath: String)
    case installFailed

    var errorDescription: String? {
        switch self {
        case .network: "暂时连不上 GitHub，请稍后再试。"
        case .notFound: "没有找到适用于这台 Mac 的安装包。"
        case .invalidRelease: "暂时无法读取新版本信息，请稍后再试。"
        case .checksumMismatch, .verificationFailed: "安装包没有通过校验，当前版本未改动。"
        case .unsupportedOS(let version): "这个版本需要 macOS \(version) 或更高版本。"
        case .invalidLocation: "把 Payday 拖进「应用程序」并重新打开，就能自动更新。"
        case .permissionDenied: "当前账户不能更新这个应用，请手动替换。"
        case .anotherInstanceRunning: "还有另一个 Payday 正在运行，请先关闭后再更新。"
        case .bundleChanged: "Payday 已被其他方式替换，请重新打开应用。"
        case .launchFailed(let version): "新版没有成功启动，已恢复到 \(version)。"
        case .rollbackFailed(let path): "新版启动失败，且无法自动恢复旧版。旧版保留在：\(path)"
        case .installFailed: "替换应用失败，当前版本未改动。"
        }
    }

    var canRetry: Bool {
        switch self {
        case .network, .invalidRelease, .anotherInstanceRunning, .checksumMismatch, .installFailed: true
        default: false
        }
    }

    var linkTitle: String {
        if case .unsupportedOS = self { return "查看更新内容" }
        return "前往下载"
    }
}

final class UpdateRedirects: NSObject, URLSessionTaskDelegate, Sendable {
    private let history = OSAllocatedUnfairLock(initialState: [URL]())
    var urls: [URL] { history.withLock { $0 } }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        guard let url = request.url, Release.isAllowedURL(url) else { return nil }
        return history.withLock { urls in
            guard urls.count < 8 else { return nil }
            urls.append(url)
            return request
        }
    }
}

struct UpdateClient: Sendable {
    let latest: @Sendable () async throws -> Release
    let download: @Sendable (Release, @escaping @Sendable (Double) -> Void) async throws -> Data

    static let live = UpdateClient {
        let arm = UpdateInstaller.machineArchitecture == kCFBundleExecutableArchitectureARM64
        let asset = arm ? "Payday-macOS-arm64.zip" : "Payday-macOS-x86_64.zip"
        let redirects = UpdateRedirects()
        let data = try await fetch(Release.latestChecksumURL(asset: asset), redirects: redirects,
                                   maxBytes: 4096, timeout: 15)
        guard let release = Release(redirects: redirects.urls, checksum: data, asset: asset)
        else { throw UpdateError.invalidRelease }
        return release
    } download: { release, progress in
        try await fetch(release.archive, redirects: UpdateRedirects(), maxBytes: 50 * 1024 * 1024,
                        timeout: 600, progress: progress)
    }

    // Stream both responses so even a chunked checksum cannot exceed its budget.
    static func fetch(_ url: URL, redirects: UpdateRedirects, maxBytes: Int, timeout: TimeInterval,
                      config: URLSessionConfiguration = .ephemeral,
                      progress: (@Sendable (Double) -> Void)? = nil) async throws -> Data {
        guard Release.isAllowedURL(url) else { throw UpdateError.invalidRelease }
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = timeout
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        do {
            return try await read(url, session: session, redirects: redirects, maxBytes: maxBytes, progress: progress)
        } catch let error as UpdateError {
            throw error
        } catch {
            try Task.checkCancellation()
            throw UpdateError.network
        }
    }

    private static func read(_ url: URL, session: URLSession, redirects: UpdateRedirects,
                             maxBytes: Int, progress: (@Sendable (Double) -> Void)?) async throws -> Data {
        let (bytes, response) = try await session.bytes(for: URLRequest(url: url), delegate: redirects)
        guard let finalURL = response.url, Release.isAllowedURL(finalURL) else { throw UpdateError.invalidRelease }
        let status = (response as? HTTPURLResponse)?.statusCode
        if status == 404 { throw UpdateError.notFound }
        guard status == 200 else { throw UpdateError.network }
        let length = response.expectedContentLength
        guard length <= maxBytes else { throw UpdateError.invalidRelease }
        if length <= 0 { progress?(-1) }
        var data = Data()
        if length > 0 { data.reserveCapacity(Int(length)) }
        var percent = 1
        for try await byte in bytes {
            guard data.count < maxBytes else { throw UpdateError.invalidRelease }
            data.append(byte)
            if data.count.isMultiple(of: 4096) { try Task.checkCancellation() }
            if length > 0, percent < 100, data.count * 100 >= Int(length) * percent {
                let value = min(99, data.count * 100 / Int(length))
                progress?(Double(value) / 100)
                percent = value + 1
            }
        }
        try Task.checkCancellation()
        progress?(1)
        return data
    }
}

@Observable @MainActor
final class UpdateStore {
    enum Phase: Equatable {
        case idle, checking, current, available(Release), downloading(Release, Double), verifying(Release)
        case ready(Release, URL), installing(Release), updated(String), failed(UpdateError, Release?)
    }

    private let defaults: UserDefaults
    private let client: UpdateClient
    private let installer: UpdateInstaller
    private let automaticChecksAllowed: Bool
    private let log = Logger(subsystem: "app.payday.menubar", category: "update")
    let currentVersion: AppVersion?
    let currentVersionDisplay: String
    let currentBuild: String?
    private(set) var phase: Phase = .idle
    private(set) var newVersion: String? {
        didSet { defaults.set(newVersion, forKey: "availableVersion") }
    }
    var automatic: Bool {
        didSet { defaults.set(!automatic, forKey: "skipUpdateChecks") }
    }
    var settingsWindowOpen = false
    @ObservationIgnored var onBeginInstall: (() -> Void)?
    @ObservationIgnored var onFinishInstall: (() -> Void)?
    @ObservationIgnored var onInstallReverted: (() -> Void)?
    @ObservationIgnored private var checking: Task<Void, Never>?
    @ObservationIgnored private var manual = false
    @ObservationIgnored private(set) var preparation: UpdatePreparation?
    @ObservationIgnored private var download: Task<Void, Never>?
    @ObservationIgnored private var attempt = UUID()

    nonisolated static var automaticByDefault: Bool {
        #if DEBUG
        false
        #else
        !CommandLine.arguments.contains("--verify")
        #endif
    }

    init(defaults: UserDefaults = .standard, client: UpdateClient = .live, installer: UpdateInstaller = .live,
         currentVersion: AppVersion? = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String).flatMap(AppVersion.init),
         currentBuild: String? = Bundle.main.infoDictionary?["CFBundleVersion"] as? String,
         automaticChecksAllowed: Bool = UpdateStore.automaticByDefault) {
        self.defaults = defaults
        self.client = client
        self.installer = installer
        self.currentVersion = currentVersion
        self.currentBuild = currentBuild
        currentVersionDisplay = currentVersion?.description ?? "开发版"
        self.automaticChecksAllowed = automaticChecksAllowed
        automatic = !defaults.bool(forKey: "skipUpdateChecks")
        if let text = defaults.string(forKey: "availableVersion"), let version = AppVersion(text),
           currentVersion.map({ version > $0 }) ?? true {
            newVersion = text
        } else {
            defaults.removeObject(forKey: "availableVersion")
        }
    }

    var isInstalling: Bool {
        if case .installing = phase { return true }
        return false
    }

    private var canCheck: Bool {
        switch phase {
        case .idle, .current, .available, .failed, .updated: true
        default: false
        }
    }

    func checkIfDue(now: Date = .now) async {
        guard automatic, automaticChecksAllowed, canCheck else { return }
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: now)
        let day = parts.year! * 10000 + parts.month! * 100 + parts.day!
        guard defaults.integer(forKey: "updateCheckedDay") != day else { return }
        defaults.set(day, forKey: "updateCheckedDay")
        await check(manually: false)
    }

    func check() async { await check(manually: true) }

    private func check(manually: Bool) async {
        if let checking {
            if manually {
                manual = true
                phase = .checking
            }
            await checking.value
            return
        }
        guard canCheck else { return }
        let previous = phase
        manual = manually
        switch previous {
        case .available, .updated:
            if manually { phase = .checking }
        default: phase = .checking
        }
        let task = Task {
            defer { if !Task.isCancelled { checking = nil } }
            log.info("Checking for updates")
            do {
                let release = try await client.latest()
                guard !Task.isCancelled else { return }
                log.info("Latest version \(release.version.description, privacy: .public)")
                if let currentVersion, release.version <= currentVersion {
                    newVersion = nil
                    if !manual, case .updated = previous { phase = previous }
                    else { phase = .current }
                } else {
                    newVersion = release.version.description
                    phase = .available(release)
                }
            } catch {
                guard !Task.isCancelled else { return }
                let reason = error as? UpdateError ?? .network
                record(reason)
                phase = manual ? .failed(reason, nil) : previous
            }
        }
        checking = task
        await task.value
    }

    private func record(_ error: UpdateError) {
        let category = String(describing: error).prefix(while: { $0 != "(" })
        log.error("Update failed: \(String(category), privacy: .public)")
    }

    func start() {
        guard case .available(let release) = phase else { return }
        checking?.cancel()
        checking = nil
        do { try installer.checkEligibility(currentVersion: currentVersion) }
        catch {
            let reason = error as? UpdateError ?? .installFailed
            record(reason)
            phase = .failed(reason, release)
            return
        }
        log.info("Downloading \(release.version.description, privacy: .public)")
        phase = .downloading(release, 0)
        let id = UUID()
        attempt = id
        download = Task {
            defer { if attempt == id { download = nil } }
            do {
                let data = try await client.download(release) { value in
                    Task { @MainActor in
                        guard self.attempt == id, case .downloading(_, let last) = self.phase,
                              value >= last || (value < 0 && last == 0) else { return }
                        self.phase = .downloading(release, value)
                    }
                }
                try Task.checkCancellation()
                let handle = UpdatePreparation()
                preparation = handle
                defer { if preparation === handle { preparation = nil } }
                phase = .verifying(release)
                log.info("Verifying update")
                let staged = try await installer.prepare(archiveData: data, release: release,
                                                         currentVersion: currentVersion, preparation: handle)
                guard !Task.isCancelled else { installer.cleanup(staged); return }
                phase = .ready(release, staged)
                if !settingsWindowOpen { await install() }
            } catch {
                guard !Task.isCancelled else { return }
                let reason = error as? UpdateError ?? .network
                record(reason)
                phase = .failed(reason, release)
            }
        }
    }

    func cancel() {
        switch phase {
        case .downloading(let release, _), .verifying(let release):
            download?.cancel()
            preparation?.terminateCleanup()
            preparation = nil
            phase = .available(release)
        default: break
        }
    }

    func terminateCleanup() {
        guard !isInstalling else { return }
        checking?.cancel()
        checking = nil
        cancel()
        cleanupStaging()
    }

    func cleanupStaging() {
        guard case .ready(let release, let staged) = phase else { return }
        installer.cleanup(staged)
        phase = .available(release)
    }

    func install() async {
        guard case .ready(let release, let staged) = phase, !settingsWindowOpen else { return }
        var began = false
        do {
            try installer.checkEligibility(currentVersion: currentVersion)
            phase = .installing(release)
            log.info("Installing \(release.version.description, privacy: .public)")
            began = true
            onBeginInstall?()
            try await installer.commit(stagedApp: staged, release: release, currentVersion: currentVersion)
            newVersion = nil
            onFinishInstall?()
        } catch {
            let reason = error as? UpdateError ?? .installFailed
            record(reason)
            switch reason {
            case .rollbackFailed, .launchFailed: break // The installer owns cleanup after the swap.
            default: installer.cleanup(staged)
            }
            phase = .failed(reason, release)
            if began { onInstallReverted?() }
        }
    }

    func markUpdated() {
        newVersion = nil
        phase = .updated(currentVersionDisplay)
    }
}
