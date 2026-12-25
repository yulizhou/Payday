import Foundation

/// A normalized annual notice. Ordinary weekdays and weekends stay under the user's control.
public struct HolidayYear: Codable, Sendable, Equatable {
    public enum Source: String, Codable, Sendable {
        case holidayCN = "holiday-cn"
        case ailcc = "Ailcc"
    }

    public let source: Source
    public let updated: Date
    public private(set) var days: [Int: MainlandHolidays.Schedule]

    private struct Notice: Decodable {
        struct Day: Decodable { let date: String, name: String, isOffDay: Bool }
        let year: Int
        let days: [Day]
    }

    private struct FullCalendar: Decodable {
        struct Day: Decodable { let date: String, name: String, type: Int }
        let year: String
        let data: [Day]
    }

    private enum Invalid: Error { case wrongYear, invalidDay, incomplete }

    public init(data: Data, source: Source, year: Int, updated: Date) throws {
        self.source = source
        self.updated = updated
        var entries = [Int: MainlandHolidays.Schedule]()
        var seen = Set<Int>()
        let decoder = JSONDecoder()
        let calendar = Calendar(identifier: .gregorian)
        func readKey(_ date: String) throws -> Int {
            let parts = date.split(separator: "-", omittingEmptySubsequences: false)
            guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
                  let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
                  (y == year || (source == .holidayCN && y == year - 1 && m == 12)),
                  DateComponents(year: y, month: m, day: d).isValidDate(in: calendar) else {
                throw Invalid.invalidDay
            }
            let key = y * 10000 + m * 100 + d
            guard seen.insert(key).inserted else { throw Invalid.invalidDay }
            return key
        }
        func holiday(_ name: String) throws -> MainlandHolidays.Schedule {
            let label = name.components(separatedBy: "（").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !label.isEmpty, label.count <= 32 else { throw Invalid.invalidDay }
            return .holiday(label)
        }
        switch source {
        case .holidayCN:
            let notice = try decoder.decode(Notice.self, from: data)
            guard notice.year == year else { throw Invalid.wrongYear }
            for item in notice.days {
                let key = try readKey(item.date)
                entries[key] = item.isOffDay ? try holiday(item.name) : .makeup
            }
        case .ailcc:
            let annual = try decoder.decode(FullCalendar.self, from: data)
            guard annual.year == String(year) else { throw Invalid.wrongYear }
            let leap = DateComponents(year: year, month: 2, day: 29).isValidDate(in: calendar)
            guard annual.data.count == (leap ? 366 : 365) else { throw Invalid.incomplete }
            for item in annual.data {
                let key = try readKey(item.date)
                switch item.type {
                case 0, 1: continue
                case 2, 3: entries[key] = try holiday(item.name)
                case 4: entries[key] = .makeup
                default: throw Invalid.invalidDay
                }
            }
        }
        days = entries
        guard isComplete(for: year) else { throw Invalid.incomplete }
    }

    /// A future calendar can contain 365/366 ordinary days before the notice is published.
    public func isComplete(for year: Int) -> Bool {
        let off = Set(days.compactMap { key, entry in
            key / 10000 == year && !entry.isWorkday ? key % 10000 : nil
        })
        return off.isSuperset(of: [101, 501, 1001, 1002, 1003])
            && off.filter({ (120...229).contains($0) }).count >= 4
            && off.contains(where: { (401...410).contains($0) })
            && off.contains(where: { (520...630).contains($0) })
            && days.contains { $0.key / 10000 == year && $0.value == .makeup }
    }

    public func starting(in year: Int) -> HolidayYear {
        var copy = self
        copy.days = days.filter { $0.key / 10000 >= year }
        return copy
    }
}
