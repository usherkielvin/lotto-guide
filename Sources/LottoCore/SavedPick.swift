import Foundation

/// A line of numbers kept on this phone. Picks saved before ticket scanning have no draw fields and keep
/// decoding unchanged (the new fields are optional), so nothing already saved is lost.
public struct SavedPick: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var game: String
    public var numbers: [String]
    public var createdAt: Date
    /// The draw this line is for, as the feed writes it ("2026-11-16", "21:00:00"). Nil compares with the latest draw.
    public var drawDate: String?
    public var drawTime: String?
    /// Lines from the same scanned or typed ticket share this.
    public var ticket: UUID?
    /// "lucky", "scan" or "manual". Text, not an enum, so a future value can't make old builds drop the pick.
    public var source: String?

    public init(id: UUID = UUID(), game: String, numbers: [String], createdAt: Date = Date(),
                drawDate: String? = nil, drawTime: String? = nil, ticket: UUID? = nil, source: String? = nil) {
        self.id = id
        self.game = game
        self.numbers = numbers
        self.createdAt = createdAt
        self.drawDate = drawDate
        self.drawTime = drawTime
        self.ticket = ticket
        self.source = source
    }

    /// The draw time this pick is for: its own, or the game's last daily draw (the only one for 6/N, 6D, 4D).
    public var effectiveDrawTime: String? {
        guard drawDate != nil else { return nil }
        return drawTime ?? Game.named(game)?.hours.max().map(DrawSchedule.timeString)
    }

    /// Where this pick stands against the draws on the phone. Never a prize claim: just which numbers match.
    public func status(draws: [Draw], schedule: DrawSchedule, now: Date) -> PickStatus {
        guard let game = Game.named(game) else { return .noResult }
        let mine = draws.filter { $0.game == game.code }
        guard let drawDate, let time = effectiveDrawTime else {
            guard let latest = mine.max(by: { ($0.drawDate, $0.drawTime) < ($1.drawDate, $1.drawTime) }) else {
                return .noResult
            }
            return .compared(latest, matched: game.matchedIndices(pick: numbers, result: latest.numbers))
        }
        if let draw = mine.first(where: { $0.drawDate == drawDate && $0.drawTime == time }) {
            return .compared(draw, matched: game.matchedIndices(pick: numbers, result: draw.numbers))
        }
        let when = schedule.date(day: drawDate, time: time)
        if let when, when > now { return .upcoming(when) }
        return .awaiting(when)
    }
}

public enum PickStatus: Equatable, Sendable {
    /// Compared with a published draw (which may itself be preliminary: check `draw.isPreliminary`).
    case compared(Draw, matched: Set<Int>)
    /// The ticket's draw has not happened yet.
    case upcoming(Date)
    /// The draw time has passed but the feed has no result for it yet. Not a loss.
    case awaiting(Date?)
    /// No date on the pick and no result loaded for its game.
    case noResult
}
