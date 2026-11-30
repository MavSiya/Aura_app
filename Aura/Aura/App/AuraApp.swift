import SwiftData
import SwiftUI

@main
struct AuraApp: App {
    private let container: ModelContainer
    @State private var dependencies: AppDependencies
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let container = Self.makeContainer()
        self.container = container
        _dependencies = State(initialValue: AppDependencies(container: container))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(dependencies)
                .environment(dependencies.appState)
                .tint(Theme.Palette.brand)
                .task { dependencies.start() }
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { dependencies.sync.requestSync() }
        }
    }

    /// The local cache. It has its own file name so the old, pre-sync
    /// schema never has to be migrated — the server holds the real data.
    private static func makeContainer() -> ModelContainer {
        let schema = Schema([
            UserProfile.self, DailyCheckIn.self, MigraineEpisode.self, MedicationDose.self,
            CustomTrigger.self, ForecastSnapshot.self, PendingDeletion.self
        ])
        let url = URL.applicationSupportDirectory.appending(path: "aura-cache-v2.store")
        do {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        } catch {
            // A cache can always be rebuilt from the server: drop it and retry.
            try? FileManager.default.removeItem(at: url)
            do {
                return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            } catch {
                fatalError("Unable to create the model container: \(error)")
            }
        }
    }
}
