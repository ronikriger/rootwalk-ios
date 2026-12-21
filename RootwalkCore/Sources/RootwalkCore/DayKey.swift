import Foundation

/// A local calendar day, stored as "yyyy-MM-dd". The daily vault changes at
/// local midnight, like the web prototype.
public struct DayKey: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    /// Gregorian in the phone's time zone, whatever calendar the phone shows.
    /// A Buddhist or Japanese calendar would otherwise give another year,
    /// and so another daily code.
    public static var localGregorian: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal
    }

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(date: Date, calendar: Calendar = DayKey.localGregorian) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    public init?(_ id: String) {
        let parts = id.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    public static func today(calendar: Calendar = DayKey.localGregorian) -> DayKey {
        DayKey(date: Date(), calendar: calendar)
    }

    public var id: String { String(format: "%04d-%02d-%02d", year, month, day) }
    public var description: String { id }

    /// Noon on this day, which never falls in a daylight-saving gap.
    public func date(calendar: Calendar = DayKey.localGregorian) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    public func adding(days: Int, calendar: Calendar = DayKey.localGregorian) -> DayKey {
        DayKey(date: calendar.date(byAdding: .day, value: days, to: date(calendar: calendar))!, calendar: calendar)
    }

    public static func < (a: DayKey, b: DayKey) -> Bool { a.id < b.id }

    /// The first vault, numbered 1.
    public static let epoch = DayKey(year: 2026, month: 12, day: 1)

    /// Vault number: days since the epoch, plus one.
    public var vaultNumber: Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let d = cal.dateComponents([.day], from: DayKey.epoch.date(calendar: cal), to: date(calendar: cal)).day!
        return d + 1
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(id)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let raw = try c.decode(String.self)
        guard let key = DayKey(raw) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Bad day key \(raw)")
        }
        self = key
    }
}
