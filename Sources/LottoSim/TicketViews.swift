import LottoCore
import PhotosUI
import SwiftUI
import Vision
import VisionKit

/// A ticket being checked before it is saved. Lines stay as editable text until save.
struct TicketDraft: Hashable, Identifiable {
    struct Line: Hashable, Identifiable {
        var id = UUID()
        var text: String
    }

    var id = UUID()
    var game: String
    /// Any moment on the draw day; only its Philippine calendar day is used.
    var day: Date
    var hour: Int
    var lines: [Line]
    var source: String
    /// What text recognition read, shown so the user can see why a line was or was not found.
    var recognizedText = ""

    static func blank(schedule: DrawSchedule) -> TicketDraft {
        let game = Game.all[0]
        return TicketDraft(game: game.code, day: schedule.nextDraw(for: game, after: .now) ?? .now,
                           hour: game.hours.max()!, lines: [Line(text: "")], source: "manual")
    }

    static func scanned(_ text: String, schedule: DrawSchedule) -> TicketDraft {
        let ticket = TicketParser.parse(text)
        let game = ticket.game ?? Game.all[0]
        let day = ticket.drawDate.flatMap { schedule.date(day: $0, time: "12:00") }
            ?? schedule.nextDraw(for: game, after: .now) ?? .now
        let lines = ticket.lines.map { Line(text: $0.joined(separator: " ")) }
        return TicketDraft(game: game.code, day: day, hour: game.hours.max()!,
                           lines: lines.isEmpty ? [Line(text: "")] : lines, source: "scan", recognizedText: text)
    }
}

/// Add a ticket: camera, photo, or typing. Recognition runs on the phone; images are not kept or uploaded.
struct AddTicketView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var photo: PhotosPickerItem?
    @State private var showCamera = false
    @State private var draft: TicketDraft?
    @State private var reading = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if DataScannerViewController.isSupported {
                        Button { showCamera = true } label: {
                            TicketOptionRow(
                                title: "Scan with camera",
                                subtitle: "Live viewfinder with on-device text highlight",
                                systemImage: "camera.viewfinder"
                            )
                        }
                        .tint(.primary)
                    }
                    PhotosPicker(selection: $photo, matching: .images) {
                        TicketOptionRow(
                            title: "Choose a photo or screenshot",
                            subtitle: "Read printed numbers from your library",
                            systemImage: "photo"
                        )
                    }
                    .tint(.primary)
                    Button { draft = .blank(schedule: model.schedule) } label: {
                        TicketOptionRow(
                            title: "Type it in",
                            subtitle: "Enter the game, draw date, and numbers manually",
                            systemImage: "keyboard"
                        )
                    }
                    .tint(.primary)
                } footer: {
                    Text("The ticket is read on this phone. The picture is not saved or uploaded. You check every number before saving. This does not validate a real ticket.")
                }
                if reading {
                    ProgressView("Reading ticket").frame(maxWidth: .infinity)
                }
                if let error {
                    NoticeView(text: error)
                }
            }
            .navigationTitle("Add ticket")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                Task {
                    let data = try? await item.loadTransferable(type: Data.self)
                    await read(data.flatMap(UIImage.init(data:)))
                    photo = nil
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraScanView { image in
                    showCamera = false
                    Task { await read(image) }
                }
            }
            .navigationDestination(item: $draft) { draft in
                TicketReviewView(draft: draft) { dismiss() }
            }
        }
    }

    private func read(_ image: UIImage?) async {
        guard let image = image.flatMap(TextReader.upright) else {
            error = "Could not open that picture."
            return
        }
        reading = true
        defer { reading = false }
        do {
            let text = try await TextReader.text(in: image)
            error = nil
            draft = .scanned(text, schedule: model.schedule)
        } catch {
            self.error = "Could not read text in that picture. Try a sharper photo, or type the numbers in."
        }
    }
}

/// Check and fix what was read, then save. Saving is only possible when every line is valid for the game.
struct TicketReviewView: View {
    @Environment(AppModel.self) private var model
    @State var draft: TicketDraft
    @State private var pickingLineID: UUID?
    let done: () -> Void

