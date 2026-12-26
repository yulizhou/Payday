import AppKit
import CryptoKit
import Darwin
import PaydayCore
import Security
import os

// One handle per attempt, including the interval between validation and the main actor accepting the app.
final class UpdatePreparation: Sendable {
    private struct State {
        var process: Process?
        var directory: URL?
        var cancelled = false
    }
    private let state = OSAllocatedUnfairLock(initialState: State())
    private let running = DispatchGroup()
    var directory: URL? { state.withLock { $0.directory } }

    func createDirectory(for app: URL) throws -> URL {
        try state.withLock {
            guard !$0.cancelled else { throw CancellationError() }
            let directory = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                        appropriateFor: app, create: true)
            $0.directory = directory
            return directory
        }
    }

    func run(_ process: Process) throws {
        try state.withLock {
            guard !$0.cancelled else { throw CancellationError() }
            try process.run()
            running.enter()
            $0.process = process
        }
        process.waitUntilExit()
        state.withLock { $0.process = nil }
        running.leave()
        try Task.checkCancellation()
        guard process.terminationStatus == 0 else { throw UpdateError.verificationFailed }
    }

    func cancel() {
        state.withLock {
            $0.cancelled = true
            if let process = $0.process, process.isRunning { process.terminate() }
        }
    }

    func terminateCleanup() {
        cancel()
        running.wait()
        if let directory { try? FileManager.default.removeItem(at: directory) }
    }
}

struct UpdateInstaller: Sendable {
    static let live = UpdateInstaller(
        bundleURL: Bundle.main.bundleURL,
        allowedParentDirectories: FileManager.default.urls(for: .applicationDirectory, in: .localDomainMask)
            + FileManager.default.urls(for: .applicationDirectory, in: .userDomainMask)
    )

    static var machineArchitecture: Int {
        #if arch(arm64)
        return kCFBundleExecutableArchitectureARM64
        #else
        var translated: Int32 = 0
        var size = MemoryLayout.size(ofValue: translated)
        sysctlbyname("sysctl.proc_translated", &translated, &size, nil, 0)
        return translated == 1 ? kCFBundleExecutableArchitectureARM64 : kCFBundleExecutableArchitectureX86_64
        #endif
    }

