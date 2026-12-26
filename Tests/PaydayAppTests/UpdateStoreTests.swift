import AppKit
import XCTest
import os
import PaydayCore
@testable import Payday

@MainActor
final class UpdateStoreTests: XCTestCase {
    private func preferences() -> UserDefaults {
        let suite = "Payday.tests.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return defaults
    }

    private func waitUntil(_ condition: () -> Bool, line: UInt = #line) async throws {
        for _ in 0..<300 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Timed out waiting for update phase", line: line)
    }

    func testDailyChecksAndPersistence() async {
        let defaults = preferences()
        let calls = OSAllocatedUnfairLock(initialState: 0)
        let client = UpdateClient {
            calls.withLock { $0 += 1 }
            try await Task.sleep(for: .milliseconds(20))
            return testRelease()
        } download: { _, _ in Data() }
        func store(_ version: String = "1.0.0", allowed: Bool = true) -> UpdateStore {
            UpdateStore(defaults: defaults, client: client, currentVersion: AppVersion(version), automaticChecksAllowed: allowed)
        }
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 12))!
        let first = store()
        async let a: Void = first.checkIfDue(now: today)
        async let b: Void = first.checkIfDue(now: today)
        _ = await (a, b)
        XCTAssertEqual(defaults.integer(forKey: "updateCheckedDay"), 20261231)
        XCTAssertEqual(first.phase, .available(testRelease()))
        XCTAssertEqual(defaults.string(forKey: "availableVersion"), "2.0.0")
        let second = store()
        XCTAssertEqual(second.newVersion, "2.0.0")
        await second.checkIfDue(now: today)
        XCTAssertEqual(calls.withLock { $0 }, 1)
        await second.checkIfDue(now: calendar.date(byAdding: .day, value: 1, to: today)!)
        XCTAssertEqual(calls.withLock { $0 }, 2)
        XCTAssertNil(store("2.0.0").newVersion)
        XCTAssertNil(defaults.string(forKey: "availableVersion"))
        let disabled = store("3.0.0", allowed: false)
        await disabled.checkIfDue(now: today)
        disabled.automatic = false
        let optedOut = store("3.0.0")
        XCTAssertFalse(optedOut.automatic)
        await optedOut.checkIfDue(now: today)
        XCTAssertEqual(calls.withLock { $0 }, 2)
        async let manual: Void = disabled.check()
        async let concurrent: Void = disabled.check()
        _ = await (manual, concurrent)
        XCTAssertEqual(calls.withLock { $0 }, 3)
        XCTAssertEqual(disabled.phase, .current)
    }

    func testAvailableRefreshAndWithdrawal() async throws {
        let versions = OSAllocatedUnfairLock(initialState: ["2.0.0", "", "3.0.0", "4.0.0", "1.0.0"])
        let client = UpdateClient {
            let version = versions.withLock { $0.removeFirst() }
            try await Task.sleep(for: .milliseconds(60))
            guard !version.isEmpty else { throw UpdateError.network }
            return testRelease(version: version)
        } download: { _, _ in Data() }
        let store = UpdateStore(defaults: preferences(), client: client, currentVersion: AppVersion("1.0.0"),
                                automaticChecksAllowed: true)
        await store.check()
        let today = Date.now
        let background = Task { await store.checkIfDue(now: today) }
        try await waitUntil { versions.withLock { $0.count == 3 } }
        XCTAssertEqual(store.phase, .available(testRelease()))
        await background.value
        XCTAssertEqual(store.phase, .available(testRelease()))
        await store.checkIfDue(now: today.addingTimeInterval(172800))
        XCTAssertEqual(store.phase, .available(testRelease(version: "3.0.0")))
        XCTAssertEqual(store.newVersion, "3.0.0")
        let manual = Task { await store.check() }
        try await waitUntil { store.phase == .checking }
        await manual.value
        XCTAssertEqual(store.newVersion, "4.0.0")
        await store.checkIfDue(now: today.addingTimeInterval(345600))
        XCTAssertNil(store.newVersion)
        XCTAssertEqual(store.phase, .current)
    }

    func testManualJoinsBackgroundFailure() async throws {
        let calls = OSAllocatedUnfairLock(initialState: 0)
        let client = UpdateClient {
            calls.withLock { $0 += 1 }
            try await Task.sleep(for: .milliseconds(100))
            throw UpdateError.network
        } download: { _, _ in Data() }
        let store = UpdateStore(defaults: preferences(), client: client, automaticChecksAllowed: true)
        let background = Task { await store.checkIfDue() }
        try await waitUntil { calls.withLock { $0 == 1 } }
        await store.check()
        await background.value
        XCTAssertEqual(calls.withLock { $0 }, 1)
        XCTAssertEqual(store.phase, .failed(.network, nil))
    }

    func testVerifyCancellationAndTermination() async throws {
        let fixture = try UpdateFixture()
        let data = try fixture.archive()
        let client = UpdateClient(latest: { testRelease(data) }, download: { _, _ in data })
        let app = NSApplication.shared
        for terminate in [false, true] {
            var installer = fixture.installer
            let child = Process()
            child.executableURL = URL(fileURLWithPath: "/bin/sleep")
            child.arguments = ["30"]
            installer.extractionProcess = { _, _ in child }
            let store = PaydayStore(defaults: preferences(), updateClient: client, updateInstaller: installer)
            let delegate = AppDelegate(store: store)
            await store.updates.check()
            store.updates.start()
            try await waitUntil { child.isRunning }
            let directory = try XCTUnwrap(store.updates.preparation?.directory)
            if terminate {
                XCTAssertEqual(delegate.applicationShouldTerminate(app), .terminateNow)
            } else {
                store.updates.cancel()
            }
            XCTAssertFalse(child.isRunning)
            XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
            XCTAssertEqual(store.updates.phase, .available(testRelease(data)))
        }
    }

    func testReadyTerminationAndInstallingGuards() async throws {
        let fixture = try UpdateFixture()
        let data = try fixture.archive()
        let client = UpdateClient(latest: { testRelease(data) }, download: { _, _ in data })
        let app = NSApplication.shared
        let store = PaydayStore(defaults: preferences(), updateClient: client, updateInstaller: fixture.installer)
        let delegate = AppDelegate(store: store)
        let updates = store.updates
        updates.settingsWindowOpen = true
        await updates.check()
        updates.start()
        try await waitUntil { if case .ready = updates.phase { return true }; return false }
        guard case .ready(_, let staged) = updates.phase else { return XCTFail() }
        XCTAssertEqual(delegate.applicationShouldTerminate(app), .terminateNow)
        XCTAssertFalse(FileManager.default.fileExists(atPath: staged.path))
        delegate.openUpdates(triggerCheck: false)
        let window = try XCTUnwrap(delegate.updateWindow)
        defer { window.close() }
        XCTAssertTrue(delegate.windowShouldClose(window))
        updates.settingsWindowOpen = false
        updates.start()
        try await waitUntil { updates.isInstalling && updates.newVersion == nil }
        XCTAssertFalse(delegate.windowShouldClose(window))
        XCTAssertEqual(delegate.applicationShouldTerminate(app), .terminateCancel)
    }

    func testSilentFailureAndManualFailure() async {
        let defaults = preferences()
        defaults.set("2.0.0", forKey: "availableVersion")
        let client = UpdateClient(latest: { throw UpdateError.network }, download: { _, _ in Data() })
        let store = UpdateStore(defaults: defaults, client: client, currentVersion: AppVersion("1.0.0"),
                                automaticChecksAllowed: true)
        store.markUpdated()
        XCTAssertNil(defaults.string(forKey: "availableVersion"))
        await store.checkIfDue()
        XCTAssertEqual(store.phase, .updated("1.0.0"))
        await store.check()
        XCTAssertEqual(store.phase, .failed(.network, nil))
    }

    func testProgressCancellationAndEligibility() async throws {
        let fixture = try UpdateFixture()
        let client = UpdateClient(latest: { testRelease() }) { _, progress in
            progress(0.45)
            try await Task.sleep(for: .seconds(30))
            return Data()
        }
        let store = UpdateStore(defaults: preferences(), client: client, installer: fixture.installer,
                                currentVersion: fixture.current)
        await store.check()
        store.start()
        try await waitUntil { store.phase == .downloading(testRelease(), 0.45) }
        await store.check()
        store.cancel()
        XCTAssertEqual(store.phase, .available(testRelease()))
        var installer = fixture.installer
        installer.otherInstancesRunning = { _ in true }
        let blocked = UpdateStore(defaults: preferences(), client: client, installer: installer,
                                  currentVersion: fixture.current)
        await blocked.check()
        blocked.start()
        XCTAssertEqual(blocked.phase, .failed(.anotherInstanceRunning, testRelease()))
    }

    func testSettingsGateAndInstallCallbacks() async throws {
        for success in [true, false] {
            let fixture = try UpdateFixture()
            let data = try fixture.archive()
            let release = testRelease(data)
            var installer = fixture.installer
            installer.launch = { _ in success }
            let client = UpdateClient(latest: { release }, download: { _, _ in data })
            let defaults = preferences()
            let store = UpdateStore(defaults: defaults, client: client, installer: installer, currentVersion: fixture.current)
            var events: [String] = []
            store.settingsWindowOpen = success
            store.onBeginInstall = { events.append("begin") }
            store.onFinishInstall = { events.append("finish") }
            store.onInstallReverted = { events.append("revert") }
            await store.check()
            store.start()
            if success {
                try await waitUntil { if case .ready = store.phase { return true }; return false }
                await store.install()
                XCTAssertTrue(events.isEmpty)
                store.settingsWindowOpen = false
                await store.install()
                XCTAssertEqual(events, ["begin", "finish"])
                XCTAssertNil(defaults.string(forKey: "availableVersion"))
            } else {
                try await waitUntil { events.count == 2 }
                XCTAssertEqual(events, ["begin", "revert"])
                XCTAssertEqual(store.phase, .failed(.launchFailed(currentVersion: "1.0.0"), release))
            }
            try fixture.verify(success ? "2.0.0" : "1.0.0")
        }
    }

    func testAbandonAndRecheckBeforeSwap() async throws {
        let fixture = try UpdateFixture()
        let data = try fixture.archive()
        let release = testRelease(data)
        let client = UpdateClient(latest: { release }, download: { _, _ in data })
        let store = UpdateStore(defaults: preferences(), client: client, installer: fixture.installer,
                                currentVersion: fixture.current)
        await store.check()
        store.onInstallReverted = { XCTFail("No installation began") }
        for abandon in [true, false] {
            store.settingsWindowOpen = true
            store.start()
            try await waitUntil { if case .ready = store.phase { return true }; return false }
            guard case .ready(_, let staged) = store.phase else { return XCTFail() }
            if abandon {
                store.cleanupStaging()
                XCTAssertEqual(store.phase, .available(release))
            } else {
                store.settingsWindowOpen = false
                try FileManager.default.moveItem(at: fixture.target, to: fixture.root.appendingPathComponent("old.app"))
                try FileManager.default.copyItem(at: fixture.source, to: fixture.target)
                await store.install()
                XCTAssertEqual(store.phase, .failed(.bundleChanged, release))
                try fixture.verify("2.0.0")
            }
            XCTAssertFalse(FileManager.default.fileExists(atPath: staged.path))
        }
    }
}

