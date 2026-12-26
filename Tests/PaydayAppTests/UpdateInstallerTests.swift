import CryptoKit
import XCTest
import PaydayCore
@testable import Payday

func testRelease(_ data: Data = Data(), version: String = "2.0.0") -> Release {
    let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    let url = Release.releasesPage.appendingPathComponent("download/v\(version)/test.zip.sha256")
    return Release(redirects: [url], checksum: Data("\(hash)  test.zip\n".utf8), asset: "test.zip")!
}

final class UpdateFixture: Sendable {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let identifier = "app.payday.tests"
    let current = AppVersion("1.0.0")!
    var target: URL { root.appendingPathComponent("Payday.app") }
    var source: URL { root.appendingPathComponent("source/Payday.app") }
    var installer: UpdateInstaller {
        UpdateInstaller(bundleURL: target, allowedParentDirectories: [root], bundleIdentifier: identifier,
                        otherInstancesRunning: { _ in false }, launch: { _ in true })
    }

    init(version: String = "2.0.0", id: String? = nil, minimum: String = "14.0") throws {
        try makeApp(target, version: "1.0.0", id: identifier, minimum: "14.0")
        try makeApp(source, version: version, id: id ?? identifier, minimum: minimum)
    }

    deinit { try? FileManager.default.removeItem(at: root) }

    func run(_ name: String, _ args: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/" + name)
        process.arguments = args
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 { throw UpdateError.installFailed }
    }

    private func makeApp(_ url: URL, version: String, id: String, minimum: String) throws {
        let contents = url.appendingPathComponent("Contents")
        let fm = FileManager.default
        for dir in ["MacOS", "Resources"] {
            try fm.createDirectory(at: contents.appendingPathComponent(dir), withIntermediateDirectories: true)
        }
        try fm.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: contents.appendingPathComponent("MacOS/Payday"))
        let info = ["CFBundleIdentifier": id, "CFBundlePackageType": "APPL", "CFBundleExecutable": "Payday",
                    "CFBundleShortVersionString": version, "LSMinimumSystemVersion": minimum]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
        try Data(version.utf8).write(to: contents.appendingPathComponent("Resources/version.txt"))
        if url.path == source.path {
            try Data("new".utf8).write(to: contents.appendingPathComponent("Resources/extra.txt"))
        }
        try run("codesign", ["--force", "--sign", "-", url.path])
    }

    func archive() throws -> Data {
        let zip = root.appendingPathComponent(UUID().uuidString + ".zip")
        try run("ditto", ["-c", "-k", "--norsrc", source.deletingLastPathComponent().path, zip.path])
        return try Data(contentsOf: zip)
    }

    func verify(_ version: String) throws {
        XCTAssertEqual(try String(contentsOf: target.appendingPathComponent("Contents/Resources/version.txt"),
                                  encoding: .utf8), version)
        let extra = target.appendingPathComponent("Contents/Resources/extra.txt")
        XCTAssertEqual(FileManager.default.fileExists(atPath: extra.path), version == "2.0.0")
        try run("codesign", ["--verify", "--strict", target.path])
    }
}

final class UpdateInstallerTests: XCTestCase {
    func testSwapAndRollback() async throws {
        for success in [true, false] {
            let fixture = try UpdateFixture()
            var installer = fixture.installer
            installer.launch = { url in
                XCTAssertEqual(url, fixture.target)
                try fixture.verify("2.0.0")
                return success
            }
            let data = try fixture.archive()
            let release = testRelease(data)
            try installer.checkEligibility(currentVersion: fixture.current)
            let staged = try await installer.prepare(archiveData: data, release: release, currentVersion: fixture.current)
            do {
                try await installer.commit(stagedApp: staged, release: release, currentVersion: fixture.current)
                XCTAssertTrue(success)
            } catch {
                XCTAssertFalse(success)
                XCTAssertEqual(error as? UpdateError, .launchFailed(currentVersion: "1.0.0"))
            }
            XCTAssertFalse(FileManager.default.fileExists(atPath: staged.deletingLastPathComponent().deletingLastPathComponent().path))
            try fixture.verify(success ? "2.0.0" : "1.0.0")
        }
    }

    func testRollbackFailurePreservesBackup() async throws {
        let fixture = try UpdateFixture()
        var installer = fixture.installer
        let data = try fixture.archive()
        let release = testRelease(data)
        let staged = try await installer.prepare(archiveData: data, release: release, currentVersion: fixture.current)
        defer { installer.cleanup(staged) }
        installer.launch = { url in
            try FileManager.default.moveItem(at: url, to: url.deletingLastPathComponent().appendingPathComponent("moved.app"))
            throw UpdateError.installFailed
        }
        do {
            try await installer.commit(stagedApp: staged, release: release, currentVersion: fixture.current)
            XCTFail()
        } catch {
            XCTAssertEqual(error as? UpdateError, .rollbackFailed(backupPath: staged.path))
            try fixture.run("codesign", ["--verify", "--strict", staged.path])
            XCTAssertEqual(try String(contentsOf: staged.appendingPathComponent("Contents/Resources/version.txt"),
                                      encoding: .utf8), "1.0.0")
        }
    }

    private func reject(_ fixture: UpdateFixture, version: String = "2.0.0", architecture: Int? = nil,
                        expected: UpdateError = .verificationFailed, line: UInt = #line) async throws {
        let data = try fixture.archive()
        var installer = fixture.installer
        if let architecture { installer.expectedArchitecture = architecture }
        let release = expected == .checksumMismatch ? testRelease() : testRelease(data, version: version)
        do {
            let app = try await installer.prepare(archiveData: data, release: release, currentVersion: fixture.current)
            installer.cleanup(app)
            XCTFail("Unexpectedly accepted archive", line: line)
        } catch { XCTAssertEqual(error as? UpdateError, expected, line: line) }
    }