    let bundleURL: URL
    let allowedParentDirectories: [URL]
    var bundleIdentifier = "app.payday.menubar"
    var otherInstancesRunning: @Sendable (String) -> Bool = { identifier in
        NSRunningApplication.runningApplications(withBundleIdentifier: identifier).contains {
            $0.processIdentifier != ProcessInfo.processInfo.processIdentifier && !$0.isTerminated
        }
    }
    var launch: @MainActor @Sendable (URL) async throws -> Bool = { url in
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        config.activates = false
        config.addsToRecentItems = false
        config.arguments = ["--updated"]
        let app = try await NSWorkspace.shared.openApplication(at: url, configuration: config)
        for _ in 0..<100 {
            if app.isTerminated { return false }
            if app.isFinishedLaunching { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        guard app.isFinishedLaunching else {
            if !app.isTerminated { app.forceTerminate() }
            return false
        }
        for _ in 0..<10 {
            try await Task.sleep(for: .milliseconds(100))
            if app.isTerminated { return false }
        }
        return true
    }
    var osVersion = ProcessInfo.processInfo.operatingSystemVersion
    var expectedArchitecture = machineArchitecture

    private func info(_ app: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: app.appendingPathComponent("Contents/Info.plist")) else { return nil }
        return try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    }

    func checkEligibility(currentVersion: AppVersion?) throws {
        let parent = bundleURL.deletingLastPathComponent().resolvingSymlinksInPath()
        guard bundleURL.pathExtension == "app",
              allowedParentDirectories.contains(where: { $0.resolvingSymlinksInPath().path == parent.path })
        else { throw UpdateError.invalidLocation }
        // Fetch fresh metadata even if the bundle was replaced during the download.
        let target = URL(fileURLWithPath: bundleURL.path)
        guard let values = try? target.resourceValues(forKeys: [.isSymbolicLinkKey, .volumeIsReadOnlyKey])
        else { throw UpdateError.bundleChanged }
        guard values.isSymbolicLink == false else { throw UpdateError.invalidLocation }
        guard values.volumeIsReadOnly != true, FileManager.default.isWritableFile(atPath: parent.path),
              FileManager.default.isWritableFile(atPath: target.path) else { throw UpdateError.permissionDenied }
        guard let plist = info(target), plist["CFBundleIdentifier"] as? String == bundleIdentifier,
              currentVersion == nil || plist["CFBundleShortVersionString"] as? String == currentVersion?.description
        else { throw UpdateError.bundleChanged }
        if otherInstancesRunning(bundleIdentifier) { throw UpdateError.anotherInstanceRunning }
    }

    var extractionProcess: @Sendable (URL, URL) -> Process = { zip, extract in
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-x", "-k", "--norsrc", zip.path, extract.path]
        process.standardError = FileHandle.nullDevice
        return process
    }

    private static let expandedLimit = 128 * 1024 * 1024

    // Read only the central directory totals. Ignore user-defined zipinfo options and locale.
    static func preflight(_ zip: URL, preparation: UpdatePreparation) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-Z", "-t", zip.path]
        process.environment = ["LC_ALL": "C"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try preparation.run(process)
        let summary = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let fields = summary.split(separator: " ")
        guard fields.count >= 5, fields[4] == "uncompressed,", let size = Int(fields[2]),
              (1...expandedLimit).contains(size) else { throw UpdateError.verificationFailed }
    }

    func prepare(archiveData: Data, release: Release, currentVersion: AppVersion?,
                 preparation: UpdatePreparation = UpdatePreparation()) async throws -> URL {
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            let hash = SHA256.hash(data: archiveData).map { String(format: "%02x", $0) }.joined()
            guard hash == release.sha256 else { throw UpdateError.checksumMismatch }
            let fm = FileManager.default
            let directory = try preparation.createDirectory(for: bundleURL)
            do {
                let zip = directory.appendingPathComponent("update.zip")
                let extract = directory.appendingPathComponent("extract")
                try fm.createDirectory(at: extract, withIntermediateDirectories: false)
                try archiveData.write(to: zip)
                try Task.checkCancellation()
                try Self.preflight(zip, preparation: preparation)
                try preparation.run(extractionProcess(zip, extract))
                try fm.removeItem(at: zip)
                try Task.checkCancellation()
                guard try entries(extract).map(\.lastPathComponent) == ["Payday.app"]
                else { throw UpdateError.verificationFailed }
                let app = extract.appendingPathComponent("Payday.app")
                try validate(app, release: release, currentVersion: currentVersion)
                try Task.checkCancellation()
                return app
            } catch {
                try? fm.removeItem(at: directory)
                throw error
            }
        }
        return try await withTaskCancellationHandler {
            do { return try await worker.value }
            catch let error as UpdateError { throw error }
            catch is CancellationError { throw CancellationError() }
            catch { throw UpdateError.verificationFailed }
        } onCancel: {
            worker.cancel()
            preparation.cancel()
        }
    }

    // Foundation directory enumerators hide AppleDouble files, including those left by --norsrc.
    private func entries(_ folder: URL) throws -> [URL] {
        guard let dir = opendir(folder.path) else { throw UpdateError.verificationFailed }
        defer { closedir(dir) }
        var files: [URL] = []
        while true {
            errno = 0
            guard let entry = readdir(dir) else {
                guard errno == 0 else { throw UpdateError.verificationFailed }
                return files
            }
            let name = withUnsafeBytes(of: entry.pointee.d_name) {
                String(bytes: $0.prefix(Int(entry.pointee.d_namlen)), encoding: .utf8)
            }
            guard let name else { throw UpdateError.verificationFailed }
            if name != "." && name != ".." { files.append(folder.appendingPathComponent(name, isDirectory: false)) }
        }
    }

