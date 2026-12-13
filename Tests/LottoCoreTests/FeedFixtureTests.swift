import Foundation
import Testing
@testable import LottoCore

/// Sanitized feed shapes from the polish plan (Phase 0). Timeouts are a URLSession concern and live in the app.
@Suite struct FeedFixtureTests {
    func row(_ game: String = "6-55", date: String = "2026-11-14", time: String = "21:00:00",
             _ numbers: [String] = ["04", "28", "30", "31", "41", "44"], jackpot: String = "365508104.29",
             winners: String = "0", status: String = "published_third_party",
             retrieved: String = "2026-11-15T09:00:00+00:00") -> String {
        let nums = numbers.map { "\"\($0)\"" }.joined(separator: ",")
        return #"{"game":"\#(game)","draw_date":"\#(date)","draw_time":"\#(time)","numbers":[\#(nums)],"jackpot":\#(jackpot),"winners":\#(winners),"source_status":"\#(status)","retrieved_at":"\#(retrieved)"}"#
    }

    func decode(_ rows: [String]) throws -> [Draw] {
        try ResultsAPI.decode(data: Data("[\(rows.joined(separator: ","))]".utf8), status: 200)
    }

    @Test func noData() throws {
        #expect(try decode([]).isEmpty)
    }

    @Test func normalDataKeepsFeedOrder() throws {
        let draws = try decode([row(date: "2026-11-14"), row(date: "2026-11-12")])
        #expect(draws.map(\.drawDate) == ["2026-11-14", "2026-11-12"])
    }

    @Test func dateGapIsNotFilledIn() throws {
        let draws = try decode([row(date: "2026-11-14"), row(date: "2026-11-05")])
        #expect(draws.count == 2)
    }

    @Test func duplicateDrawShowsOnce() throws {
        #expect(try decode([row(), row()]).count == 1)
    }

    @Test func changedJackpotKeepsNewestRetrieval() throws {
        let draws = try decode([row(jackpot: "1.0", retrieved: "2026-11-15T09:00:00+00:00"),
                                row(jackpot: "2.0", retrieved: "2026-11-15T10:00:00+00:00")])
        #expect(draws.count == 1 && draws[0].jackpot == 2.0)
    }

    @Test func provisionalStaysProvisional() throws {
        let draws = try decode([row("swertres", time: "14:00:00", ["0", "0", "7"], jackpot: "null",
                                    winners: "null", status: "preliminary")])
        #expect(draws[0].isPreliminary && draws[0].winners == nil && draws[0].numbers == ["0", "0", "7"])
    }

    @Test func malformedRowsAreDroppedNotFatal() throws {
        let draws = try decode([
            row(),
            #"{"game":"6-55","numbers":"oops"}"#,                    // wrong shape
            row(date: "2026-11-12", ["04", "04", "30", "31", "41", "44"]), // repeat in a pool game
            row(date: "2026-11-10", ["04", "28", "30", "31", "41", "99"]), // out of range
            row(date: "2026-11-08", ["04", "28", "30"]),                   // wrong count
            row("powerball"),                                             // unknown game
        ])
        #expect(draws.map(\.drawDate) == ["2026-11-14"])
    }

    @Test func ruleValidation() {
        #expect(Game.named("6d")!.isValid(["0", "0", "0", "9", "9", "9"]))
        #expect(!Game.named("6d")!.isValid(["0", "0", "0", "9", "9", "10"]))
        #expect(Game.named("ez2")!.isValid(["31", "31"]))
        #expect(!Game.named("ez2")!.isValid(["00", "31"]))
        #expect(!Game.named("6-42")!.isValid(["1", "2", "3", "4", "5", "x"]))
    }
}
