import Foundation

/// Normal draw times on Philippine time. Holidays and advisories can change real draws.
public struct DrawSchedule: Sendable {
    public static let manila = TimeZone(identifier: "Asia/Manila")!

    public var calendar: Calendar

    public init(timeZone: TimeZone = DrawSchedule.manila) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: "en_US_POSIX")
        self.calendar = calendar
    }

    /// ISO weekday (Monday = 1 ... Sunday = 7) of a date in this calendar.
    public func isoWeekday(_ date: Date) -> Int {
        let weekday = calendar.component(.weekday, from: date) // Sunday = 1
        return weekday == 1 ? 7 : weekday - 1
    }

    /// Games scheduled to draw on `date`'s weekday in this calendar, in standard `Game.all` order.
    public func games(on date: Date) -> [Game] {
        let weekday = isoWeekday(date)
        return Game.all.filter { $0.days.contains(weekday) }
    }

    /// The next normal draw for `game` still remaining on `now`'s calendar day, or nil if none remain today.
    public func nextDrawToday(for game: Game, after now: Date) -> Date? {
        guard game.days.contains(isoWeekday(now)) else { return nil }
        let startOfToday = calendar.startOfDay(for: now)
        for hour in game.hours.sorted() {
            if let candidate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: startOfToday), candidate > now {
                return candidate
            }
        }
        return nil
    }

    /// The next normal draw strictly after `now`, looking up to two weeks ahead.
    public func nextDraw(for game: Game, after now: Date) -> Date? {
        let startOfToday = calendar.startOfDay(for: now)
        for offset in 0...14 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: startOfToday),
                  game.days.contains(isoWeekday(day)) else { continue }
            for hour in game.hours.sorted() {
                if let candidate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day), candidate > now {
                    return candidate
                }
            }
        }
        return nil
    }

    /// "2026-11-16": the feed's draw_date for a moment on this calendar.
    public func dayString(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The moment of a draw from the feed's "2026-11-16" and "21:00:00".
    public func date(day: String, time: String) -> Date? {
        let d = day.split(separator: "-").compactMap { Int($0) }
        let t = time.split(separator: ":").compactMap { Int($0) }
        guard d.count == 3, t.count >= 2 else { return nil }
        return calendar.date(from: DateComponents(year: d[0], month: d[1], day: d[2], hour: t[0], minute: t[1]))
    }

    /// "21:00:00", the feed's draw_time for an hour.
    public static func timeString(hour: Int) -> String { String(format: "%02d:00:00", hour) }

    /// "Tue, Fri, Sun" or "Daily".
    public static func daysLabel(_ days: Set<Int>) -> String {
        if days.count == 7 { return "Daily" }
        let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        return days.sorted().map { names[$0 - 1] }.joined(separator: ", ")
    }

    /// "2 PM, 5 PM, 9 PM" style label for draw hours.
    public static func hoursLabel(_ hours: [Int]) -> String {
        hours.sorted().map { "\($0 % 12 == 0 ? 12 : $0 % 12) \($0 < 12 ? "AM" : "PM")" }.joined(separator: ", ")
    }
}

/// Countdown text: "2h 05m 09s", or "05m 09s" under an hour.
public enum CountdownText {
    public static func format(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours >= 24 { return "\(hours / 24)d \(hours % 24)h" }
        if hours > 0 { return String(format: "%dh %02dm %02ds", hours, minutes, seconds) }
        return String(format: "%02dm %02ds", minutes, seconds)
    }
}
