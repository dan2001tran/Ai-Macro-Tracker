import SwiftUI

@main
struct MacroTrackerApp: App {
    @State private var settings = Settings()
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(Theme.accent)
                .environment(settings)
                .environment(model)
        }
    }
}

struct RootView: View {
    @Environment(Settings.self) private var settings
    @Environment(AppModel.self) private var model

    var body: some View {
        if settings.isConfigured {
            TabView {
                Tab("Today", systemImage: "fork.knife") { TodayView() }
                Tab("History", systemImage: "calendar") { HistoryView() }
                Tab("Foods", systemImage: "list.bullet.rectangle") { FoodsView() }
                Tab("Settings", systemImage: "gearshape") { SettingsView() }
            }
            .task(id: settings.serverURL + settings.token) {
                model.api = API.fromSettings(settings)
                await model.load()
            }
        } else {
            NavigationStack { SetupView() }
        }
    }
}
