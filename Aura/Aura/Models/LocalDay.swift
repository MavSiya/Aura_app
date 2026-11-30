import Foundation

/// A calendar day in the user's time zone, written as `YYYY-MM-DD`.
///
/// The diary is keyed by local date (not by a UTC timestamp), so "today"
/// means the user's today. Every date string sent to the server goes
/// through these helpers.
enum LocalDay {
    static var calendar: Calendar { Calendar.current }

    /// `2026-11-29` for the day containing `date`.
    static func key(for date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static var todayKey: String { key(for: .now) }

    /// Start of the day for a `YYYY-MM-DD` key, or `nil` if it can't be parsed.
    static func date(from key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// Every day key from `start` through `end` (inclusive).
    static func keys(from start: Date, through end: Date) -> [String] {
        var keys: [String] = []
        var day = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        while day <= last {
            keys.append(key(for: day))
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return keys
    }

    /// "Mon, Nov 30" style label for a key.
    static func shortLabel(for key: String) -> String {
        guard let date = date(from: key) else { return key }
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}

/// ISO-8601 timestamps for the API. Accepts `Z`, `+00:00`, fractional seconds
/// and naive timestamps (treated as UTC), because Python servers emit all of them.
enum APITimestamp {
    static func string(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    static func date(from string: String) -> Date? {
        var value = string.replacingOccurrences(
            of: #"\.\d+"#, with: "", options: .regularExpression
        )
        let hasZone = value.hasSuffix("Z")
            || value.range(of: #"[+-]\d{2}:?\d{2}$"#, options: .regularExpression) != nil
        if !hasZone { value += "Z" }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value)
    }
}
