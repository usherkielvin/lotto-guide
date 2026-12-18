import Foundation

/// One PCSO game: its pick format and normal draw schedule (Asia/Manila).
/// Codes match the results feed ("6-55", "6d", "swertres", "ez2").
public struct Game: Equatable, Hashable, Identifiable, Sendable {
    public let code: String
    public let name: String
    /// Ordered games (3D, 4D, 6D, 2D) allow repeats and keep their order; pool games are six different numbers.
    public let ordered: Bool
    public let count: Int
    public let min: Int
    public let max: Int
    /// ISO weekdays, Monday = 1 ... Sunday = 7.
    public let days: Set<Int>
    public let hours: [Int]

    public var id: String { code }

    public static let all: [Game] = [
        pool("6-42", "Lotto 6/42", 42, [2, 4, 6]),
        pool("6-45", "Mega Lotto 6/45", 45, [1, 3, 5]),
        pool("6-49", "Super Lotto 6/49", 49, [2, 4, 7]),
        pool("6-55", "Grand Lotto 6/55", 55, [1, 3, 6]),
        pool("6-58", "Ultra Lotto 6/58", 58, [2, 5, 7]),
        ordered("6d", "6D Lotto", 6, 0...9, [2, 4, 6], [21]),
        ordered("4d", "4D Lotto", 4, 0...9, [1, 3, 5], [21]),
        ordered("swertres", "3D Lotto", 3, 0...9, Set(1...7), [14, 17, 21]),
        // 2D Lotto (EZ2) is two numbers from 1-31, not digits.
        ordered("ez2", "2D Lotto", 2, 1...31, Set(1...7), [14, 17, 21]),
    ]

    public static func named(_ code: String) -> Game? { all.first { $0.code == code } }

    private static func pool(_ code: String, _ name: String, _ max: Int, _ days: Set<Int>) -> Game {
        Game(code: code, name: name, ordered: false, count: 6, min: 1, max: max, days: days, hours: [21])
    }

    private static func ordered(_ code: String, _ name: String, _ count: Int, _ range: ClosedRange<Int>,
                                _ days: Set<Int>, _ hours: [Int]) -> Game {
        Game(code: code, name: name, ordered: true, count: count, min: range.lowerBound, max: range.upperBound,
             days: days, hours: hours)
    }

    /// Random valid numbers as text, zero padded like the feed so digit games keep leading zeros.
    /// Pool games: six different numbers, sorted. Ordered games: independent values, repeats allowed.
    public func luckyPick<G: RandomNumberGenerator>(using generator: inout G) -> [String] {
        let text = format
        if ordered {
            return (0..<count).map { _ in text(Int.random(in: min...max, using: &generator)) }
        }
        return Array(Array(min...max).shuffled(using: &generator).prefix(count)).sorted().map(text)
    }

    /// SystemRandomNumberGenerator is cryptographically secure on Apple platforms.
    public func luckyPick() -> [String] {
        var generator = SystemRandomNumberGenerator()
        return luckyPick(using: &generator)
    }

    /// Random valid numbers while preserving locked positions (ordered games) or locked values (pool games).
    public func luckyPick<G: RandomNumberGenerator>(locked: [Int: String], using generator: inout G) -> [String] {
        let text = format
        if ordered {
            return (0..<count).map { idx in
                if let raw = locked[idx], let val = Int(raw), (min...max).contains(val) {
                    return text(val)
                }
                return text(Int.random(in: min...max, using: &generator))
            }
        }
        var kept: [Int] = []
        for idx in locked.keys.sorted() {
            if let raw = locked[idx], let val = Int(raw), (min...max).contains(val), !kept.contains(val), kept.count < count {
                kept.append(val)
            }
        }
        let needed = Swift.max(0, count - kept.count)
        let pool = (min...max).filter { !kept.contains($0) }
        let extra = Array(pool.shuffled(using: &generator).prefix(needed))
        return (kept + extra).sorted().map(text)
    }

    public func luckyPick(locked: [Int: String]) -> [String] {
        var generator = SystemRandomNumberGenerator()
        return luckyPick(locked: locked, using: &generator)
    }

    /// Shareable single-line summary for copying or sending a pick.
    public func formatPickText(_ numbers: [String]) -> String {
        "\(name): \(numbers.joined(separator: "-"))"
    }

    /// A number as the feed writes it for this game: "04" for 6/55 and 2D, "4" for digit games.
    public func format(_ n: Int) -> String {
        let s = String(n)
        return String(repeating: "0", count: Swift.max(0, String(max).count - s.count)) + s
    }

    /// True when `numbers` could be a real draw of this game: right count, in range, and distinct for pool games.
    public func isValid(_ numbers: [String]) -> Bool {
        let values = numbers.compactMap { Int($0) }
        guard values.count == count, numbers.count == count, values.allSatisfy({ (min...max).contains($0) }) else {
            return false
        }
        return ordered || Set(values).count == count
    }

    /// Informational only. Pool games: how many numbers are shared. Ordered games: same value in the same place.
    public func matchCount(pick: [String], result: [String]) -> Int {
        matchedIndices(pick: pick, result: result).count
    }

    /// Positions in `pick` that match, so the UI can highlight exactly those balls.
    public func matchedIndices(pick: [String], result: [String]) -> Set<Int> {
        let p = pick.map { Int($0) }
        let r = result.map { Int($0) }
        return Set(p.indices.filter { i in
            guard let value = p[i] else { return false }
            return ordered ? (i < r.count && r[i] == value) : r.contains(value)
        })
    }
}
