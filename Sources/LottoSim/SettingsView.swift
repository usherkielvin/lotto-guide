import LottoCore
import SwiftUI

/// App preferences: theme appearance, favorite games, alerts, local backup export, and disclosures.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance = "system"
    @State private var alertsDenied = false
    @State private var copiedBackup = false

    var body: some View {
        NavigationStack {
            List {
                Section("Appearance") {
                    Picker("Theme", selection: $appearance) {
                        Text("System").tag("system")
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    ForEach(Game.all) { game in
                        Button {
                            model.toggleFavorite(game)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(game.name).foregroundStyle(.primary)
                                    Text("\(DrawSchedule.daysLabel(game.days)) · \(DrawSchedule.hoursLabel(game.hours))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: model.isFavorite(game) ? "star.fill" : "star")
                                    .foregroundStyle(model.isFavorite(game) ? Brand.gold : .secondary)
                            }
                        }
                    }
                } header: {
                    Text("Favorite Games")
                } footer: {
                    Text("Pinned games appear first on Home, Draws, and Results.")
                }

                Section {
                    Toggle("Result alerts", isOn: Binding(
                        get: { model.alertsOn },
                        set: { on in Task { if !(await model.setAlerts(on)) { alertsDenied = true } } }
                    ))
                } header: {
                    Text("Notifications")
                } footer: {
                    Text("Local reminders and result checks for your dated tickets. No server or account is used.")
                }

                Section {
                    if model.savedPicks.isEmpty {
                        Text("No saved picks to export yet.")
                            .foregroundStyle(.secondary)
                    } else {
                        let json = model.exportSavedPicksJSON()
                        ShareLink(item: json, subject: Text("Lotto Guide Saved Picks")) {
                            Label("Export saved picks (\(model.savedPicks.count))", systemImage: "square.and.arrow.up")
                        }
                        Button {
                            UIPasteboard.general.string = json
                            copiedBackup = true
                        } label: {
                            Label(copiedBackup ? "Copied JSON backup" : "Copy JSON backup",
                                  systemImage: copiedBackup ? "checkmark" : "doc.on.doc")
                        }
                    }
                } header: {
                    Text("Backup")
                } footer: {
                    Text("Everything is stored only on this phone. Export a JSON copy before switching devices.")
                }

                Section {
                    NavigationLink("About and sources") { AboutView() }
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Notifications are off", isPresented: $alertsDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Allow notifications for Lotto Guide in the Settings app to get result alerts.")
            }
        }
    }
}
