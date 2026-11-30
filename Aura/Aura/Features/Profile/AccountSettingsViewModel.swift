import Foundation
import Observation

/// Account settings: data management, server address and account deletion.
@MainActor
@Observable
final class AccountSettingsViewModel {
    var showsEditData = false
    var showsExport = false
    var showsDeleteAccount = false
    var confirmClearHistory = false
    var confirmResetPreferences = false

    private(set) var episodeCount = 0
    private(set) var checkInCount = 0

    let serverSettings: ServerSettingsViewModel
    @ObservationIgnored let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        self.serverSettings = ServerSettingsViewModel(session: dependencies.session, api: dependencies.api)
    }

    func load() {
        episodeCount = dependencies.store.episodes().count
        checkInCount = dependencies.store.checkIns().count
    }

    var historyDetail: String { "\(episodeCount) episodes, \(checkInCount) check-ins" }

    /// Deletes everything here and queues the deletions for the server.
    func clearHistory() {
        dependencies.store.clearHistory()
        dependencies.sync.requestSync()
        load()
    }

    func resetPreferences() {
        guard let profile = dependencies.store.profile() else { return }
        profile.checkInReminderEnabled = true
        profile.highRiskAlertsEnabled = true
        profile.healthSyncEnabled = false
        dependencies.store.save()
    }
}
