import Foundation
import Observation

/// Holds the PAMP-7 forecast from the server.
///
/// The app never computes a risk itself. When the server can't be reached
/// it shows the last forecast it received, marked "offline" with its date.
@MainActor
@Observable
final class ForecastService {
    private(set) var forecast: ForecastDTO?
    private(set) var history: ForecastHistoryDTO?
    /// True when `history` came from the cache because the server was unreachable.
    private(set) var isShowingCachedHistory = false
    /// True when `forecast` came from the cache because the server was unreachable.
    private(set) var isShowingCachedForecast = false
    private(set) var lastError: APIError?
    private(set) var isLoading = false

    @ObservationIgnored private let api: APIClient
    @ObservationIgnored private let store: LocalStore

    private enum Kind {
        static let forecast = "forecast"
        static let history = "history"
    }

    init(api: APIClient, store: LocalStore) {
        self.api = api
        self.store = store
    }

    /// The cached forecast is from an earlier day or the last refresh failed.
    var isStale: Bool {
        guard let forecast else { return false }
        return isShowingCachedForecast || forecast.asOfDate != LocalDay.todayKey
    }

    /// Shows the last saved forecast straight away on launch.
    func loadCached() {
        if let snapshot = store.snapshot(kind: Kind.forecast) {
            forecast = try? JSONDecoder().decode(ForecastDTO.self, from: snapshot.payload)
            isShowingCachedForecast = true
        }
        loadCachedHistory()
    }

    private func loadCachedHistory() {
        if let snapshot = store.snapshot(kind: Kind.history) {
            history = try? JSONDecoder().decode(ForecastHistoryDTO.self, from: snapshot.payload)
            isShowingCachedHistory = history != nil
        }
    }

    /// `GET /v1/forecast?as_of=<local today>`.
    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        let today = LocalDay.todayKey
        do {
            let (forecast, data) = try await api.forecast(asOf: today)
            self.forecast = forecast
            isShowingCachedForecast = false
            lastError = nil
            saveSnapshot(kind: Kind.forecast, asOf: today, data: data)
        } catch let error as APIError {
            lastError = error
            if forecast == nil { loadCached() }
            isShowingCachedForecast = forecast != nil
        } catch {
            lastError = .offline
            if forecast == nil { loadCached() }
            isShowingCachedForecast = forecast != nil
        }
    }

    /// `GET /v1/forecast/history` — the h=1 risk the user would have seen each day.
    func refreshHistory(days: Int = 30) async {
        let today = LocalDay.todayKey
        do {
            let (history, data) = try await api.forecastHistory(asOf: today, days: days)
            self.history = history
            isShowingCachedHistory = false
            saveSnapshot(kind: Kind.history, asOf: today, data: data)
        } catch {
            if history == nil { loadCachedHistory() }
            isShowingCachedHistory = history != nil
        }
    }

    func clear() {
        forecast = nil
        history = nil
        isShowingCachedForecast = false
        isShowingCachedHistory = false
        lastError = nil
    }

    private func saveSnapshot(kind: String, asOf: String, data: Data) {
        if let existing = store.snapshot(kind: kind) {
            existing.asOfDate = asOf
            existing.payload = data
            existing.fetchedAt = .now
        } else {
            store.context.insert(ForecastSnapshot(kind: kind, asOfDate: asOf, payload: data))
        }
        try? store.context.save()
    }
}
