import BackgroundTasks
import Foundation
import LottoCore
import Observation
import UserNotifications

struct SimRun: Codable, Identifiable, Equatable {
    var id = UUID()
    var game: String
    var ticket: [String]
    var draw: [String]
    var matches: Int
    var at = Date()
}

/// App-wide state. Results come from the public Supabase table (read only); saved picks, tickets, alert
/// settings and simulator history live only on this phone.
@MainActor
@Observable
final class AppModel {
    static let refreshTaskID = "com.usherponce.lottosimulator.results"
    private static let latestKey = "latest.v2"
    private static let picksKey = "picks.v1"
    private static let simKey = "sim.v1"
    private static let ticketDrawsKey = "ticketDraws.v1"
    private static let notifiedKey = "notified.v1"
    private static let alertsKey = "alerts.v1"
    private static let favoritesKey = "favorites.v1"

    private(set) var latest: [Draw] = []
    /// Results for dated tickets whose draw is no longer the newest one of its game.
    private(set) var ticketDraws: [Draw] = []
    /// True while the list on screen is the last saved copy because the server could not be reached.
    private(set) var stale = false
    private(set) var loading = false
    private(set) var savedPicks: [SavedPick] = []
    private(set) var simRuns: [SimRun] = []
    private(set) var alertsOn: Bool
    private(set) var favoriteGames: Set<String> = []
    /// Draw ids (plus source status) already announced, so each result alerts once.
    private var notified: Set<String>

