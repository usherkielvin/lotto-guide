import Foundation
import Testing
@testable import LottoCore

@Suite struct SavedPickTests {
    let schedule = DrawSchedule()

    func draw(_ game: String, _ date: String, _ numbers: [String], time: String = "21:00:00",
              status: String = "published_third_party") -> Draw {
        Draw(game: game, drawDate: date, drawTime: time, numbers: numbers, jackpot: nil, winners: nil,
             sourceStatus: status, retrievedAt: "2026-11-16T14:00:00+00:00")
    }

    @Test func picksSavedByTheOldAppStillDecode() throws {
        // Exactly what picks.v1 held before ticket scanning: JSONEncoder defaults, no draw fields.
        let old = #"[{"id":"6F1C2C55-7A3B-4C1E-9E0B-2D3A4B5C6D7E","game":"6-55","numbers":["04","10","20","30","40","50"],"createdAt":784900000.5}]"#
        let picks = try JSONDecoder().decode([SavedPick].self, from: Data(old.utf8))
        #expect(picks.count == 1 && picks[0].numbers[0] == "04" && picks[0].drawDate == nil && picks[0].source == nil)
        // And a round trip keeps the new fields.
        var pick = picks[0]
        pick.drawDate = "2026-11-16"
        let again = try JSONDecoder().decode(SavedPick.self, from: JSONEncoder().encode(pick))
        #expect(again == pick)
    }

    @Test func undatedPickComparesWithNewestDraw() {
        let pick = SavedPick(game: "6-55", numbers: ["04", "10", "20", "30", "40", "50"])
        let status = pick.status(draws: [draw("6-55", "2026-11-11", ["01", "02", "03", "05", "06", "07"]),
                                         draw("6-55", "2026-11-14", ["50", "04", "11", "12", "13", "14"])],
                                 schedule: schedule, now: .now)
        guard case .compared(let d, let matched) = status else { Issue.record("\(status)"); return }
        #expect(d.drawDate == "2026-11-14" && matched == [0, 5])
    }

    @Test func datedTicketWaitsThenCompares() {
        let pick = SavedPick(game: "6-55", numbers: ["04", "10", "20", "30", "40", "50"], drawDate: "2026-11-16")
        let before = schedule.date(day: "2026-11-16", time: "20:00")!
        let after = schedule.date(day: "2026-11-16", time: "22:00")!
        let older = [draw("6-55", "2026-11-14", ["04", "10", "20", "30", "40", "50"])]
        // The 14th's result must not count for a ticket dated the 16th.
        #expect(pick.status(draws: older, schedule: schedule, now: before) == .upcoming(schedule.date(day: "2026-11-16", time: "21:00")!))
        #expect(pick.status(draws: older, schedule: schedule, now: after) == .awaiting(schedule.date(day: "2026-11-16", time: "21:00")!))
        let mine = draw("6-55", "2026-11-16", ["04", "10", "21", "31", "41", "51"])
        #expect(pick.status(draws: older + [mine], schedule: schedule, now: after) == .compared(mine, matched: [0, 1]))
    }

    @Test func threeDTicketUsesItsOwnDrawTime() {
        let pick = SavedPick(game: "swertres", numbers: ["4", "0", "7"], drawDate: "2026-11-16", drawTime: "14:00:00")
        let two = draw("swertres", "2026-11-16", ["7", "0", "4"], time: "14:00:00")
        let nine = draw("swertres", "2026-11-16", ["4", "0", "7"], time: "21:00:00")
        // Order matters in 3D: only the middle 0 matches at 2 PM; the 9 PM draw is a different draw.
        #expect(pick.status(draws: [nine, two], schedule: schedule, now: .now) == .compared(two, matched: [1]))
    }
}

@Suite struct TicketParserTests {
    @Test func grandLottoTicket() {
        let text = """
        PCSO
        GRAND LOTTO 6/55
        DRAW DATE: NOV 16, 2026
        A. 04 12 23 31 40 51
        B. 01 02 03 04 05 05
        C. 07 14 21 28 35 55
        PRICE P20.00
        11/15/2026 18:42:07
        """
        let ticket = TicketParser.parse(text)
        #expect(ticket.game?.code == "6-55")
        #expect(ticket.drawDate == "2026-11-16") // the DRAW row wins over the purchase date
        #expect(ticket.lines == [["04", "12", "23", "31", "40", "51"], ["07", "14", "21", "28", "35", "55"]])
    }

    @Test func digitGameRowsKeepZerosAndOrder() {
        let ticket = TicketParser.parse("3D LOTTO\nDRAW 16-NOV-26\nA 0 0 7\nB 407\nC 4 0\n")
        #expect(ticket.game?.code == "swertres" && ticket.drawDate == "2026-11-16")
        #expect(ticket.lines == [["0", "0", "7"], ["4", "0", "7"]])
    }

    @Test func twoDSkipsDatesAndPrices() {
        let ticket = TicketParser.parse("EZ2\n11/16/26\nP24.00\nA 31 05\n")
        #expect(ticket.game?.code == "ez2" && ticket.drawDate == "2026-11-16" && ticket.lines == [["31", "05"]])
    }

    @Test func unknownTextFindsNothing() {
        let ticket = TicketParser.parse("grocery receipt\nmilk 85.00")
        #expect(ticket.game == nil && ticket.lines.isEmpty && ticket.drawDate == nil)
    }

    @Test func dateFormats() {
        #expect(TicketParser.detectDate("2026-11-16") == "2026-11-16")
        #expect(TicketParser.detectDate("16 NOVEMBER 2026") == "2026-11-16")
        #expect(TicketParser.detectDate("13/40/2026") == nil)
    }

    @Test func dayFilterInRequest() {
        let url = ResultsAPI.request(game: "6-55", limit: 5, day: "2026-11-16").url!.absoluteString
        #expect(url.contains("draw_date=eq.2026-11-16"))
    }
}