    func testInvalidPackages() async throws {
        let fixture = try UpdateFixture()
        try await reject(fixture, expected: .checksumMismatch)
        try await reject(fixture, architecture: -1)
        try await reject(fixture, version: "3.0.0")
        try await reject(UpdateFixture(version: "0.9.0"), version: "0.9.0")
        try await reject(UpdateFixture(id: "app.other"))
        try await reject(UpdateFixture(minimum: "999.0"), expected: .unsupportedOS("999.0"))
        let wrongSignature = try UpdateFixture()
        try wrongSignature.run("codesign", ["--force", "--sign", "-", "--identifier", "app.other", wrongSignature.source.path])
        try await reject(wrongSignature)
        try Data("changed".utf8).write(to: fixture.source.appendingPathComponent("Contents/Resources/extra.txt"))
        try await reject(fixture)
    }

    func testArchiveLayout() async throws {
        let fixture = try UpdateFixture()
        let fm = FileManager.default
        let link = fixture.source.appendingPathComponent("Contents/Resources/link")
        try fm.createSymbolicLink(atPath: link.path, withDestinationPath: "extra.txt")
        try fixture.run("codesign", ["--force", "--sign", "-", fixture.source.path])
        try await reject(fixture)
        let other = try UpdateFixture()
        let parent = other.source.deletingLastPathComponent()
        try fm.moveItem(at: other.source, to: parent.appendingPathComponent("Other.app"))
        try await reject(other)
        try fm.copyItem(at: parent.appendingPathComponent("Other.app"), to: other.source)
        try await reject(other)
    }

    func testReadOnlyAppAndInvalidMetadata() async throws {
        let fixture = try UpdateFixture()
        let fm = FileManager.default
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: fixture.target.path)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fixture.target.path) }
        XCTAssertTrue(fm.isWritableFile(atPath: fixture.root.path))
        XCTAssertThrowsError(try fixture.installer.checkEligibility(currentVersion: fixture.current)) {
            XCTAssertEqual($0 as? UpdateError, .permissionDenied)
        }
        let executable = fixture.source.appendingPathComponent("Contents/MacOS/Payday")
        try fm.setAttributes([.posixPermissions: 0o644], ofItemAtPath: executable.path)
        try await reject(fixture)
        try await reject(UpdateFixture(minimum: "14..1"))
        try await reject(UpdateFixture(minimum: "14.beta"))
    }

    func testHardLinkAndExpandedSizeLimits() throws {
        let fixture = try UpdateFixture()
        let resource = fixture.source.appendingPathComponent("Contents/Resources/extra.txt")
        let link = fixture.root.appendingPathComponent("linked")
        try FileManager.default.linkItem(at: resource, to: link)
        func validate() throws {
            try fixture.installer.validate(fixture.source, release: testRelease(), currentVersion: fixture.current)
        }
        XCTAssertThrowsError(try validate())
        try FileManager.default.removeItem(at: link)
        try validate()
        let file = try FileHandle(forWritingTo: resource)
        try file.truncate(atOffset: 128 * 1024 * 1024 + 1)
        try file.close()
        try fixture.run("codesign", ["--force", "--sign", "-", fixture.source.path])
        XCTAssertThrowsError(try validate())
        let compressed = try fixture.archive()
        XCTAssertLessThan(compressed.count, 50 * 1024 * 1024)
        let zip = fixture.root.appendingPathComponent("large.zip")
        try compressed.write(to: zip)
        XCTAssertThrowsError(try UpdateInstaller.preflight(zip, preparation: UpdatePreparation())) {
            XCTAssertEqual($0 as? UpdateError, .verificationFailed)
        }
    }

    func testStandardArchives() async throws {
        let fixture = try UpdateFixture()
        for tool in ["zip", "ditto"] {
            let zip = fixture.root.appendingPathComponent(tool + ".zip")
            let process = Process()
            process.currentDirectoryURL = fixture.source.deletingLastPathComponent()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/" + tool)
            process.arguments = tool == "zip" ? ["-Xqr", zip.path, "Payday.app"]
                : ["-c", "-k", "--keepParent", "Payday.app", zip.path]
            try process.run()
            process.waitUntilExit()
            XCTAssertEqual(process.terminationStatus, 0)
            let data = try Data(contentsOf: zip)
            let staged = try await fixture.installer.prepare(archiveData: data, release: testRelease(data),
                                                             currentVersion: fixture.current)
            fixture.installer.cleanup(staged)
        }
    }

    func testEligibility() throws {
        let fixture = try UpdateFixture()
        func reject(_ installer: UpdateInstaller, _ error: UpdateError, line: UInt = #line) {
            XCTAssertThrowsError(try installer.checkEligibility(currentVersion: fixture.current), line: line) {
                XCTAssertEqual($0 as? UpdateError, error, line: line)
            }
        }
        var installer = fixture.installer
        installer.otherInstancesRunning = { _ in true }
        reject(installer, .anotherInstanceRunning)
        XCTAssertThrowsError(try fixture.installer.checkEligibility(currentVersion: AppVersion("1.2.3"))) {
            XCTAssertEqual($0 as? UpdateError, .bundleChanged)
        }
        reject(UpdateInstaller(bundleURL: fixture.target, allowedParentDirectories: []), .invalidLocation)
        let link = fixture.root.appendingPathComponent("Link.app")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: fixture.target)
        reject(UpdateInstaller(bundleURL: link, allowedParentDirectories: [fixture.root]), .invalidLocation)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: fixture.root.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fixture.root.path) }
        reject(fixture.installer, .permissionDenied)
    }
}
