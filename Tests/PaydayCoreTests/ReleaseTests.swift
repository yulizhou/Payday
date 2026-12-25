import XCTest
import PaydayCore

final class ReleaseTests: XCTestCase {
    private let asset = "Payday-macOS-arm64.zip"
    private let digest = String(repeating: "AB12", count: 16)
    private var redirect: String { "https://github.com/yulizhou/Payday/releases/download/v1.10.0/\(asset).sha256" }

    func testVersion() {
        XCTAssertGreaterThan(AppVersion("1.10.0")!, AppVersion("1.9.0")!)
        XCTAssertEqual(AppVersion("1.5.0"), AppVersion("1.5.0"))
        XCTAssertEqual(AppVersion("0.0.0")?.description, "0.0.0")
        for value in ["", "v1.6.0", "1.6", "1.6.0-beta", "1.6.0+build", "1.02.0", "-1.0.0", "1.0.0 ",
                      "1..0", "1.2.3.", "１.0.0", "\(Int.max)0.0.0"] {
            XCTAssertNil(AppVersion(value), value)
        }
    }

    func testRelease() throws {
        let cdn = URL(string: "https://release-assets.githubusercontent.com/download?sig=test")!
        let release = try XCTUnwrap(Release(redirects: [URL(string: redirect)!, cdn],
                                            checksum: Data("\(digest)  \(asset)\n".utf8), asset: asset))
        XCTAssertEqual(release.sha256, digest.lowercased())
        XCTAssertEqual(release.version, AppVersion("1.10.0"))
        XCTAssertEqual(release.archive.absoluteString, String(redirect.dropLast(7)))
        XCTAssertEqual(release.page.absoluteString, "https://github.com/yulizhou/Payday/releases/tag/v1.10.0")
        XCTAssertEqual(Release.latestChecksumURL(asset: asset).absoluteString,
                       "https://github.com/yulizhou/Payday/releases/latest/download/\(asset).sha256")
        XCTAssertTrue(Release.allowedHost("GitHub.COM"))
        XCTAssertTrue(Release.allowedHost("CDN.GitHubUserContent.com"))
        for host in [nil, "", "githubusercontent.com", ".githubusercontent.com", "evilgithub.com", "github.com.example"] {
            XCTAssertFalse(Release.allowedHost(host))
        }
    }

    func testRejectRedirects() {
        let checksum = Data("\(digest) *\(asset)".utf8)
        XCTAssertEqual(Release.parseChecksum(checksum, asset: asset), digest.lowercased())
        XCTAssertEqual(Release.parseChecksum(Data("\(digest)  \(asset)\r\n".utf8), asset: asset), digest.lowercased())
        for (part, replacement) in [("github.com", "github.com:443"), ("github.com", "a:b@github.com"),
                                    (".sha256", ".sha256#fragment"),
                                    ("https", "http"), ("github.com", "evilgithub.com"), ("Payday/", "Other/"),
                                    (asset, "wrong.zip"), ("1.10.0", "1.11.0"), ("1.10.0", "01.1.0"),
                                    ("download/", "download//"), (".sha256", ".sha256?test")] {
            let wrong = URL(string: redirect.replacingOccurrences(of: part, with: replacement))!
            XCTAssertNil(Release(redirects: [URL(string: redirect)!, wrong], checksum: checksum, asset: asset))
        }
        XCTAssertNil(Release(redirects: [], checksum: checksum, asset: asset))
    }

    func testInvalidChecksum() {
        let line = "\(digest)  \(asset)"
        for text in ["\(line)\n\(line)", line + "\n\n", String(line.dropFirst()), "z" + line.dropFirst(),
                     "\(digest)  ./\(asset)", "\(digest) \(asset)", line + " "] {
            XCTAssertNil(Release.parseChecksum(Data(text.utf8), asset: asset))
        }
    }
}
