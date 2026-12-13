import Foundation

/// What text recognition found on a ticket. Always shown to the user to confirm and edit before saving:
/// recognition misreads digits, and this is never a check of a real, paid ticket.
public struct ScannedTicket: Equatable, Sendable {
    public var game: Game?
    /// "2026-11-16", when a date was found.
    public var drawDate: String?
    /// Valid lines for `game`, in the feed's number format.
    public var lines: [[String]]
}

public enum TicketParser {
    private static let months = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    private static let monthPattern = "(JAN|FEB|MAR|APR|MAY|JUN|JUL|AUG|SEP|OCT|NOV|DEC)[A-Z]*\\.?"

    /// `text` is recognized text with one printed row per line.
    public static func parse(_ text: String) -> ScannedTicket {
        let upper = text.uppercased()
        let rows = upper.split(whereSeparator: \.isNewline).map(String.init)
        let game = detectGame(upper)
        let lines = game.map { game in rows.compactMap { numbers(in: $0, game: game) } } ?? []
        // Prefer a date on a "DRAW" row: tickets also print the purchase date.
        let date = rows.filter { $0.contains("DRAW") }.lazy.compactMap(detectDate).first ?? detectDate(upper)
        return ScannedTicket(game: game, drawDate: date, lines: lines)
    }

    static func detectGame(_ text: String) -> Game? {
        for n in [42, 45, 49, 55, 58] where text.range(of: "6\\s*/\\s*\(n)", options: .regularExpression) != nil {
            return Game.named("6-\(n)")
        }
        let words = [("ULTRA", "6-58"), ("GRAND", "6-55"), ("SUPER", "6-49"), ("MEGA", "6-45"), ("6D", "6d"),
                     ("4D", "4d"), ("SWERTRES", "swertres"), ("3D", "swertres"), ("EZ2", "ez2"), ("2D", "ez2")]
        for (word, code) in words where text.range(of: "\\b\(word)\\b", options: .regularExpression) != nil {
            return Game.named(code)
        }
        return nil
    }

    /// One printed line ("A. 04 12 23 31 40 51", "B 4 0 7", "C 407") as a valid pick, or nil.
    public static func numbers(in row: String, game: Game) -> [String]? {
        // Dates, times, the game name and amounts share digits with picks; skip rows that look like them.
        if row.contains(":") || row.contains("/") || months.contains(where: row.contains) { return nil }
        var runs = row.split(whereSeparator: { !("0"..."9").contains($0) }).map(String.init)
        if game.max == 9, runs.count == 1, runs[0].count == game.count { runs = runs[0].map(String.init) }
        guard runs.allSatisfy({ $0.count <= 2 }) else { return nil }
        let pick = runs.compactMap(Int.init).map(game.format)
        return game.isValid(pick) ? pick : nil
    }

    /// "2026-11-16" from 2026-11-16, 11/16/2026, 11/16/26, NOV 16, 2026, 16 NOV 2026 or 16-NOV-26.
    /// Slashed dates are read month first, the usual Philippine order; the review screen lets the user fix it.
    static func detectDate(_ text: String) -> String? {
        func make(_ y: Int, _ m: Int, _ d: Int) -> String? {
            let year = y < 100 ? 2000 + y : y
            guard (1...12).contains(m), (1...31).contains(d), (2000...2099).contains(year) else { return nil }
            return String(format: "%04d-%02d-%02d", year, m, d)
        }
        func month(_ name: String) -> Int { (months.firstIndex { name.hasPrefix($0) } ?? -1) + 1 }

        if let g = groups("(\\d{4})-(\\d{1,2})-(\\d{1,2})", text), let r = make(Int(g[0])!, Int(g[1])!, Int(g[2])!) { return r }
        if let g = groups("(\\d{1,2})/(\\d{1,2})/(\\d{2,4})", text), let r = make(Int(g[2])!, Int(g[0])!, Int(g[1])!) { return r }
        if let g = groups(monthPattern + "\\s*(\\d{1,2}),?\\s+(\\d{2,4})", text),
           let r = make(Int(g[2])!, month(g[0]), Int(g[1])!) { return r }
        if let g = groups("(\\d{1,2})[\\s-]+" + monthPattern + "[\\s-]+(\\d{2,4})", text),
           let r = make(Int(g[2])!, month(g[1]), Int(g[0])!) { return r }
        return nil
    }

    private static func groups(_ pattern: String, _ text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
    }
}