    let schedule = DrawSchedule()

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.latestKey) {
            latest = (try? JSONDecoder().decode([Draw].self, from: data)) ?? []
        }
        if let data = defaults.data(forKey: Self.picksKey) {
            do {
                savedPicks = try JSONDecoder().decode([SavedPick].self, from: data)
            } catch {
                // Never let a format problem erase saved picks: keep the raw copy before anything overwrites it.
                defaults.set(data, forKey: Self.picksKey + ".unreadable")
            }
        }
        simRuns = Self.load(Self.simKey)
        ticketDraws = Self.load(Self.ticketDrawsKey)
        notified = Set(Self.load(Self.notifiedKey) as [String])
        favoriteGames = Set(Self.load(Self.favoritesKey) as [String])
        alertsOn = defaults.bool(forKey: Self.alertsKey)
    }

    // MARK: - Favorites

    func isFavorite(_ game: Game) -> Bool {
        favoriteGames.contains(game.code)
    }

    func toggleFavorite(_ game: Game) {
        if favoriteGames.contains(game.code) {
            favoriteGames.remove(game.code)
        } else {
            favoriteGames.insert(game.code)
        }
        Self.store(Array(favoriteGames).sorted(), Self.favoritesKey)
    }

    func ordered(_ games: [Game]) -> [Game] {
        games.filter { favoriteGames.contains($0.code) } + games.filter { !favoriteGames.contains($0.code) }
    }

    func orderedDraws(_ draws: [Draw]) -> [Draw] {
        draws.filter { favoriteGames.contains($0.game) } + draws.filter { !favoriteGames.contains($0.game) }
    }

    // MARK: - Results

    /// Newest draw of every game, fetched in parallel so the wait is one timeout, not nine.
    /// A game that fails keeps its cached row and marks the screen stale; nothing cached is thrown away.
    /// Then fetches results for dated tickets and sends any result alerts.
    func refresh() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        let fetched = await withTaskGroup(of: (String, [Draw]?).self) { group in
            for game in Game.all {
                group.addTask { (game.code, try? await Self.draws(game: game.code, limit: 1)) }
            }
            var byGame: [String: [Draw]?] = [:]
            for await (code, rows) in group { byGame[code] = rows }
            return byGame
        }
        if Task.isCancelled { return }
        let rows = Game.all.flatMap { game in
            fetched[game.code].flatMap { $0 } ?? latest.filter { $0.game == game.code }
        }
        stale = fetched.values.contains { $0 == nil }
        if !rows.isEmpty {
            latest = rows
            Self.store(rows, Self.latestKey)
        }
        await refreshTicketDraws()
        await syncAlerts()
    }

    /// Past draws of one game, newest first.
    func draws(game: String, limit: Int) async throws -> [Draw] {
        try await Self.draws(game: game, limit: limit)
    }

    nonisolated static func draws(game: String, limit: Int, day: String? = nil) async throws -> [Draw] {
        do {
            let request = ResultsAPI.request(game: game, limit: limit, day: day)
            let (data, response) = try await URLSession.shared.data(for: request)
            return try ResultsAPI.decode(data: data, status: (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch let error as APIError {
            throw error
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw APIError.unreachable
        }
    }

    var updatedAt: Date? {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        return latest.compactMap { parser.date(from: $0.retrievedAt) ?? plain.date(from: $0.retrievedAt) }.max()
    }

    func latest(for game: Game) -> Draw? { latest.first { $0.game == game.code } }

    func status(of pick: SavedPick, now: Date = .now) -> PickStatus {
        pick.status(draws: latest + ticketDraws, schedule: schedule, now: now)
    }

    /// Fetches the day of every dated ticket whose draw has passed without a result on the phone, or whose
    /// result is still preliminary. Keeps only draws some saved ticket refers to.
    private func refreshTicketDraws() async {
        var wanted: Set<[String]> = []
        for pick in savedPicks {
            guard let day = pick.drawDate else { continue }
            switch status(of: pick) {
            case .awaiting: wanted.insert([pick.game, day])
            case .compared(let draw, _) where draw.isPreliminary: wanted.insert([pick.game, day])
            default: break
            }
        }
        var byID = Dictionary(ticketDraws.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        if !wanted.isEmpty {
            let fetched = await withTaskGroup(of: [Draw].self) { group in
                for key in wanted {
                    group.addTask { (try? await Self.draws(game: key[0], limit: 5, day: key[1])) ?? [] }
                }
                var all: [Draw] = []
                for await rows in group { all += rows }
                return all
            }
            for draw in fetched { byID[draw.id] = draw }
        }
        let referenced = Set(savedPicks.compactMap { pick in pick.drawDate.map { [pick.game, $0] } })
        ticketDraws = byID.values.filter { referenced.contains([$0.game, $0.drawDate]) }
        Self.store(ticketDraws, Self.ticketDrawsKey)
    }

    // MARK: - Saved picks and tickets (on this phone only)

    func savePick(game: Game, numbers: [String], drawDate: String? = nil, drawTime: String? = nil) {
        savedPicks.insert(
            SavedPick(game: game.code, numbers: numbers, drawDate: drawDate, drawTime: drawTime, source: "lucky"),
            at: 0
        )
        Self.store(savedPicks, Self.picksKey)
        if drawDate != nil {
            Task {
                await refreshTicketDraws()
                await syncAlerts()
            }
        }
    }

    /// Pretty-printed JSON export of all saved picks for local backup or sharing.
    func exportSavedPicksJSON() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(savedPicks), let text = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return text
    }

    /// Lines from one scanned or typed ticket, all for the same draw.
    func saveTicket(game: Game, day: String, time: String?, lines: [[String]], source: String) {
        let ticket = UUID()
        let picks = lines.map {
            SavedPick(game: game.code, numbers: $0, drawDate: day, drawTime: time, ticket: ticket, source: source)
        }
        savedPicks.insert(contentsOf: picks, at: 0)
        Self.store(savedPicks, Self.picksKey)
        Task {
            await refreshTicketDraws()
            await syncAlerts()
        }
    }

    func delete(_ ids: Set<UUID>) {
        savedPicks.removeAll { ids.contains($0.id) }
        Self.store(savedPicks, Self.picksKey)
        Task { await syncAlerts() }
    }

    // MARK: - Result alerts (local notifications; no server, no account)

    /// Turns alerts on (asking iOS for permission) or off. Returns false when iOS permission was refused.
    func setAlerts(_ on: Bool) async -> Bool {
        var granted = on
        if on {
            granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        }
        alertsOn = granted
        UserDefaults.standard.set(granted, forKey: Self.alertsKey)
        await syncAlerts()
        await scheduleBackgroundRefresh()
        return granted == on
    }

    /// Two kinds of alert, because iOS decides when background refresh runs and may not run it at all:
    /// a reminder scheduled for after each ticket's draw (always delivered on time), and a result alert
    /// with the match count when a refresh, in the foreground or background, finds the result.
    private func syncAlerts() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("reminder|") }
        guard alertsOn else {
            center.removePendingNotificationRequests(withIdentifiers: pending)
            return
        }
        let now = Date()
        var reminders: [String: (Game, Date)] = [:]
        var results: [String: (Draw, best: Int, lines: Int)] = [:]
        for pick in savedPicks where pick.drawDate != nil {
            guard let game = Game.named(pick.game) else { continue }
            switch status(of: pick, now: now) {
            case .upcoming(let when):
                reminders["reminder|\(pick.game)|\(pick.drawDate!)|\(pick.effectiveDrawTime!)"] = (game, when)
            case .compared(let draw, let matched):
                let key = draw.id + "|" + draw.sourceStatus
                let old = results[key]
                results[key] = (draw, max(old?.best ?? 0, matched.count), (old?.lines ?? 0) + 1)
            default: break
            }
        }

        center.removePendingNotificationRequests(withIdentifiers: pending.filter { reminders[$0] == nil })
        for (id, (game, when)) in reminders where !pending.contains(id) {
            let content = UNMutableNotificationContent()
            content.title = "\(game.name) draw is done"
            content.body = "Results for your saved ticket usually appear within the hour. Open Lotto Guide to check."
            let wait = max(60, when.addingTimeInterval(30 * 60).timeIntervalSince(now))
            try? await center.add(UNNotificationRequest(
                identifier: id, content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)))
        }

        for (key, (draw, best, lines)) in results where !notified.contains(key) {
            let content = UNMutableNotificationContent()
            content.title = "\(draw.name) result is in" + (draw.isPreliminary ? " (preliminary)" : "")
            content.body = "\(draw.drawDate) \(draw.timeLabel): \(draw.numbers.joined(separator: "-")). "
                + "Your best of \(lines) line\(lines == 1 ? "" : "s") has \(best) matching number\(best == 1 ? "" : "s"). "
                + "Official PCSO results prevail."
            try? await center.add(UNNotificationRequest(identifier: "result|" + key, content: content, trigger: nil))
            center.removePendingNotificationRequests(withIdentifiers: ["reminder|" + draw.id])
            notified.insert(key)
        }
        Self.store(Array(notified), Self.notifiedKey)
    }

    /// Asks iOS for a background refresh shortly after the next ticket draw. iOS chooses the actual time.
    func scheduleBackgroundRefresh() async {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.refreshTaskID)
        guard alertsOn else { return }
        let now = Date()
        let due = savedPicks.compactMap { pick -> Date? in
            switch status(of: pick, now: now) {
            case .upcoming(let when): when
            case .awaiting(let when): when ?? now
            case .compared(let draw, _) where draw.isPreliminary: now
            default: nil
            }
        }
        guard let next = due.min() else { return }
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskID)
        request.earliestBeginDate = max(next.addingTimeInterval(20 * 60), now.addingTimeInterval(15 * 60))
        try? await BGTaskScheduler.shared.submitTaskRequest(request)
    }

    // MARK: - Simulator

    func simulate(_ game: Game) {
        let ticket = game.luckyPick()
        let draw = game.luckyPick()
        simRuns.insert(SimRun(game: game.code, ticket: ticket, draw: draw,
                              matches: game.matchCount(pick: ticket, result: draw)), at: 0)
        simRuns = Array(simRuns.prefix(50))
        Self.store(simRuns, Self.simKey)
    }

    func clearSimulations() {
        simRuns = []
        Self.store(simRuns, Self.simKey)
    }

    private static func load<T: Decodable>(_ key: String) -> [T] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([T].self, from: data)) ?? []
    }

    private static func store<T: Encodable>(_ value: [T], _ key: String) {
        if let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data, forKey: key) }
    }
}
