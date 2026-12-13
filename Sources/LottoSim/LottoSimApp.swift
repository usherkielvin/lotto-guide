import LottoCore
import SwiftUI

/// Entry point: five tabs. No accounts and no money; only the results come from the network.
@main
struct LottoSimApp: App {
    @State private var model = AppModel()
    @AppStorage("appearance") private var appearance = "system"

    var body: some Scene {
        WindowGroup {
            MainTabs()
                .environment(model)
                .tint(Brand.accent)
                .preferredColorScheme(appearance == "light" ? .light : appearance == "dark" ? .dark : nil)
        }
        // Background check for ticket results; scheduled by AppModel.scheduleBackgroundRefresh.
        .backgroundTask(.appRefresh(AppModel.refreshTaskID)) { [model] in
            await model.refresh()
            await model.scheduleBackgroundRefresh()
        }
    }
}

struct MainTabs: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            Tab("Home", systemImage: "house.fill") { HomeView() }
            Tab("Draws", systemImage: "calendar") { DrawsView() }
            Tab("Lucky Pick", systemImage: "sparkles") { LuckyPickView() }
            Tab("Results", systemImage: "list.number") { ResultsView() }
            Tab("Saved", systemImage: "bookmark.fill") { SavedView() }
        }
        // Native tab bar: scroll views get its safe area automatically; it shrinks while reading long lists.
        .tabBarMinimizeBehavior(.onScrollDown)
        .task { await model.refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refresh() } }
            if phase == .background { Task { await model.scheduleBackgroundRefresh() } }
        }
    }
}
