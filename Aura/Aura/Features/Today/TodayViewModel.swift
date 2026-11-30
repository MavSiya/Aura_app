import Foundation
import Observation
import SwiftUI

/// Today dashboard: today's outcome next to the forecast made for it,
/// tomorrow's risk from the server, and today's check-in.
@MainActor
@Observable
final class TodayViewModel {
    /// One tile in the "Today's Check-in Metrics" row.
    struct Metric: Identifiable {
        enum Level { case good, warning, bad, unknown }
        let icon: String
        let caption: String
        let value: String
        let level: Level
        var id: String { caption }
    }

    /// A trigger marked "yes" today, shown under the metric tiles.
    struct MarkedTrigger: Identifiable {
        let id: String
        let name: String
        let icon: String
        let isCustom: Bool
    }

    private(set) var todayCheckIn: DailyCheckIn?
    private(set) var activeEpisode: MigraineEpisode?
    /// An episode covers today (ongoing or ended today).
    private(set) var migraineToday = false
    var showsMigraineEntry = false
    var showsForecast = false

    let dependencies: AppDependencies
    private var forecastService: ForecastService { dependencies.forecast }

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    func load() {
        todayCheckIn = dependencies.store.checkIn(for: LocalDay.todayKey)
        activeEpisode = dependencies.store.activeEpisode()
        migraineToday = EpisodeDayResolver.coveredDays(dependencies.store.episodes()).contains(LocalDay.todayKey)
            || todayCheckIn?.migraineValue == 1
    }

    /// The history's last point is the forecast made yesterday for today.
    func loadTodayForecast() async {
        guard todayForecast == nil else { return }
        await forecastService.refreshHistory(days: 30)
    }

    func refresh() async {
        await dependencies.sync.sync()
    }

    var conflictMessage: String? { dependencies.sync.lastConflict?.message }

    func dismissConflict() {
        dependencies.sync.dismissConflict()
    }

    func startCheckIn() {
        dependencies.appState.selectedTab = .track
    }

    // MARK: Forecast

    var forecast: ForecastDTO? { forecastService.forecast }
    var isStale: Bool { forecastService.isStale }
    var isLoading: Bool { forecastService.isLoading || dependencies.sync.isSyncing }
    var errorMessage: String? { forecastService.lastError?.errorDescription }

    /// What the model forecast for today (yesterday's h = 1), kept next to the outcome.
    var todayForecast: ForecastHistoryDTO.Point? {
        forecastService.history?.points.first { $0.date == LocalDay.todayKey }
    }

    var todayOutcome: String {
        if migraineToday {
            if let activeEpisode { return "Ongoing since \(activeEpisode.startedAt.formatted(date: .omitted, time: .shortened))" }
            return "Compared with the forecast made yesterday"
        }
        if todayCheckIn?.migraineValue == 0 { return "No migraine logged" }
        return "Not logged yet"
    }

    /// The gauge shows days[0] — the risk for tomorrow.
    var tomorrow: ForecastDTO.Day? { forecast?.tomorrow }

    var riskSummary: String {
        guard let tomorrow else { return "" }
        let day = LocalDay.shortLabel(for: tomorrow.date)
        switch tomorrow.band {
        case .low:
            return "Your estimated chance of a migraine on \(day) is low. Keep up your routine."
        case .moderate:
            return "Your estimated chance of a migraine on \(day) is moderate. Watch your known triggers."
        case .high:
            return "Your estimated chance of a migraine on \(day) is high. Consider your preventive plan."
        }
    }

    /// "W" / "Wed" for a forecast day key.
    func weekday(_ key: String, style: Date.FormatStyle.Symbol.Weekday) -> String {
        LocalDay.date(from: key)?.formatted(.dateTime.weekday(style)) ?? ""
    }

    func dayNumber(_ key: String) -> String {
        LocalDay.date(from: key)?.formatted(.dateTime.day()) ?? ""
    }

    // MARK: Metrics

    /// Every trigger answered "yes" today, model and custom ones. Cheese and
    /// chocolate are listed separately rather than as the model's combined trigger.
    var markedTriggers: [MarkedTrigger] {
        guard let checkIn = todayCheckIn else { return [] }
        let store = dependencies.store
        let standard = StandardTrigger.allCases
            .filter { $0 != FoodItem.modelTrigger && checkIn.modelTriggers[$0.rawValue] == 1 }
            .map { MarkedTrigger(id: $0.rawValue, name: $0.label, icon: $0.icon, isCustom: false) }
        let foods = FoodItem.allCases
            .filter { checkIn.foodItems[$0] == true }
            .map { MarkedTrigger(id: $0.rawValue, name: $0.label, icon: $0.icon, isCustom: false) }
        let custom = checkIn.modelTriggers
            .filter { StandardTrigger.isCustom($0.key) && $0.value == 1 }
            .compactMap { id, _ -> MarkedTrigger? in
                guard let trigger = store.customTrigger(id: id) else { return nil }
                return MarkedTrigger(id: id, name: trigger.name, icon: trigger.iconName, isCustom: true)
            }
            .sorted { $0.name < $1.name }
        return standard + foods + custom
    }

    var metrics: [Metric] {
        guard let checkIn = todayCheckIn else { return [] }
        return [
            Metric(
                icon: "moon.stars",
                caption: "Sleep",
                value: checkIn.sleepHours.map { String(format: "%.1fh", $0) } ?? "—",
                level: checkIn.sleepHours.map { $0 < 6 || $0 > 9 ? .bad : .good } ?? .unknown
            ),
            Metric(
                icon: "face.smiling",
                caption: "Stress",
                value: checkIn.stress?.summary ?? "—",
                level: checkIn.stress.map { level -> Metric.Level in
                    switch level {
                    case .calm, .relaxed: .good
                    case .neutral: .warning
                    case .tense, .overwhelmed: .bad
                    }
                } ?? .unknown
            ),
            Metric(
                icon: "drop",
                caption: "Hydrated",
                value: checkIn.waterCups.map { "\($0) Glasses" } ?? "—",
                level: checkIn.waterCups.map { $0 < 4 ? .bad : .good } ?? .unknown
            ),
            Metric(
                icon: "cup.and.saucer",
                caption: "Caffeine",
                value: checkIn.caffeineCups.map { "\($0) Cup\($0 == 1 ? "" : "s")" } ?? "—",
                level: checkIn.caffeineCups.map { $0 > 2 ? .warning : .good } ?? .unknown
            )
        ]
    }
}

extension TodayViewModel.Metric.Level {
    var tint: Color {
        switch self {
        case .good: Theme.Palette.low
        case .warning: Theme.Palette.moderate
        case .bad: Theme.Palette.high
        case .unknown: Theme.Palette.inkFaint
        }
    }

    var background: Color {
        switch self {
        case .good: Theme.Palette.lowSoft
        case .warning: Theme.Palette.moderateSoft
        case .bad: Theme.Palette.highSoft
        case .unknown: Theme.Palette.canvas
        }
    }
}
