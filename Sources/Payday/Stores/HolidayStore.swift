import Foundation
import Observation
import PaydayCore

struct HolidayClient: Sendable {
    typealias Fetch = @Sendable (URL) async throws -> Data
    let fetch: Fetch

    static let live: HolidayClient = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 15
        let session = URLSession(configuration: configuration)
        return HolidayClient { url in
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  http.url?.scheme == "https", data.count <= 512 * 1024 else {
                throw URLError(.badServerResponse)
            }
            return data
        }
    }()

    func download(year: Int, now: Date) async -> HolidayYear? {
        let sources: [(HolidayYear.Source, String)] = [
            (.holidayCN, "https://cdn.jsdelivr.net/gh/NateScarlet/holiday-cn@master/\(year).json"),
            (.ailcc, "https://holiday.ailcc.com/api/holiday/allyear/\(year)")
        ]
        for (source, path) in sources {
            if Task.isCancelled { return nil }
            guard let url = URL(string: path), let data = try? await fetch(url),
                  let result = try? HolidayYear(data: data, source: source, year: year, updated: now) else { continue }
            return result
        }
        return nil
    }
}

@Observable @MainActor
final class HolidayStore {
    private struct Cache: Codable {
        var checkedMonth: Int?
        var files: [Int: HolidayYear] = [:]

        mutating func trim(to year: Int) {
            files = files.filter { (year...year + 1).contains($0.key) && $0.value.isComplete(for: $0.key) }
                .mapValues { $0.starting(in: year) }
        }
    }

    private static let cacheKey = "mainlandHolidayCalendar"
    private let defaults: UserDefaults
    private let client: HolidayClient
    private var cache: Cache
    private(set) var calendar: MainlandHolidays
    private(set) var checking = false

    init(defaults: UserDefaults, client: HolidayClient = .live, now: Date = .now) {
        self.defaults = defaults
        self.client = client
        let year = Calendar(identifier: .gregorian).component(.year, from: now)
        var stored = defaults.data(forKey: Self.cacheKey).flatMap { try? JSONDecoder().decode(Cache.self, from: $0) } ?? Cache()
        stored.trim(to: year)
        cache = stored
        calendar = MainlandHolidays(startYear: year, downloads: stored.files)
        if stored.checkedMonth != nil { persist() }
    }

    func downloaded(_ year: Int) -> HolidayYear? { cache.files[year] }

    private func persist() {
        if let data = try? JSONEncoder().encode(cache) { defaults.set(data, forKey: Self.cacheKey) }
    }

    func checkIfDue(now: Date = .now) async {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: now)
        let year = parts.year!
        let month = year * 100 + parts.month!
        guard cache.checkedMonth != month else { return }
        // Reserve this month before suspending so wake, launch and clock changes cannot duplicate a check.
        cache.checkedMonth = month
        cache.trim(to: year)
        calendar = MainlandHolidays(startYear: year, downloads: cache.files)
        checking = true
        persist()
        async let current = client.download(year: year, now: now)
        async let following = client.download(year: year + 1, now: now)
        let results = await (current, following)
        guard cache.checkedMonth == month else { return }
        if let file = results.0 { cache.files[year] = file.starting(in: year) }
        if let file = results.1 { cache.files[year + 1] = file }
        persist()
        calendar = MainlandHolidays(startYear: year, downloads: cache.files)
        checking = false
    }
}
