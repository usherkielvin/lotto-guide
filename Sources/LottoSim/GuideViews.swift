import LottoCore
import SwiftUI

/// "6D 4 0 7" style row of balls for numbers kept as text.
struct BallRow: View {
    let numbers: [String]
    var style: NumberBall.Style = .official
    var size: CGFloat = 36
    /// Positions to show as matched. Only pass real comparisons against a published draw.
    var matched: Set<Int> = []

    var body: some View {
        ViewThatFits(in: .horizontal) {
            line(numbers.indices)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(stride(from: 0, to: numbers.count, by: 3)), id: \.self) { start in
                    line(start..<min(start + 3, numbers.count))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Numbers " + numbers.joined(separator: ", ")
            + (matched.isEmpty ? "" : ". Matching: " + matched.sorted().map { numbers[$0] }.joined(separator: ", ")))
    }

    private func line(_ range: Range<Int>) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(range), id: \.self) { i in
                NumberBall(numbers[i], style: matched.contains(i) ? .matched : style, size: size)
            }
        }
        .fixedSize()
    }
}

/// Footer every screen shows: non-affiliation, no prediction claim, source attribution.
struct DisclaimerFooter: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Independent guide. Not affiliated with or endorsed by PCSO. It does not sell tickets or take bets. Every valid combination is equally likely, and Lucky Pick does not improve your odds. Official PCSO results always prevail. Play responsibly.")
                .foregroundStyle(.secondary)
            Link("Results by Lotto Tayo", destination: URL(string: "https://lottotayo.ph")!)
            NavigationLink("About and sources") { AboutView() }
        }
        .font(.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }
}

struct DrawResultCard: View {
    let draw: Draw
    var isFavorite = false
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if isFavorite {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(Brand.gold)
                }
                Text(draw.name).font(.headline)
                Spacer(minLength: 8)
                Text("\(draw.drawDate) · \(draw.timeLabel)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            BallRow(numbers: draw.numbers)
            if draw.jackpotPesos != nil || draw.winners != nil || draw.isPreliminary {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { metadataPills }
                    VStack(alignment: .leading, spacing: 6) { metadataPills }
                }
            }
            HStack(spacing: 16) {
                Button {
                    UIPasteboard.general.string = draw.shareText
                    copied = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        copied = false
                    }
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(copied ? Brand.win : .secondary)

                ShareLink(item: draw.shareText) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)

                Spacer()
            }
            .padding(.top, 2)
        }
        .card()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var metadataPills: some View {
        if let jackpot = draw.jackpotPesos {
            StatusPill(
                text: PesoText.whole(jackpot),
                foreground: .primary,
                background: Color(.tertiarySystemFill)
            )
        }
        if let winners = draw.winners {
            StatusPill(
                text: winners == 1 ? "1 winner" : "\(winners) winners",
                foreground: winners > 0 ? Brand.win : .secondary,
                background: winners > 0 ? Brand.win.opacity(0.12) : Color(.tertiarySystemFill)
            )
        }
        if draw.isPreliminary {
            StatusPill(
                text: "Preliminary",
                foreground: .orange,
                background: Color.orange.opacity(0.14)
            )
        }
    }
}