private final class ReleaseResponse: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let url = request.url!
        let scenario = url.lastPathComponent
        if ["valid", "invalid", "loop"].contains(scenario) {
            let target = scenario == "invalid" ? URL(string: "https://evil.example/progress")!
                : url.deletingLastPathComponent().appendingPathComponent(scenario == "loop" ? "loop" : "progress")
            let redirect = HTTPURLResponse(url: url, statusCode: 302, httpVersion: "HTTP/1.1",
                                           headerFields: ["Location": target.absoluteString])!
            client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: target), redirectResponse: redirect)
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        let status = Int(scenario) ?? 200
        let headers: [String: String]
        switch scenario {
        case "oversize": headers = ["Content-Length": "52428801"]
        case "progress": headers = ["Content-Length": "1000"]
        default: headers = [:]
        }
        let final = scenario == "spoof" ? URL(string: "https://evil.example")! : url
        let response = HTTPURLResponse(url: final, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(count: scenario == "chunked" ? 4097 : 1000))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

final class UpdateClientTests: XCTestCase {
    func testResponseLimitsAndProgress() async throws {
        let values = OSAllocatedUnfairLock(initialState: [Double]())
        let progress: @Sendable (Double) -> Void = { value in values.withLock { $0.append(value) } }
        func fetch(_ scenario: String) async throws -> Data {
            let config = URLSessionConfiguration.ephemeral
            config.protocolClasses = [ReleaseResponse.self]
            return try await UpdateClient.fetch(Release.releasesPage.appendingPathComponent(scenario),
                                                redirects: UpdateRedirects(), maxBytes: 4096, timeout: 15, config: config,
                                                progress: scenario == "chunked" ? nil : progress)
        }
        for (scenario, expected) in [("404", UpdateError.notFound), ("500", .network), ("spoof", .invalidRelease),
                                     ("chunked", .invalidRelease), ("oversize", .invalidRelease)] {
            do {
                _ = try await fetch(scenario)
                XCTFail(scenario)
            } catch { XCTAssertEqual(error as? UpdateError, expected, scenario) }
        }
        let data = try await fetch("progress")
        XCTAssertEqual(data.count, 1000)
        XCTAssertEqual(values.withLock { $0 }, (1...100).map { Double($0) / 100 })
        values.withLock { $0.removeAll() }
        _ = try await fetch("unknown")
        XCTAssertEqual(values.withLock { $0 }, [-1, 1])
    }

