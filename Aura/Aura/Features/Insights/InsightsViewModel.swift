import Foundation
import Observation

/// Insights: the server's risk history (7 / 30 / 90 days) plus simple associations
/// counted from the user's own diary.
@MainActor
@Observable
final class InsightsViewModel {
    /// One bar on the "Trigger associations" card.
    struct AssociationRow: Identifiable {
        let id: String
        let name: String
        let percent: Int
        let detail: String
        let isCustom: Bool
    }

    enum Period: Int, CaseIterable, Identifiable {
        case week = 7, month = 30, quarter = 90
        var id: Int { rawValue }
        var title: String { "\(rawValue) days" }
    }

    /// The chart period; changing it reloads the history.
    var period: Period = .month
    /// Logged migraine value per day (1 / 0), refreshed with the diary.
    private var outcomes: [String: Int] = [:]

    private(set) var associations: [AssociationRow] = []
    private(set) var finding: String = InsightsViewModel.noFinding
    private(set) var isLoadingHistory = false

    @ObservationIgnored let dependencies: AppDependencies

    private static let noFinding = "Keep logging daily — once a trigger has been marked on at least three days, Aura shows how often a migraine followed."

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    // MARK: Risk trend (from GET /v1/forecast/history)

    private var points: [ForecastHistoryDTO.Point] {
        (dependencies.forecast.history?.points ?? []).sorted { $0.date < $1.date }
    }

    /// Risk for each date as forecast the day before, with the logged outcome.
    var chartPoints: [RiskHistoryChart.Point] {
        points.suffix(period.rawValue).compactMap { point in
            guard let date = LocalDay.date(from: point.date) else { return nil }
            return RiskHistoryChart.Point(
                date: date,
                percent: point.probability * 100,
                outcome: Self.outcome(band: point.band, migraine: outcomes[point.date]),
                highThreshold: point.highThreshold * 100
            )
        }
    }

    /// High forecast vs. the logged day; `nil` when the day isn't logged or nothing notable happened.
    nonisolated static func outcome(band: RiskBand, migraine: Int?) -> RiskHistoryChart.Outcome? {
        switch (band == .high, migraine) {
        case (true, 1?): .hit
        case (false, 1?): .miss
        case (true, 0?): .falseAlarm
        default: nil
        }
    }

    /// e.g. "2 of 3 migraine days were forecast High · 4 High days without one".
    var outcomeSummary: String? {
        let marked = chartPoints.compactMap(\.outcome)
        let migraines = marked.filter { $0 != .falseAlarm }.count
        let hits = marked.filter { $0 == .hit }.count
        let falseAlarms = marked.filter { $0 == .falseAlarm }.count
        guard migraines + falseAlarms > 0 else { return nil }
        return "\(hits) of \(migraines) migraine days were forecast High · \(falseAlarms) High days without one"
    }

    /// Current band boundaries (fixed 10 % / 25 % on older servers).
    var bands: ForecastDTO.BandThresholds { dependencies.forecast.forecast?.bands ?? .fixed }

    /// Band of the most recent point; the server decides bands.
    var currentBand: RiskBand? { points.last?.band }

    var currentLabel: String {
        guard let last = points.last else { return "Today" }
        return "Today (\(last.band.shortTitle), \(Int((last.probability * 100).rounded()))%)"
    }

    var firstLabel: String {
        chartPoints.isEmpty ? "\(period.rawValue) Days Ago" : LocalDay.shortLabel(for: LocalDay.key(for: chartPoints[0].date))
    }

    var historyIsStale: Bool { dependencies.forecast.isShowingCachedHistory }

    var historyMessage: String? {
        if isLoadingHistory && points.isEmpty { return "Loading history…" }
        if points.isEmpty { return "No forecast history yet. It appears once your diary has a few days." }
        return nil
    }

    func loadHistory() async {
        isLoadingHistory = true
        await dependencies.forecast.refreshHistory(days: period.rawValue)
        isLoadingHistory = false
    }

    // MARK: Personal sleep & stress model (server, model v16)

    /// Empty on servers older than v16 — the card is hidden then.
    var personalization: [ForecastDTO.NumericPersonalization] {
        dependencies.forecast.forecast?.numericPersonalization ?? []
    }

    /// One-line status, e.g. "Learning · 12/30 days, 2/4 migraine days".
    nonisolated static func personalizationDetail(_ item: ForecastDTO.NumericPersonalization) -> String {
        switch item.status {
        case .learning, .unknown:
            let days = "\(item.knownDays ?? 0)/\(item.neededDays ?? 30) days"
            let events = "\(item.events ?? 0)/\(item.neededEvents ?? 4) migraine days"
            return "Learning · \(days), \(events)"
        case .inactive:
            return "Not used · no reliable personal effect yet"
        case .active:
            guard let direction = item.direction else { return "Active" }
            let change = (item.strength?.adverb ?? "") + (direction == .raises ? "raises" : "lowers")
            let what = item.id == NumericInput.sleepHours.rawValue ? "more sleep than usual" : "higher stress than usual"
            return "Active · \(what) \(change) your risk"
        }
    }

    /// 0…1 for the learning bar: the slower of the two requirements.
    nonisolated static func personalizationProgress(_ item: ForecastDTO.NumericPersonalization) -> Double {
        guard item.status == .learning || item.status == .unknown else { return 1 }
        let days = Double(item.knownDays ?? 0) / Double(max(item.neededDays ?? 30, 1))
        let events = Double(item.events ?? 0) / Double(max(item.neededEvents ?? 4, 1))
        return min(1, max(0, min(days, events)))
    }

    // MARK: Associations (on-device, descriptive)

    func loadAssociations() {
        let store = dependencies.store
        outcomes = Dictionary(
            store.checkIns().compactMap { checkIn in checkIn.migraineValue.map { (checkIn.dayKey, $0) } },
            uniquingKeysWith: { first, _ in first }
        )
        let names = Dictionary(
            store.customTriggers(includeBuiltIn: true).map { ($0.triggerID, $0.name) },
            uniquingKeysWith: { first, _ in first }
        )
        let results = AssociationCalculator.associations(store.checkIns().map(AssociationCalculator.Day.init))

        associations = results.prefix(6).map { item in
            AssociationRow(
                id: item.triggerID,
                name: names[item.triggerID] ?? StandardTrigger.label(for: item.triggerID),
                percent: item.percentWhenPresent,
                detail: "\(item.migraineDaysWhenPresent) of \(item.presentDays) days",
                isCustom: StandardTrigger.isCustom(item.triggerID)
            )
        }

        if let best = results.compactMap({ item in item.ratio.map { (item, $0) } }).max(by: { $0.1 < $1.1 }),
           best.1 > 1 {
            let name = (names[best.0.triggerID] ?? StandardTrigger.label(for: best.0.triggerID)).lowercased()
            finding = String(
                format: "On days with %@ you logged a migraine %.1f× as often as on days without it. This is an association in your diary, not proof of a cause.",
                name, best.1
            )
        } else {
            finding = Self.noFinding
        }
    }
}