struct StaleBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.stale && !model.latest.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                NoticeView(text: APIError.unreachable.errorDescription ?? "", tone: .info)
                Button("Try again") { Task { await model.refresh() } }
                    .disabled(model.loading)
            }
        }
    }
}

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            Screen(title: "Lotto Guide") {
                StaleBanner()
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    let now = context.date
                    let todayGames = model.ordered(model.schedule.games(on: now))
                    let todayKey = model.schedule.dayString(now)
                    let todayResults = model.orderedDraws(model.latest.filter { $0.drawDate == todayKey })
                    let shownResults = todayResults.isEmpty ? Array(model.orderedDraws(model.latest).prefix(3)) : todayResults

                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(Self.todayHeader(now, timeZone: model.schedule.calendar.timeZone))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(todayGames.count) games today")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }

                        NextDrawHeroCard(todayGames: todayGames)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Today's draws")
                                .font(.title3.bold())
                            GroupedCard {
                                ForEach(Array(todayGames.enumerated()), id: \.element.code) { index, game in
                                    NavigationLink(value: game) {
                                        TodayDrawRow(
                                            game: game,
                                            nextToday: model.schedule.nextDrawToday(for: game, after: now),
                                            jackpot: model.latest(for: game)?.jackpotPesos,
                                            isFavorite: model.isFavorite(game)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    if index < todayGames.count - 1 {
                                        Divider().padding(.leading, 16)
                                    }
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text(todayResults.isEmpty ? "Latest results" : "Today's results")
                                .font(.title3.bold())
                            LatestState()
                            if !shownResults.isEmpty {
                                GroupedCard {
                                    ForEach(Array(shownResults.enumerated()), id: \.element.id) { index, draw in
                                        if let game = Game.named(draw.game) {
                                            NavigationLink(value: game) {
                                                CompactResultRow(draw: draw, isFavorite: model.isFavorite(game))
                                            }
                                            .buttonStyle(.plain)
                                        } else {
                                            CompactResultRow(draw: draw)
                                        }
                                        if index < shownResults.count - 1 {
                                            Divider().padding(.leading, 16)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                DisclaimerFooter()
            }
            .refreshable { await model.refresh() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .navigationDestination(for: Game.self) { game in
                GameDetailView(game: game)
            }
        }
    }

    private static func todayHeader(_ date: Date, timeZone: TimeZone) -> String {
        var format = Date.FormatStyle.dateTime.weekday(.wide).month(.abbreviated).day()
        format.locale = Locale(identifier: "en_PH")
        format.timeZone = timeZone
        return date.formatted(format) + " · PHT"
    }
}

/// Compact banner highlighting the next draw slot remaining today, with a live countdown.
private struct NextDrawHeroCard: View {
    @Environment(AppModel.self) private var model
    let todayGames: [Game]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let remaining = todayGames.compactMap { game in
                model.schedule.nextDrawToday(for: game, after: now).map { (game, $0) }
            }
            if let earliest = remaining.map(\.1).min() {
                let slotGames = remaining.filter { $0.1 == earliest }.map(\.0)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("Next draw today", systemImage: "clock.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        Text(Self.timeLabel(earliest, timeZone: model.schedule.calendar.timeZone))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    Text(CountdownText.format(earliest.timeIntervalSince(now)))
                        .font(.title2.bold())
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text(slotGames.map(\.name).joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(2)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Brand.heroGradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
                )
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.updatesFrequently)
            } else {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Brand.win)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("All draws for today are done")
                            .font(.subheadline.weight(.semibold))
                        Text("Next draws resume tomorrow at 2:00 PM PHT.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .card()
            }
        }
    }

    private static func timeLabel(_ date: Date, timeZone: TimeZone) -> String {
        var format = Date.FormatStyle.dateTime.hour().minute()
        format.locale = Locale(identifier: "en_PH")
        format.timeZone = timeZone
        return date.formatted(format) + " PHT"
    }
}

/// One game available today inside the grouped "Today's draws" card.
private struct TodayDrawRow: View {
    let game: Game
    let nextToday: Date?
    let jackpot: Int64?
    var isFavorite = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    if isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(Brand.gold)
                    }
                    Text(game.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                HStack(spacing: 6) {
                    Text(DrawSchedule.hoursLabel(game.hours))
                    if let jackpot {
                        Text("·")
                        Text(PesoText.compact(jackpot))
                            .foregroundStyle(.primary.opacity(0.75))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if let nextToday {
                StatusPill(text: Self.shortHour(nextToday))
            } else {
                StatusPill(text: "Done", foreground: .secondary, background: Color(.tertiarySystemFill))
            }
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private static func shortHour(_ date: Date) -> String {
        var format = Date.FormatStyle.dateTime.hour()
        format.locale = Locale(identifier: "en_PH")
        format.timeZone = DrawSchedule.manila
        return format.format(date)
    }
}

/// Compact result row used on Home so results stay scannable without repeating disclaimers.
private struct CompactResultRow: View {
    let draw: Draw
    var isFavorite = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                if isFavorite {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                        .foregroundStyle(Brand.gold)
                }
                Text(draw.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(draw.drawDate) · \(draw.timeLabel)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            BallRow(numbers: draw.numbers, size: 30)
            if draw.isPreliminary {
                Label("Preliminary", systemImage: "clock.badge.exclamationmark")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct DrawsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            Screen(title: "Draws") {
                Text("Normal schedule in Philippine Time. Holidays or advisories can change draws.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                TimelineView(.periodic(from: .now, by: 30)) { context in
                    let now = context.date
                    let todayCodes = Set(model.schedule.games(on: now).map(\.code))
                    let todayGames = model.ordered(Game.all.filter { todayCodes.contains($0.code) })
                    let otherGames = model.ordered(Game.all.filter { !todayCodes.contains($0.code) })

                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Drawing today").font(.title3.bold())
                            GroupedCard {
                                ForEach(Array(todayGames.enumerated()), id: \.element.code) { index, game in
                                    NavigationLink(value: game) {
                                        ScheduleRow(game: game, now: now, isToday: true, isFavorite: model.isFavorite(game))
                                    }
                                    .buttonStyle(.plain)
                                    if index < todayGames.count - 1 {
                                        Divider().padding(.leading, 16)
                                    }
                                }
                            }
                        }

                        if !otherGames.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Other days").font(.title3.bold())
                                GroupedCard {
                                    ForEach(Array(otherGames.enumerated()), id: \.element.code) { index, game in
                                        NavigationLink(value: game) {
                                            ScheduleRow(game: game, now: now, isToday: false, isFavorite: model.isFavorite(game))
                                        }
                                        .buttonStyle(.plain)
                                        if index < otherGames.count - 1 {
                                            Divider().padding(.leading, 16)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                DisclaimerFooter()
            }
            .navigationDestination(for: Game.self) { game in
                GameDetailView(game: game)
            }
        }
    }
}

private struct ScheduleRow: View {
    @Environment(AppModel.self) private var model
    let game: Game
    let now: Date
    let isToday: Bool
    var isFavorite = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    if isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(Brand.gold)
                    }
                    Text(game.name).font(.body.weight(.semibold)).foregroundStyle(.primary)
                }
                Text("\(DrawSchedule.daysLabel(game.days)) · \(DrawSchedule.hoursLabel(game.hours))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if let next = model.schedule.nextDraw(for: game, after: now) {
                StatusPill(
                    text: CountdownText.format(next.timeIntervalSince(now)),
                    foreground: isToday ? Brand.accent : .secondary,
                    background: isToday ? Brand.accent.opacity(0.12) : Color(.tertiarySystemFill)
                )
            }
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct ResultsView: View {
    @Environment(AppModel.self) private var model
    @State private var game = Game.all[0]
    @State private var history: [Draw] = []
    @State private var historyError: String?
    @State private var historyLoading = false

    var body: some View {
        NavigationStack {
            Screen(title: "Results") {
                StaleBanner()
                LatestState()
                if let updated = model.updatedAt {
                    Text("Updated " + updated.formatted(.dateTime.month().day().hour().minute()
                        .locale(Locale(identifier: "en_PH"))))
                        .font(.caption).foregroundStyle(.secondary)
                }
                ForEach(model.orderedDraws(model.latest)) { draw in
                    if let targetGame = Game.named(draw.game) {
                        NavigationLink(value: targetGame) {
                            DrawResultCard(draw: draw, isFavorite: model.isFavorite(targetGame))
                        }
                        .buttonStyle(.plain)
                    } else {
                        DrawResultCard(draw: draw)
                    }
                }

                HStack(alignment: .firstTextBaseline) {
                    Text("History").font(.title3.bold())
                    Spacer()
                    GamePicker(game: $game)
                }
                .padding(.top, 8)
                if let historyError {
                    NoticeView(text: historyError)
                    Button("Try again") { Task { await loadHistory() } }
                } else if historyLoading && history.isEmpty {
                    ProgressView().frame(maxWidth: .infinity)
                } else if history.isEmpty {
                    Text("No past draws for this game yet.").foregroundStyle(.secondary)
                }
                if !history.isEmpty {
                    GroupedCard {
                        ForEach(Array(history.enumerated()), id: \.element.id) { index, draw in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("\(draw.drawDate) · \(draw.timeLabel) PHT")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    if draw.isPreliminary {
                                        StatusPill(text: "Preliminary", foreground: .orange, background: Color.orange.opacity(0.14))
                                    }
                                }
                                BallRow(numbers: draw.numbers, size: 30)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            if index < history.count - 1 {
                                Divider().padding(.leading, 16)
                            }
                        }
                    }
                }
                DisclaimerFooter()
            }
            .refreshable { await model.refresh() }
            .task(id: game) { await loadHistory() }
            .navigationDestination(for: Game.self) { detailGame in
                GameDetailView(game: detailGame)
            }
        }
    }

    private func loadHistory() async {
        historyLoading = true
        defer { historyLoading = false }
        if history.first?.game != game.code { history = [] }
        do {
            history = try await model.draws(game: game.code, limit: 30)
            historyError = nil
        } catch is CancellationError {
            return
        } catch {
            historyError = errorText(error)
        }
    }
}

/// What to show in place of the latest results when there are none on the phone yet.
struct LatestState: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.latest.isEmpty {
            if model.loading {
                ProgressView("Loading results").frame(maxWidth: .infinity).padding(.vertical, 24)
            } else if model.stale {
                ErrorRetryView(message: "Cannot reach the results server. Check your connection and try again.") { await model.refresh() }
            } else {
                EmptyStateView(title: "No results yet", systemImage: "list.number",
                               message: "Pull down to refresh once you are online.")
            }
        }
    }
}

/// Dedicated per-game hub: next draw countdown, latest result, quick Lucky Pick, and 30-draw history.
struct GameDetailView: View {
    @Environment(AppModel.self) private var model
    let game: Game
    @State private var quickPick: [String]
    @State private var savedQuickPick = false
    @State private var history: [Draw] = []
    @State private var historyError: String?
    @State private var historyLoading = false

    init(game: Game) {
        self.game = game
        _quickPick = State(initialValue: game.luckyPick())
    }

    var body: some View {
        Screen(title: game.name) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let now = context.date
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Next draw", systemImage: "clock.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        Text("\(DrawSchedule.daysLabel(game.days)) · \(DrawSchedule.hoursLabel(game.hours))")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    if let next = model.schedule.nextDraw(for: game, after: now) {
                        Text(CountdownText.format(next.timeIntervalSince(now)))
                            .font(.title2.bold())
                            .monospacedDigit()
                            .foregroundStyle(.white)
                        Text(Self.nextDateText(next, timeZone: model.schedule.calendar.timeZone))
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Brand.heroGradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
                )
            }

            if let latest = model.latest(for: game) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Latest result").font(.title3.bold())
                    DrawResultCard(draw: latest, isFavorite: model.isFavorite(game))
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Quick Lucky Pick").font(.title3.bold())
                VStack(alignment: .leading, spacing: 12) {
                    BallRow(numbers: quickPick, style: .pick, size: 38)
                    HStack(spacing: 10) {
                        Button {
                            quickPick = game.luckyPick()
                            savedQuickPick = false
                        } label: {
                            Label("New pick", systemImage: "sparkles")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            model.savePick(game: game, numbers: quickPick)
                            savedQuickPick = true
                        } label: {
                            Label(savedQuickPick ? "Saved" : "Save", systemImage: savedQuickPick ? "checkmark" : "bookmark")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(savedQuickPick)
                    }
                }
                .card()
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Recent draws").font(.title3.bold())
                if let historyError {
                    NoticeView(text: historyError)
                    Button("Try again") { Task { await loadHistory() } }
                } else if historyLoading && history.isEmpty {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, 12)
                } else if history.isEmpty {
                    Text("No past draws loaded yet.").foregroundStyle(.secondary)
                } else {
                    GroupedCard {
                        ForEach(Array(history.enumerated()), id: \.element.id) { index, draw in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("\(draw.drawDate) · \(draw.timeLabel) PHT")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    if let jackpot = draw.jackpotPesos {
                                        Text(PesoText.compact(jackpot))
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                    }
                                    if draw.isPreliminary {
                                        StatusPill(text: "Preliminary", foreground: .orange, background: Color.orange.opacity(0.14))
                                    }
                                }
                                BallRow(numbers: draw.numbers, size: 30)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            if index < history.count - 1 {
                                Divider().padding(.leading, 16)
                            }
                        }
                    }
                }
            }

            DisclaimerFooter()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    model.toggleFavorite(game)
                } label: {
                    Image(systemName: model.isFavorite(game) ? "star.fill" : "star")
                        .foregroundStyle(model.isFavorite(game) ? Brand.gold : Brand.accent)
                }
                .accessibilityLabel(model.isFavorite(game) ? "Remove from favorites" : "Add to favorites")
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: quickPick)
        .sensoryFeedback(.success, trigger: savedQuickPick)
        .task(id: game) { await loadHistory() }
    }

    private func loadHistory() async {
        historyLoading = true
        defer { historyLoading = false }
        do {
            history = try await model.draws(game: game.code, limit: 30)
            historyError = nil
        } catch is CancellationError {
            return
        } catch {
            historyError = errorText(error)
        }
    }

    private static func nextDateText(_ date: Date, timeZone: TimeZone) -> String {
        var format = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute()
        format.locale = Locale(identifier: "en_PH")
        format.timeZone = timeZone
        return date.formatted(format) + " PHT"
    }
}

struct AboutView: View {
    var body: some View {
        List {
            Section {
                Text("Lotto Guide is an independent companion app. It is not affiliated with or endorsed by PCSO and does not sell tickets, take bets or predict winning numbers. Results come from a third-party near-live feed and may be delayed or preliminary; the official PCSO results always control. Draw times are normal schedules in Philippine Time and may change.")
            }
            Section("Sources") {
                Link("Results by Lotto Tayo", destination: URL(string: "https://lottotayo.ph")!)
                Link("Official PCSO results", destination: URL(string: "https://www.pcso.gov.ph/searchlottoresult.aspx")!)
            }
            Section("Privacy") {
                Text("Your Lucky Picks, saved picks and simulator history stay on this phone. The app only downloads public results.")
            }
        }
        .navigationTitle("About")
    }
}