    private var game: Game { Game.named(draft.game) ?? Game.all[0] }
    private var parsed: [[String]?] { draft.lines.map { line in TicketParser.numbers(in: line.text, game: game) } }
    private var filled: [TicketDraft.Line] { draft.lines.filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty } }

    var body: some View {
        Form {
            Section {
                Picker("Game", selection: $draft.game) {
                    ForEach(Game.all) { Text($0.name).tag($0.code) }
                }
                DatePicker("Draw date", selection: $draft.day, displayedComponents: .date)
                    .environment(\.timeZone, DrawSchedule.manila)
                if game.hours.count > 1 {
                    Picker("Draw time", selection: $draft.hour) {
                        ForEach(game.hours, id: \.self) { Text(DrawSchedule.hoursLabel([$0])).tag($0) }
                    }
                }
                if !game.days.contains(model.schedule.isoWeekday(draft.day)) {
                    Label("\(game.name) does not normally draw on this day.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            } footer: {
                Text("Check the game, date and every number against your ticket. Text recognition can misread digits.")
            }

            Section {
                ForEach($draft.lines) { $line in
                    let numbers = TicketParser.numbers(in: line.text, game: game)
                    let empty = line.text.trimmingCharacters(in: .whitespaces).isEmpty
                    HStack {
                        TextField(game.ordered && game.max == 9 ? "e.g. 4 0 7" : "e.g. 04 12 23 31 40 51", text: $line.text)
                            .keyboardType(.numbersAndPunctuation)
                            .monospacedDigit()
                        if !empty {
                            Image(systemName: numbers == nil ? "xmark.circle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(numbers == nil ? Brand.loss : Brand.win)
                                .accessibilityLabel(numbers == nil ? "Not valid for \(game.name)" : "Valid")
                        }
                        Button {
                            pickingLineID = line.id
                        } label: {
                            Image(systemName: "circle.grid.3x3.fill")
                                .foregroundStyle(Brand.accent)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Pick numbers visually")
                    }
                }
                .onDelete { draft.lines.remove(atOffsets: $0) }
                Button("Add line") { draft.lines.append(.init(text: "")) }
            } header: {
                Text("Lines")
            } footer: {
                Text("\(game.name): \(game.count) numbers from \(game.min) to \(game.max)"
                     + (game.ordered ? ", in order, repeats allowed." : ", all different."))
            }

            if !draft.recognizedText.isEmpty {
                Section {
                    DisclosureGroup("Text found on the ticket") {
                        Text(draft.recognizedText).font(.caption.monospaced()).textSelection(.enabled)
                    }
                }
            }

            Section {
                Button("Save \(filled.count) line\(filled.count == 1 ? "" : "s")", action: save)
                    .disabled(!canSave)
            }
        }
        .navigationTitle(draft.source == "scan" ? "Check ticket" : "Enter ticket")
        .onChange(of: draft.game) { _, _ in
            if !game.hours.contains(draft.hour) { draft.hour = game.hours.max()! }
        }
        .sheet(isPresented: Binding(
            get: { pickingLineID != nil },
            set: { if !$0 { pickingLineID = nil } }
        )) {
            if let lineID = pickingLineID,
               let index = draft.lines.firstIndex(where: { $0.id == lineID }) {
                let existing = TicketParser.numbers(in: draft.lines[index].text, game: game) ?? []
                BallPickerSheet(game: game, initial: existing) { chosen in
                    draft.lines[index].text = chosen.joined(separator: " ")
                    pickingLineID = nil
                }
            }
        }
    }

    private var canSave: Bool {
        !filled.isEmpty && zip(draft.lines, parsed).allSatisfy { line, numbers in
            numbers != nil || line.text.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    private func save() {
        model.saveTicket(game: game, day: model.schedule.dayString(draft.day),
                         time: game.hours.count > 1 ? DrawSchedule.timeString(hour: draft.hour) : nil,
                         lines: parsed.compactMap { $0 }, source: draft.source)
        done()
    }
}

/// On-device text recognition (Vision), returned as one printed row per line.
enum TextReader {
    /// The photo redrawn upright, so Vision reads rotated camera photos the right way up.
    static func upright(_ image: UIImage) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in image.draw(at: .zero) }.cgImage
    }

    static func text(in image: CGImage) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = false // keep digits as printed
                do {
                    try VNImageRequestHandler(cgImage: image).perform([request])
                    continuation.resume(returning: rows(request.results ?? []))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// Vision returns separate pieces of text; join pieces at the same height into one row, top to bottom.
    private static func rows(_ observations: [VNRecognizedTextObservation]) -> String {
        let pieces = observations
            .compactMap { o in o.topCandidates(1).first.map { (box: o.boundingBox, text: $0.string) } }
            .sorted { $0.box.midY > $1.box.midY } // Vision's origin is bottom left
        var rows: [[(box: CGRect, text: String)]] = []
        for piece in pieces {
            if let first = rows.last?.first, abs(first.box.midY - piece.box.midY) < first.box.height / 2 {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        return rows.map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: " ") }
            .joined(separator: "\n")
    }
}

/// Live camera with text highlighting; the shutter captures a still that goes through the same reader.
struct CameraScanView: View {
    let onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var holder = ScannerHolder()
    @State private var failed = false

    var body: some View {
        ScannerRepresentable(holder: holder)
            .ignoresSafeArea()
            .task { try? holder.scanner?.startScanning() }
            .overlay(alignment: .bottom) {
                VStack(spacing: 12) {
                    Text(failed ? "Could not take the picture. Try again." : "Fit the whole ticket in view, then tap the shutter.")
                        .font(.subheadline)
                        .padding(10)
                        .background(.regularMaterial, in: Capsule())
                    HStack {
                        Button("Cancel") { dismiss() }
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(.regularMaterial, in: Capsule())
                        Spacer()
                        Button {
                            Task {
                                if let image = try? await holder.scanner?.capturePhoto() {
                                    onImage(image)
                                } else {
                                    failed = true
                                }
                            }
                        } label: {
                            Image(systemName: "circle.inset.filled")
                                .font(.system(size: 64))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
                        }
                        .accessibilityLabel("Capture ticket")
                        Spacer()
                        Color.clear.frame(width: 80, height: 1)
                    }
                }
                .padding()
            }
    }
}

/// Visual tap-to-pick number grid for entering a ticket line without typing typos.
struct BallPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let game: Game
    let onDone: ([String]) -> Void

    @State private var poolSelection: Set<Int>
    @State private var orderedSelection: [Int]

    init(game: Game, initial: [String], onDone: @escaping ([String]) -> Void) {
        self.game = game
        self.onDone = onDone
        let parsed = initial.compactMap { Int($0) }.filter { (game.min...game.max).contains($0) }
        _poolSelection = State(initialValue: Set(parsed.prefix(game.count)))
        _orderedSelection = State(initialValue: Array(parsed.prefix(game.count)))
    }

    private var selectedFormatted: [String] {
        if game.ordered {
            return orderedSelection.map(game.format)
        }
        return poolSelection.sorted().map(game.format)
    }

    private var isComplete: Bool {
        game.ordered ? orderedSelection.count == game.count : poolSelection.count == game.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(game.name).font(.headline)
                            Spacer()
                            StatusPill(
                                text: "\(selectedFormatted.count) of \(game.count)",
                                foreground: isComplete ? Brand.win : Brand.accent,
                                background: (isComplete ? Brand.win : Brand.accent).opacity(0.12)
                            )
                        }
                        HStack(spacing: 8) {
                            ForEach(0..<game.count, id: \.self) { idx in
                                let value = idx < selectedFormatted.count ? selectedFormatted[idx] : nil
                                NumberBall(value, style: .pick, size: 40)
                            }
                        }
                    }
                    .card()

                    let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: game.max <= 9 ? 5 : 6)
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(game.min...game.max, id: \.self) { number in
                            let selected = !game.ordered && poolSelection.contains(number)
                            Button {
                                tap(number)
                            } label: {
                                Text(game.format(number))
                                    .font(.body.weight(.semibold))
                                    .monospacedDigit()
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .foregroundStyle(selected ? .black : .primary)
                                    .background(
                                        selected ? Brand.gold : Color(.secondarySystemGroupedBackground),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(selected ? Brand.accent : Color.primary.opacity(0.08), lineWidth: selected ? 1.5 : 0.5)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 12) {
                        if game.ordered {
                            Button {
                                if !orderedSelection.isEmpty { orderedSelection.removeLast() }
                            } label: {
                                Label("Backspace", systemImage: "delete.left")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .disabled(orderedSelection.isEmpty)
                        }
                        Button(role: .destructive) {
                            poolSelection.removeAll()
                            orderedSelection.removeAll()
                        } label: {
                            Label("Clear", systemImage: "xmark.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(selectedFormatted.isEmpty)
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Pick numbers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDone(selectedFormatted) }
                        .disabled(!isComplete)
                }
            }
        }
    }

    private func tap(_ number: Int) {
        if game.ordered {
            guard orderedSelection.count < game.count else { return }
            orderedSelection.append(number)
        } else {
            if poolSelection.contains(number) {
                poolSelection.remove(number)
            } else if poolSelection.count < game.count {
                poolSelection.insert(number)
            }
        }
    }
}

private struct TicketOptionRow: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(Brand.accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium))
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

@MainActor
final class ScannerHolder {
    var scanner: DataScannerViewController?
}

struct ScannerRepresentable: UIViewControllerRepresentable {
    let holder: ScannerHolder

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.text()], qualityLevel: .accurate,
                                                isHighlightingEnabled: true)
        holder.scanner = scanner
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}
}
