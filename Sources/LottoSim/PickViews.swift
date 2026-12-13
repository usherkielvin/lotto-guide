import LottoCore
import SwiftUI

struct GamePicker: View {
    @Binding var game: Game

    var body: some View {
        Picker("Game", selection: $game) {
            ForEach(Game.all) { Text($0.name).tag($0) }
        }
        .pickerStyle(.menu)
    }
}

struct LuckyPickView: View {
    @Environment(AppModel.self) private var model
    @State private var game = Game.all[0]
    @State private var pick = Game.all[0].luckyPick()
    @State private var saved = false

    var body: some View {
        NavigationStack {
            Screen(title: "Lucky Pick") {
                Text("Random numbers for fun. Every combination is equally likely.")
                    .font(.subheadline).foregroundStyle(.secondary)
                GamePicker(game: $game)
                VStack(alignment: .leading, spacing: 10) {
                    Text(game.name).font(.headline)
                    BallRow(numbers: pick, style: .pick, size: 44)
                }
                .card()
                // Side by side when they fit, stacked at large text sizes.
                ViewThatFits(in: .horizontal) {
                    HStack { pickButtons }
                    VStack(alignment: .leading) { pickButtons }
                }
                if saved { NoticeView(text: "Saved to this phone.", tone: .success) }
                NavigationLink("Open the draw simulator") { SimulatorView() }
                DisclaimerFooter()
            }
            .onChange(of: game) { _, new in pick = new.luckyPick(); saved = false }
        }
    }

    @ViewBuilder private var pickButtons: some View {
        Button("Generate again") { pick = game.luckyPick(); saved = false }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        Button("Save") { model.savePick(game: game, numbers: pick); saved = true }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(saved)
    }
}

struct SavedView: View {
    @Environment(AppModel.self) private var model
    @State private var adding = false
    @State private var alertsDenied = false

    var body: some View {
        NavigationStack {
            List {
                if model.savedPicks.isEmpty {
                    ContentUnavailableView {
                        Label("Nothing saved yet", systemImage: "bookmark")
                    } description: {
                        Text("Add a ticket to see which numbers match when the result is published, or save a Lucky Pick.")
                    } actions: {
                        Button("Add a ticket") { adding = true }.buttonStyle(.borderedProminent)
                    }
                }
                Section {
                    Toggle("Result alerts", isOn: Binding(
                        get: { model.alertsOn },
                        set: { on in Task { if !(await model.setAlerts(on)) { alertsDenied = true } } }))
                } footer: {
                    Text("Alerts when a draw on your dated tickets is done and when its result is in. iOS decides when the app can check in the background, so a result alert can come late; opening the app always checks.")
                }
                // Grouped by game, in the app's game order.
                ForEach(Game.all) { game in
                    let picks = model.savedPicks.filter { $0.game == game.code }
                    if !picks.isEmpty {
                        Section("\(game.name) · \(picks.count)") {
                            ForEach(picks) { SavedPickRow(pick: $0, game: game) }
                                .onDelete { offsets in model.delete(Set(offsets.map { picks[$0].id })) }
                        }
                    }
                }
                Section {
                    DisclaimerFooter()
                } footer: {
                    Text("Stored only on this phone. Matching numbers are informational; this is not ticket validation or a prize claim.")
                }
            }
            .navigationTitle("Saved")
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar {
                Button { adding = true } label: { Label("Add ticket", systemImage: "plus") }
            }
            .refreshable { await model.refresh() }
            .sheet(isPresented: $adding) { AddTicketView() }
            .alert("Notifications are off", isPresented: $alertsDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Allow notifications for Lotto Guide in the Settings app to get result alerts.")
            }
        }
    }
}

/// One saved line: its balls (matched ones green) and where it stands against its draw.
struct SavedPickRow: View {
    @Environment(AppModel.self) private var model
    let pick: SavedPick
    let game: Game

    private static let when = Date.FormatStyle(date: .abbreviated, time: .shortened,
                                               locale: Locale(identifier: "en_PH"), timeZone: DrawSchedule.manila)

    var body: some View {
        let status = model.status(of: pick)
        VStack(alignment: .leading, spacing: 6) {
            switch status {
            case .compared(let draw, let matched):
                BallRow(numbers: pick.numbers, style: .pick, size: 32, matched: matched)
                Label("\(matched.count) of \(pick.numbers.count) match" + (pick.drawDate == nil ? " the latest draw" : ""),
                      systemImage: matched.isEmpty ? "circle" : "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(matched.isEmpty ? Color.secondary : Brand.win)
                HStack(spacing: 8) {
                    Text("\(draw.drawDate) \(draw.timeLabel)").font(.caption).foregroundStyle(.secondary)
                    BallRow(numbers: draw.numbers, size: 22)
                }
                if draw.isPreliminary {
                    Label("Preliminary result: not yet confirmed", systemImage: "clock.badge.exclamationmark")
                        .font(.caption).foregroundStyle(.orange)
                }
            case .upcoming(let when):
                BallRow(numbers: pick.numbers, style: .pick, size: 32)
                Label("Draw \(when.formatted(Self.when)) PHT", systemImage: "calendar")
                    .font(.caption).foregroundStyle(.secondary)
            case .awaiting:
                BallRow(numbers: pick.numbers, style: .pick, size: 32)
                Label("Draw done. Waiting for the result to be published.", systemImage: "hourglass")
                    .font(.caption).foregroundStyle(.orange)
            case .noResult:
                BallRow(numbers: pick.numbers, style: .pick, size: 32)
                Text("No result loaded for this game yet.").font(.caption).foregroundStyle(.secondary)
            }
            if pick.source == "scan" || pick.source == "manual" {
                Text(pick.source == "scan" ? "From a scanned ticket" : "Typed in")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

struct SimulatorView: View {
    @Environment(AppModel.self) private var model
    @State private var game = Game.all[0]

    var body: some View {
        List {
            Section {
                GamePicker(game: $game)
                Button("Simulate a draw") { model.simulate(game) }
                if !model.simRuns.isEmpty {
                    Button("Clear history", role: .destructive) { model.clearSimulations() }
                }
            } footer: {
                Text("Practice only: a random ticket against a random draw, kept on this phone. Nothing here is a real draw.")
            }
            Section("History") {
                if model.simRuns.isEmpty { Text("No simulated draws yet.").foregroundStyle(.secondary) }
                ForEach(model.simRuns) { run in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(Game.named(run.game)?.name ?? run.game) · \(run.matches) matching")
                            .font(.subheadline.bold())
                        Text("Ticket").font(.caption).foregroundStyle(.secondary)
                        BallRow(numbers: run.ticket, style: .pick, size: 30)
                        Text("Simulated draw").font(.caption).foregroundStyle(.secondary)
                        BallRow(numbers: run.draw, style: .official, size: 30)
                    }
                }
            }
        }
        .navigationTitle("Draw Simulator")
    }
}
