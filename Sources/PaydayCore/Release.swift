import Foundation

public struct AppVersion: Comparable, Hashable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts.allSatisfy({ ($0.count == 1 || $0.first != "0") && $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let major = Int(parts[0]), let minor = Int(parts[1]), let patch = Int(parts[2]) else { return nil }
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    public var description: String { "\(major).\(minor).\(patch)" }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
    }
}

public struct Release: Equatable, Sendable {
    public let version: AppVersion
    public let sha256: String
    public let archive: URL
    public let page: URL

    public static let releasesPage = URL(string: "https://github.com/yulizhou/Payday/releases")!

    public static func allowedHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased() else { return false }
        return host == "github.com" || (host.hasSuffix(".githubusercontent.com")
            && !host.hasPrefix(".") && !host.contains(".."))
    }

    public static func isAllowedURL(_ url: URL) -> Bool {
        url.scheme == "https" && allowedHost(url.host) && url.user == nil && url.password == nil && url.port == nil
    }

    public static func latestChecksumURL(asset: String) -> URL {
        releasesPage.appendingPathComponent("latest/download/\(asset).sha256")
    }

    public static func parseChecksum(_ data: Data, asset: String) -> String? {
        guard !asset.isEmpty, !asset.contains("/"), !asset.contains("\\"),
              !asset.contains(where: \.isNewline),
              var line = String(data: data, encoding: .utf8) else { return nil }
        if line.last == "\n" || line.last == "\r\n" { line.removeLast() }
        let hash = line.prefix(64)
        let suffix = line.dropFirst(64)
        guard hash.count == 64, hash.allSatisfy({ $0.isASCII && $0.isHexDigit }),
              suffix == "  \(asset)" || suffix == " *\(asset)" else { return nil }
        return hash.lowercased()
    }

    public init?(redirects: [URL], checksum: Data, asset: String) {
        guard let hash = Self.parseChecksum(checksum, asset: asset) else { return nil }
        var found: AppVersion?
        for url in redirects {
            guard Self.isAllowedURL(url) else { return nil }
            guard url.host?.lowercased() == "github.com" else { continue }
            let parts = url.pathComponents
            guard parts.count == 7, parts[5].first == "v",
                  let candidate = AppVersion(String(parts[5].dropFirst())),
                  url.path(percentEncoded: true) == "/yulizhou/Payday/releases/download/v\(candidate)/\(asset).sha256",
                  url.query == nil, url.fragment == nil,
                  found == nil || found == candidate else { return nil }
            found = candidate
        }
        guard let version = found else { return nil }
        self.version = version
        sha256 = hash
        archive = Self.releasesPage.appendingPathComponent("download/v\(version)/\(asset)")
        page = Self.releasesPage.appendingPathComponent("tag/v\(version)")
    }
}
