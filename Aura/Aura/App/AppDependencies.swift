import Foundation
import Observation
import SwiftData

/// Creates every service once and hands them to the ViewModels.
///
/// Views get this from the environment (`@Environment(AppDependencies.self)`)
/// and pass it to their ViewModel's initializer. To swap a service (e.g. a
/// fake API in a preview), change it here.
@MainActor
@Observable
final class AppDependencies {
    @ObservationIgnored let appState: AppState
    @ObservationIgnored let session: UserSession
    @ObservationIgnored let store: LocalStore
    @ObservationIgnored let api: APIClient
    @ObservationIgnored let forecast: ForecastService
    @ObservationIgnored let sync: SyncService
    @ObservationIgnored let weather: WeatherService
    @ObservationIgnored let network: NetworkMonitor

    init(container: ModelContainer) {
        let session = UserSession()
        let store = LocalStore(context: container.mainContext)
        let api = APIClient(session: session)
        let forecast = ForecastService(api: api, store: store)

        self.appState = AppState()
        self.session = session
        self.store = store
        self.api = api
        self.forecast = forecast
        self.sync = SyncService(api: api, store: store, session: session, forecast: forecast)
        self.weather = WeatherService(api: api, location: LocationService())
        self.network = NetworkMonitor()
    }

    /// Called once on launch.
    func start() {
        network.onReconnect = { [sync] in sync.requestSync() }
        network.start()
        guard session.isSignedIn else { return }
        appState.showMain()
        forecast.loadCached()
        sync.requestSync()
        if store.profile() == nil { Task { await refreshProfile() } }
    }

    // MARK: Sign-in flows shared by several screens

    /// Signs in as `userID` with an empty cache. Call `finishSignIn()` after
    /// any local setup (e.g. saving the new profile) to show the app.
    func beginSession(userID: String) {
        store.wipeAll()
        forecast.clear()
        WeatherService.forgetSentLocation()
        SyncCursor.reset(for: userID)
        session.signIn(userID: userID)
    }

    /// Shows the tabs and pulls the diary and profile in the background.
    func finishSignIn() {
        appState.showMain()
        sync.requestSync()
        Task { await refreshProfile() }
    }

    /// Copies the server's profile into the local cache.
    func refreshProfile() async {
        guard let me = try? await api.me(), let dto = me.profile else { return }
        let profile = store.profileOrCreate()
        profile.apply(dto)
        if profile.fullName.isEmpty, let name = me.displayName { profile.fullName = name }
        store.save()
    }

    /// Forgets the user on this device (the server keeps the data).
    func signOut() {
        session.signOut()
        store.wipeAll()
        forecast.clear()
        WeatherService.forgetSentLocation()
        appState.showOnboarding()
    }
}
