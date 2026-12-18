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
    @State private var lockedValues: Set<String> = []
    @State private var lockedSlots: Set<Int> = []
    @State private var saveForNextDraw = false
    @State private var saved = false
    @State private var copied = false

    private var hasLocks: Bool { game.ordered ? !lockedSlots.isEmpty : !lockedValues.isEmpty }

    var body: some View {
        NavigationStack {
            Screen(title: "Lucky Pick") {
                Text("Random numbers for fun. Every combination is equally likely.")
                    .font(.subheadline).foregroundStyle(.secondary)
                HStack {
                    GamePicker(game: $game)
                    Spacer()
                    StatusPill(
                        text: "\(game.count) numbers · \(game.min)–\(game.max)",
                        foreground: .secondary,
                        background: Color(.tertiarySystemFill)
                    )
                }
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(game.name).font(.headline)
                        Spacer()
                        Text(DrawSchedule.daysLabel(game.days))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 8) {
                        ForEach(Array(pick.enumerated()), id: \.offset) { index, value in
                            let isLocked = game.ordered ? lockedSlots.contains(index) : lockedValues.contains(value)
                            Button {
                                toggleLock(index: index, value: value)
                            } label: {
                                NumberBall(value, style: .pick, size: 42)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(isLocked ? Brand.accent : .clear, lineWidth: 2.5)
                                    )
                                    .overlay(alignment: .topTrailing) {
                                        if isLocked {
                                            Image(systemName: "lock.fill")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(.white)
                                                .padding(3)
                                                .background(Brand.accent, in: Circle())
                                                .offset(x: 3, y: -3)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(value), \(isLocked ? "locked" : "unlocked")")
                            .accessibilityHint("Double tap to \(isLocked ? "unlock" : "lock") this number")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack {
                        Text(hasLocks ? "Locked numbers stay fixed on regenerate." : "Tap any ball to lock it.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if hasLocks {
                            Button("Clear locks") {
                                lockedValues.removeAll()
                                lockedSlots.removeAll()
                            }
                            .font(.caption.weight(.semibold))
                        }
                    }

                    Divider()

                    HStack(spacing: 16) {
                        let shareText = game.formatPickText(pick)
                        Button {
                            UIPasteboard.general.string = shareText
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

                        ShareLink(item: shareText) {
                            Label("Share", systemImage: "square.and.arrow.up")
                                .font(.caption.weight(.medium))
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)

                        Spacer()
                    }
                }
                .card()

                Toggle(isOn: $saveForNextDraw) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Track for next draw")
                            .font(.subheadline.weight(.medium))
                        if let next = model.schedule.nextDraw(for: game, after: .now) {
                            Text(next.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute()
                                .locale(Locale(identifier: "en_PH"))) + " PHT")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .card()

                // Side by side when they fit, stacked at large text sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { pickButtons }
                    VStack(alignment: .leading, spacing: 10) { pickButtons }
                }
                if saved { NoticeView(text: saveForNextDraw ? "Saved for the next draw." : "Saved to this phone.", tone: .success) }
                NavigationLink {
                    SimulatorView()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "die.face.5.fill")
                            .font(.title3)
                            .foregroundStyle(Brand.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Draw Simulator")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("Test random tickets against simulated draws")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .card()
                }
                .buttonStyle(.plain)
                DisclaimerFooter()
            }
            .sensoryFeedback(.impact(weight: .light), trigger: pick)
            .sensoryFeedback(.success, trigger: saved)
            .onChange(of: game) { _, new in
                lockedValues.removeAll()
                lockedSlots.removeAll()
                pick = new.luckyPick()
                saved = false
            }
        }
    }

    private func toggleLock(index: Int, value: String) {
        if game.ordered {
            if lockedSlots.contains(index) {
                lockedSlots.remove(index)
            } else if lockedSlots.count < game.count - 1 {
                lockedSlots.insert(index)
            }
        } else {
            if lockedValues.contains(value) {
                lockedValues.remove(value)
            } else if lockedValues.count < game.count - 1 {
                lockedValues.insert(value)
            }
        }
    }

    private func regenerate() {
        var lockedMap: [Int: String] = [:]
        if game.ordered {
            for idx in lockedSlots where idx < pick.count {
                lockedMap[idx] = pick[idx]
            }
        } else {
            for (idx, val) in pick.enumerated() where lockedValues.contains(val) {
                lockedMap[idx] = val
            }
        }
        pick = lockedMap.isEmpty ? game.luckyPick() : game.luckyPick(locked: lockedMap)
        saved = false
    }

    @ViewBuilder private var pickButtons: some View {
        Button {
            regenerate()
        } label: {
            Label("Generate again", systemImage: "sparkles")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)

        Button {
            if saveForNextDraw, let next = model.schedule.nextDraw(for: game, after: .now) {
                let day = model.schedule.dayString(next)
                let hour = model.schedule.calendar.component(.hour, from: next)
                let time = game.hours.count > 1 ? DrawSchedule.timeString(hour: hour) : nil
                model.savePick(game: game, numbers: pick, drawDate: day, drawTime: time)
            } else {
                model.savePick(game: game, numbers: pick)
            }
            saved = true
        } label: {
            Label(saved ? "Saved" : "Save", systemImage: saved ? "checkmark" : "bookmark")
                .frame(maxWidth: .infinity)
        }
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
                // Grouped by game (favorites first), with multi-line tickets combined.
                ForEach(model.ordered(Game.all)) { game in
                    let picks = model.savedPicks.filter { $0.game == game.code }
                    if !picks.isEmpty {
                        let groups = SavedPick.groupedByTicket(picks)
                        Section("\(game.name) · \(picks.count)") {
                            ForEach(groups) { group in
                                if group.picks.count > 1 {
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack {
                                            Label("\(group.picks.count)-line ticket", systemImage: "ticket")
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(Brand.accent)
                                            if let day = group.drawDate {
                                                Text("· \(day)")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            if group.source == "scan" || group.source == "manual" {
                                                StatusPill(
                                                    text: group.source == "scan" ? "Scanned" : "Typed",
                                                    foreground: .secondary,
                                                    background: Color(.tertiarySystemFill)
                                                )
                                            }
                                        }
                                        ForEach(Array(group.picks.enumerated()), id: \.element.id) { idx, pick in
                                            SavedPickRow(pick: pick, game: game, showSource: false)
                                            if idx < group.picks.count - 1 {
                                                Divider()
                                            }
                                        }
                                    }
                                    .padding(.vertical, 4)
                                } else if let single = group.picks.first {
                                    SavedPickRow(pick: single, game: game)
                                }
                            }
                            .onDelete { offsets in
                                let ids = Set(offsets.flatMap { groups[$0].picks.map(\.id) })
                                model.delete(ids)
                            }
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
    var showSource = true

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
                    StatusPill(text: "Preliminary", foreground: .orange, background: Color.orange.opacity(0.14))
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
            if showSource && (pick.source == "scan" || pick.source == "manual") {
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
                    let runGame = Game.named(run.game)
                    let matched = runGame?.matchedIndices(pick: run.ticket, result: run.draw) ?? []
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(runGame?.name ?? run.game)
                                .font(.subheadline.bold())
                            Spacer()
                            StatusPill(
                                text: "\(run.matches) matching",
                                foreground: run.matches > 0 ? Brand.win : .secondary,
                                background: run.matches > 0 ? Brand.win.opacity(0.12) : Color(.tertiarySystemFill)
                            )
                        }
                        Text("Ticket").font(.caption).foregroundStyle(.secondary)
                        BallRow(numbers: run.ticket, style: .pick, size: 30, matched: matched)
                        Text("Simulated draw").font(.caption).foregroundStyle(.secondary)
                        BallRow(numbers: run.draw, style: .official, size: 30)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Draw Simulator")
        .sensoryFeedback(.impact(weight: .light), trigger: model.simRuns.count)
    }
}
