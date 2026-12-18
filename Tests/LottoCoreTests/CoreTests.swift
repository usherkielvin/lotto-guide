import Foundation
import Testing
@testable import LottoCore

@Suite struct GameTests {
    @Test func poolPicksAreSixDistinctSortedPaddedInRange() {
        for game in Game.all where !game.ordered {
            for _ in 0..<200 {
                let pick = game.luckyPick()
                let numbers = pick.compactMap { Int($0) }
                #expect(pick.count == 6 && Set(numbers).count == 6)
                #expect(numbers.allSatisfy { (1...game.max).contains($0) })
                #expect(numbers == numbers.sorted())
                #expect(pick.allSatisfy { $0.count == 2 })
            }
        }
    }

    @Test func digitGamesKeepLeadingZerosAndAllowRepeats() {
        var zero = SystemRandomNumberGenerator()
        let six = Game.named("6d")!
        for _ in 0..<200 {
            let pick = six.luckyPick(using: &zero)
            #expect(pick.count == 6 && pick.allSatisfy { $0.count == 1 && Int($0)! <= 9 })
        }
        #expect(Game.named("swertres")!.luckyPick().count == 3)
        #expect(Game.named("4d")!.luckyPick().count == 4)
    }

    @Test func twoDIsTwoNumbersOneToThirtyOne() {
        let game = Game.named("ez2")!
        for _ in 0..<300 {
            let pick = game.luckyPick()
            #expect(pick.count == 2 && pick.allSatisfy { $0.count == 2 && (1...31).contains(Int($0)!) })
        }
    }

    @Test func matchCounting() {
        #expect(Game.named("6-55")!.matchCount(pick: ["04", "10", "20", "30", "40", "50"],
                                              result: ["04", "11", "20", "31", "40", "55"]) == 3)
        #expect(Game.named("swertres")!.matchCount(pick: ["7", "9", "5"], result: ["7", "5", "9"]) == 1)
    }

    @Test func lockedLuckyPickPreservesLockedNumbers() {
        let poolGame = Game.named("6-58")!
        for _ in 0..<50 {
            let pick = poolGame.luckyPick(locked: [0: "07", 2: "42"])
            #expect(poolGame.isValid(pick))
            #expect(pick.contains("07") && pick.contains("42"))
        }

        let digitGame = Game.named("swertres")!
        for _ in 0..<50 {
            let pick = digitGame.luckyPick(locked: [1: "0"])
            #expect(digitGame.isValid(pick))
            #expect(pick[1] == "0")
        }

        #expect(poolGame.formatPickText(["01", "02", "03", "04", "05", "06"]) == "Ultra Lotto 6/58: 01-02-03-04-05-06")
    }
}

@Suite struct ScheduleTests {
    let schedule = DrawSchedule()

