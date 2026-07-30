import Foundation

/// All date math and text goes through here.
///
/// Two rules this file exists to enforce:
/// 1. Never do timezone arithmetic with raw `secondsFromGMT` — always let `Calendar`
///    and `DateFormatter` resolve the zone, so DST transitions are handled for us.
/// 2. Never build a `DateFormatter` inside a view body. These views re-render every
///    second, and formatter construction is expensive enough to show up as jank.
@MainActor
enum Formatters {
    private static var timeFormatters: [String: DateFormatter] = [:]
    private static var dayFormatters: [String: DateFormatter] = [:]

    /// 12-hour time with AM/PM, e.g. `3:45 PM`. Locale-independent by design —
    /// the widget always speaks AM/PM regardless of system region settings.
    static func time(_ date: Date, in timeZone: TimeZone) -> String {
        formatter(for: timeZone, cache: &timeFormatters, format: "h:mm a").string(from: date)
    }

    /// Short weekday + day, e.g. `Thu 30 Jul`.
    static func day(_ date: Date, in timeZone: TimeZone) -> String {
        formatter(for: timeZone, cache: &dayFormatters, format: "EEE d MMM").string(from: date)
    }

    private static func formatter(
        for timeZone: TimeZone,
        cache: inout [String: DateFormatter],
        format: String
    ) -> DateFormatter {
        if let cached = cache[timeZone.identifier] { return cached }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        formatter.timeZone = timeZone
        cache[timeZone.identifier] = formatter
        return formatter
    }

    /// `GMT+3`, `GMT-4:30`, `GMT` — the offset actually in effect at `date`, so a
    /// zone observing DST reads correctly rather than showing its standard offset.
    static func offsetLabel(for timeZone: TimeZone, at date: Date) -> String {
        let seconds = timeZone.secondsFromGMT(for: date)
        if seconds == 0 { return "GMT" }
        let sign = seconds < 0 ? "-" : "+"
        let minutes = abs(seconds) / 60
        let (hours, remainder) = (minutes / 60, minutes % 60)
        return remainder == 0
            ? "GMT\(sign)\(hours)"
            : String(format: "GMT%@%d:%02d", sign, hours, remainder)
    }

    /// Difference in calendar days between how `date` reads in `timeZone` versus in
    /// `reference`. Positive means the zone is already on a later date.
    static func dayOffset(of date: Date, in timeZone: TimeZone, reference: TimeZone) -> Int {
        var zoneCalendar = Calendar(identifier: .gregorian)
        zoneCalendar.timeZone = timeZone
        var referenceCalendar = Calendar(identifier: .gregorian)
        referenceCalendar.timeZone = reference

        // Compare the two zones' notion of "which day is it", not the instants
        // themselves: pull the y/m/d each zone reads and diff those as plain dates.
        let zoneDay = zoneCalendar.dateComponents([.year, .month, .day], from: date)
        let referenceDay = referenceCalendar.dateComponents([.year, .month, .day], from: date)

        var utcCalendar = Calendar(identifier: .gregorian)
        utcCalendar.timeZone = TimeZone(identifier: "UTC")!
        guard let zoneDate = utcCalendar.date(from: zoneDay),
              let referenceDate = utcCalendar.date(from: referenceDay) else { return 0 }

        return utcCalendar.dateComponents([.day], from: referenceDate, to: zoneDate).day ?? 0
    }

    /// Human label for a day offset — `nil` when the zone is on the same date, since
    /// the common case should render no badge at all.
    static func dayOffsetLabel(_ offset: Int) -> String? {
        switch offset {
        case 0: return nil
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        case let value where value > 0: return "+\(value) days"
        default: return "\(offset) days"
        }
    }

    /// True when `date` falls in daylight hours (06:00–17:59) for the zone.
    static func isDaytime(_ date: Date, in timeZone: TimeZone) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let hour = calendar.component(.hour, from: date)
        return hour >= 6 && hour < 18
    }

    /// `4:12 PM` shrunk for the menu bar, where horizontal space is scarce.
    static func menuBarTime(_ date: Date, in timeZone: TimeZone) -> String {
        time(date, in: timeZone)
    }

    /// A short stand-in for a city name in the menu bar: `New York` -> `NYC`-ish.
    /// Falls back to the first word, which reads fine for `Cairo`, `Tokyo`, `Berlin`.
    static func abbreviate(city: String) -> String {
        let words = city.split(separator: " ")
        if words.count >= 2 {
            return words.compactMap(\.first).map(String.init).joined().uppercased()
        }
        return city
    }

    /// Minutes elapsed since local midnight — the scrubber's coordinate space.
    static func minutesSinceMidnight(_ date: Date, in timeZone: TimeZone) -> Double {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return Double((components.hour ?? 0) * 60 + (components.minute ?? 0))
    }

    /// Renders a scrubber position as `3:45 PM` without needing a `Date`.
    static func label(forMinutesSinceMidnight minutes: Double) -> String {
        let total = Int(minutes.rounded()) % (24 * 60)
        let (hour24, minute) = (total / 60, total % 60)
        let suffix = hour24 < 12 ? "AM" : "PM"
        let hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12
        return String(format: "%d:%02d %@", hour12, minute, suffix)
    }
}
