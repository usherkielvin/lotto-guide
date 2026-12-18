import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// One row of `lotto.draws` in Supabase. Numbers are text so leading zeros survive.
public struct Draw: Codable, Equatable, Identifiable, Sendable {
    public var game: String
    public var drawDate: String
    public var drawTime: String
    public var numbers: [String]
    public var jackpot: Double?
    public var winners: Int?
    public var sourceStatus: String
    public var retrievedAt: String

    enum CodingKeys: String, CodingKey {
        case game, numbers, jackpot, winners
        case drawDate = "draw_date"
        case drawTime = "draw_time"
        case sourceStatus = "source_status"
        case retrievedAt = "retrieved_at"
    }

    public var id: String { "\(game)|\(drawDate)|\(drawTime)" }

    /// Early 2 PM / 5 PM digit results the feed marks unconfirmed. Never shown as verified.
    public var isPreliminary: Bool { sourceStatus == "preliminary" }

    public var name: String { Game.named(game)?.name ?? game }

    /// "9:00 PM" from "21:00:00".
    public var timeLabel: String {
        let parts = drawTime.split(separator: ":").compactMap { Int($0) }
        guard parts.count >= 2 else { return drawTime }
        let hour = parts[0]
        return String(format: "%d:%02d %@", hour % 12 == 0 ? 12 : hour % 12, parts[1], hour < 12 ? "AM" : "PM")
    }

    /// Whole pesos, nil when the feed did not publish a jackpot.
    public var jackpotPesos: Int64? { jackpot.map { Int64($0.rounded()) } }

    /// Clean multi-line text for Copy / ShareLink.
    public var shareText: String {
        var lines = [
            "\(name) (\(drawDate) · \(timeLabel) PHT)" + (isPreliminary ? " [Preliminary]" : ""),
            numbers.joined(separator: "-"),
        ]
        var meta: [String] = []
        if let jackpotPesos { meta.append("Jackpot: \(PesoText.whole(jackpotPesos))") }
        if let winners { meta.append(winners == 1 ? "1 winner" : "\(winners) winners") }
        if !meta.isEmpty { lines.append(meta.joined(separator: " · ")) }
        return lines.joined(separator: "\n")
    }
}

public enum APIError: LocalizedError, Equatable, Sendable {
    case unreachable
    case server(status: Int)
    case unreadable

    public var errorDescription: String? {
        switch self {
        case .unreachable: "Cannot reach the results server. Showing the last saved results."
        case .server(let status): "The results server answered with an error (HTTP \(status))."
        case .unreadable: "The results server sent a reply the app could not read."
        }
    }
}

/// Read-only access to the public results table. The key is the publishable key: RLS only allows SELECT.
public enum ResultsAPI {
    public static let baseURL = URL(string: "https://xbpcrdewdqztshcqwmhk.supabase.co/rest/v1/draws")!
    public static let publishableKey = "sb_publishable_mdbxAUR7prJ1lrWomdKzag_9CQMhNEG"

    /// Newest draws of one game first; with `day` ("2026-11-16"), only that day's draws.
    public static func request(game: String, limit: Int, day: String? = nil) -> URLRequest {
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "game", value: "eq.\(game)"),
            URLQueryItem(name: "order", value: "draw_date.desc,draw_time.desc"),
            URLQueryItem(name: "limit", value: String(limit)),
        ]
        if let day { components.queryItems?.append(URLQueryItem(name: "draw_date", value: "eq.\(day)")) }
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 15
        request.setValue(publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("lotto", forHTTPHeaderField: "Accept-Profile")
        return request
    }

    /// Rows that do not decode or break their game's rules are dropped, so one bad row cannot hide the rest.
    /// Duplicate draws (same game, date and time) keep the most recently retrieved row, so corrections win.
    public static func decode(data: Data, status: Int) throws -> [Draw] {
        guard (200..<300).contains(status) else { throw APIError.server(status: status) }
        let rows: [LossyDraw]
        do { rows = try JSONDecoder().decode([LossyDraw].self, from: data) } catch { throw APIError.unreadable }
        var result: [Draw] = []
        var index: [String: Int] = [:]
        for case let draw? in rows.map(\.draw) where Game.named(draw.game)?.isValid(draw.numbers) == true {
            if let i = index[draw.id] {
                // shortcut: compares ISO-8601 text, which only sorts right when the feed uses one format; parse dates if it ever mixes them.
                if draw.retrievedAt > result[i].retrievedAt { result[i] = draw }
            } else {
                index[draw.id] = result.count
                result.append(draw)
            }
        }
        return result
    }
}

private struct LossyDraw: Decodable {
    let draw: Draw?
    init(from decoder: Decoder) throws { draw = try? Draw(from: decoder) }
}