    func manila(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date {
        schedule.calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    @Test func weekdaysAreIso() {
        #expect(schedule.isoWeekday(manila(2026, 11, 11, 10)) == 3) // Wednesday
        #expect(schedule.isoWeekday(manila(2026, 11, 15, 10)) == 7) // Sunday
    }

    @Test func nextDrawForMultiDrawDailyGame() {
        let game = Game.named("swertres")!
        #expect(schedule.nextDraw(for: game, after: manila(2026, 11, 11, 15, 30)) == manila(2026, 11, 11, 17))
        #expect(schedule.nextDraw(for: game, after: manila(2026, 11, 11, 21)) == manila(2026, 11, 12, 14))
    }

    @Test func nextDrawSkipsNonDrawDays() {
        // Ultra 6/58 draws Tue, Fri, Sun. From Wednesday the next one is Friday 9 PM.
        #expect(schedule.nextDraw(for: Game.named("6-58")!, after: manila(2026, 11, 11, 10)) == manila(2026, 11, 13, 21))
    }

    @Test func gamesOnWeekdayAndNextDrawToday() {
        // 2026-11-12 is Thursday (ISO 4): 6-42, 6-49, 6d, swertres, ez2.
        let thuAfternoon = manila(2026, 11, 12, 15, 30)
        let codes = schedule.games(on: thuAfternoon).map(\.code)
        #expect(codes == ["6-42", "6-49", "6d", "swertres", "ez2"])

        #expect(schedule.nextDrawToday(for: Game.named("6-42")!, after: thuAfternoon) == manila(2026, 11, 12, 21))
        #expect(schedule.nextDrawToday(for: Game.named("swertres")!, after: thuAfternoon) == manila(2026, 11, 12, 17))
        #expect(schedule.nextDrawToday(for: Game.named("6-58")!, after: thuAfternoon) == nil)
        #expect(schedule.nextDrawToday(for: Game.named("6-42")!, after: manila(2026, 11, 12, 21, 5)) == nil)
    }

    @Test func labels() {
        #expect(DrawSchedule.daysLabel(Set(1...7)) == "Daily")
        #expect(DrawSchedule.daysLabel([7, 2, 5]) == "Tue, Fri, Sun")
        #expect(DrawSchedule.hoursLabel([21, 14, 17]) == "2 PM, 5 PM, 9 PM")
    }

    @Test func countdown() {
        #expect(CountdownText.format(3 * 3600 + 5 * 60 + 9) == "3h 05m 09s")
        #expect(CountdownText.format(65) == "01m 05s")
        #expect(CountdownText.format(-5) == "00m 00s")
        #expect(CountdownText.format(50 * 3600) == "2d 2h")
    }
}

@Suite struct TextTests {
    @Test func pesos() {
        #expect(PesoText.whole(124_187_419) == "₱124,187,419")
        #expect(PesoText.compact(75_000_000) == "₱75M")
        #expect(PesoText.compact(124_187_419) == "₱124.2M")
        #expect(PesoText.compact(65_244) == "₱65,244")
    }
}

@Suite struct APITests {
    @Test func decodesSupabaseRowKeepingLeadingZeros() throws {
        let json = #"""
        [{"game":"6-55","draw_date":"2026-11-14","draw_time":"21:00:00","numbers":["30","28","41","44","04","31"],
          "jackpot":365508104.29,"winners":0,"source_status":"published_third_party","retrieved_at":"2026-11-15T09:00:00+00:00"},
         {"game":"swertres","draw_date":"2026-11-15","draw_time":"17:00:00","numbers":["0","2","8"],
          "jackpot":null,"winners":null,"source_status":"preliminary","retrieved_at":"2026-11-15T09:00:00+00:00"}]
        """#
        let draws = try ResultsAPI.decode(data: Data(json.utf8), status: 200)
        #expect(draws[0].numbers[4] == "04" && draws[0].jackpotPesos == 365_508_104)
        #expect(draws[0].timeLabel == "9:00 PM" && !draws[0].isPreliminary)
        #expect(draws[1].numbers == ["0", "2", "8"] && draws[1].isPreliminary && draws[1].jackpotPesos == nil)
        #expect(draws[1].timeLabel == "5:00 PM" && draws[1].name == "3D Lotto")
        #expect(draws[0].shareText.contains("Grand Lotto 6/55 (2026-11-14 · 9:00 PM PHT)"))
        #expect(draws[0].shareText.contains("30-28-41-44-04-31"))
        #expect(draws[0].shareText.contains("₱365,508,104"))
        #expect(draws[1].shareText.contains("[Preliminary]"))
    }

    @Test func ticketGroupingCombinesSharedTicketIDs() {
        let tid = UUID()
        let a = SavedPick(game: "6-55", numbers: ["01", "02", "03", "04", "05", "06"], drawDate: "2026-11-16", ticket: tid, source: "scan")
        let b = SavedPick(game: "6-55", numbers: ["11", "12", "13", "14", "15", "16"], drawDate: "2026-11-16", ticket: tid, source: "scan")
        let solo = SavedPick(game: "6-55", numbers: ["21", "22", "23", "24", "25", "26"], source: "lucky")
        let groups = SavedPick.groupedByTicket([a, solo, b])
        #expect(groups.count == 2)
        #expect(groups[0].ticketID == tid && groups[0].picks.count == 2)
        #expect(groups[1].ticketID == nil && groups[1].picks.count == 1)
    }

    @Test func rejectsErrorsAndGarbage() {
        #expect(throws: APIError.server(status: 401)) { try ResultsAPI.decode(data: Data(), status: 401) }
        #expect(throws: APIError.unreadable) { try ResultsAPI.decode(data: Data("{}".utf8), status: 200) }
    }

    @Test func requestIsReadOnlyLottoSchema() {
        let request = ResultsAPI.request(game: "6-55", limit: 1)
        #expect(request.httpMethod == "GET")
        #expect(request.value(forHTTPHeaderField: "Accept-Profile") == "lotto")
        #expect(request.url?.absoluteString.contains("game=eq.6-55") == true)
        #expect(request.url?.absoluteString.contains("limit=1") == true)
    }
}