    func testHTTPRedirectChain() async throws {
        for scenario in ["valid", "invalid", "loop"] {
            let config = URLSessionConfiguration.ephemeral
            config.protocolClasses = [ReleaseResponse.self]
            let redirects = UpdateRedirects()
            do {
                let data = try await UpdateClient.fetch(Release.releasesPage.appendingPathComponent(scenario),
                                                        redirects: redirects, maxBytes: 1024, timeout: 3, config: config)
                XCTAssertEqual(scenario, "valid")
                XCTAssertEqual(data.count, 1000)
            } catch {
                XCTAssertNotEqual(scenario, "valid", "\(error)")
                XCTAssertEqual(error as? UpdateError, .network)
            }
            XCTAssertEqual(redirects.urls.count, scenario == "valid" ? 1 : scenario == "loop" ? 8 : 0)
        }
    }

    func testRedirectPolicy() async {
        let redirects = UpdateRedirects()
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let task = session.dataTask(with: Release.releasesPage)
        let response = HTTPURLResponse(url: Release.releasesPage, statusCode: 302, httpVersion: nil, headerFields: nil)!
        func allowed(_ url: String) async -> Bool {
            await redirects.urlSession(session, task: task, willPerformHTTPRedirection: response,
                                       newRequest: URLRequest(url: URL(string: url)!)) != nil
        }
        for url in ["http://github.com", "https://github.com.example", "https://user@github.com"] {
            let accepted = await allowed(url)
            XCTAssertFalse(accepted)
        }
        for index in 1...9 {
            let accepted = await allowed("https://release-assets.githubusercontent.com/\(index)")
            XCTAssertEqual(accepted, index <= 8)
        }
        XCTAssertEqual(redirects.urls.count, 8)
    }
}