    func validate(_ app: URL, release: Release, currentVersion: AppVersion?) throws {
        let root = try app.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        let keys: Set<URLResourceKey> = [.isSymbolicLinkKey, .fileSizeKey, .totalFileSizeKey,
                                         .linkCountKey, .isRegularFileKey, .isDirectoryKey]
        guard root.isDirectory == true, root.isSymbolicLink == false else { throw UpdateError.verificationFailed }
        var files = try entries(app)
        var metadata: [URL] = []
        var remaining = Self.expandedLimit
        while let file = files.popLast() {
            try Task.checkCancellation()
            let values = try file.resourceValues(forKeys: keys)
            guard values.isSymbolicLink == false, file.standardizedFileURL.path.hasPrefix(app.standardizedFileURL.path + "/")
            else { throw UpdateError.verificationFailed }
            if values.isDirectory == true {
                files += try entries(file)
                continue
            }
            guard values.isRegularFile == true, (values.linkCount ?? 1) == 1,
                  let size = values.totalFileSize ?? values.fileSize, (0...remaining).contains(size)
            else { throw UpdateError.verificationFailed }
            remaining -= size
            // --norsrc can leave AppleDouble sidecars from ditto archives.
            if file.lastPathComponent.hasPrefix("._") {
                let handle = try FileHandle(forReadingFrom: file)
                defer { try? handle.close() }
                if try handle.read(upToCount: 8) == Data([0, 5, 0x16, 7, 0, 2, 0, 0]) {
                    metadata.append(file)
                }
            }
        }
        for file in metadata { try FileManager.default.removeItem(at: file) }
        guard let plist = info(app),
              plist["CFBundleIdentifier"] as? String == bundleIdentifier,
              plist["CFBundlePackageType"] as? String == "APPL",
              plist["CFBundleExecutable"] as? String == "Payday",
              let text = plist["CFBundleShortVersionString"] as? String,
              let version = AppVersion(text), version == release.version,
              currentVersion.map({ version > $0 }) ?? true else { throw UpdateError.verificationFailed }
        if let minimum = plist["LSMinimumSystemVersion"] {
            guard let minimum = minimum as? String else { throw UpdateError.verificationFailed }
            let parts = minimum.split(separator: ".", omittingEmptySubsequences: false)
            let numbers = parts.compactMap { Int($0) }
            guard (1...3).contains(parts.count), numbers.count == parts.count,
                  parts.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }) else { throw UpdateError.verificationFailed }
            let required = numbers + [0, 0]
            if (required[0], required[1], required[2]) > (osVersion.majorVersion, osVersion.minorVersion, osVersion.patchVersion) {
                throw UpdateError.unsupportedOS(minimum)
            }
        }

        let binary = app.appendingPathComponent("Contents/MacOS/Payday")
        guard try binary.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true,
              FileManager.default.isExecutableFile(atPath: binary.path),
              let architectures = CFBundleCopyExecutableArchitecturesForURL(binary as CFURL) as? [NSNumber],
              architectures.contains(NSNumber(value: expectedArchitecture)) else { throw UpdateError.verificationFailed }

        var code: SecStaticCode?
        var requirement: SecRequirement?
        let identifier = "identifier \"\(bundleIdentifier)\"" as CFString
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate)
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(identifier, [], &requirement) == errSecSuccess, let requirement,
              SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess
        else { throw UpdateError.verificationFailed }
    }

    func cleanup(_ stagedApp: URL) {
        let extract = stagedApp.deletingLastPathComponent()
        guard stagedApp.lastPathComponent == "Payday.app", extract.lastPathComponent == "extract" else { return }
        try? FileManager.default.removeItem(at: extract.deletingLastPathComponent())
    }

    func commit(stagedApp: URL, release: Release, currentVersion: AppVersion?) async throws {
        func swap() throws {
            guard renamex_np(stagedApp.path, bundleURL.path, UInt32(RENAME_SWAP)) == 0 else {
                throw errno == EACCES || errno == EPERM ? UpdateError.permissionDenied : UpdateError.installFailed
            }
        }
        try swap()
        // Until launch succeeds the staged path contains the only backup.
        guard (try? await launch(bundleURL)) == true else {
            do { try swap() }
            catch { throw UpdateError.rollbackFailed(backupPath: stagedApp.path) }
            cleanup(stagedApp)
            throw UpdateError.launchFailed(currentVersion: currentVersion?.description ?? "旧版")
        }
        cleanup(stagedApp)
    }
}
