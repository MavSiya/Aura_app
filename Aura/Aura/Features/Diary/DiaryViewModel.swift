import Foundation
import Observation

/// Diary history: a week strip that can go back to any past week, the log
/// list and its severity filter. The list shows episodes and check-in days
/// without an episode; for a past week only that week's logs.
@MainActor
@Observable
final class DiaryViewModel {
    /// One row in "Recent Logs".
    enum LogItem: Identifiable {
        case episode(MigraineEpisode)
        case checkIn(DailyCheckIn)

        var id: String {
            switch self {
            case let .episode(episode): "episode-\(episode.uuid)"
            case let .checkIn(checkIn): "day-\(checkIn.dayKey)"
            }
        }

        var date: Date {
            switch self {
            case let .episode(episode): episode.startedAt
            case let .checkIn(checkIn): checkIn.date
            }
        }
    }

    /// A day opened in the check-in sheet.
    struct DaySelection: Identifiable {
        let id: String
    }

    let filters = ["All", "Severe", "Moderate", "Mild"]
    var filter = "All"

    private(set) var episodes: [MigraineEpisode] = []
    private(set) var checkIns: [DailyCheckIn] = []
    /// The episode open in the edit sheet.
    var editingEpisode: MigraineEpisode?
    /// The day open in the check-in sheet.
    var editingDay: DaySelection?
    var showsExport = false
    /// 0 = the seven days ending today, -1 = the seven days before, …
    private(set) var weekOffset = 0
    var showsDatePicker = false
    var pickedDate = Date.now
    /// Opened once the date picker sheet is gone (one sheet at a time).
    private var pendingDay: Date?

    @ObservationIgnored let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    func load() {
        episodes = dependencies.store.episodes()
        checkIns = dependencies.store.checkIns()
    }

    var filteredEpisodes: [MigraineEpisode] {
        filter == "All" ? episodes : episodes.filter { $0.severity == filter }
    }

    /// Newest first. Severity filters only show episodes; "All" adds the
    /// check-in days no episode covers.
    var logItems: [LogItem] {
        var items = filteredEpisodes.map(LogItem.episode)
        if filter == "All" {
            let covered = EpisodeDayResolver.coveredDays(episodes)
            items += checkIns.filter { !covered.contains($0.dayKey) }.map(LogItem.checkIn)
        }
        if weekOffset != 0 {
            let keys = Set(weekDays.map(LocalDay.key(for:)))
            items = items.filter { item in
                switch item {
                case let .episode(episode): !keys.isDisjoint(with: episode.dayKeys)
                case let .checkIn(checkIn): keys.contains(checkIn.dayKey)
                }
            }
        }
        return items.sorted { $0.date > $1.date }
    }

    var logsTitle: String {
        weekOffset == 0 ? "Recent Logs" : "Logs · \(periodLabel)"
    }

    var emptyMessage: String {
        if weekOffset != 0 { return filter == "All" ? "Nothing logged this week." : "No episodes at this severity this week." }
        return filter == "All" ? "Nothing logged yet." : "No episodes logged at this severity yet."
    }

    // MARK: Period

    /// e.g. "Nov 3 – Nov 9".
    var periodLabel: String {
        guard let first = weekDays.first, let last = weekDays.last else { return "" }
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return "\(first.formatted(style)) – \(last.formatted(style))"
    }

    var canGoForward: Bool { weekOffset < 0 }

    func previousWeek() { weekOffset -= 1 }

    func nextWeek() { weekOffset = min(0, weekOffset + 1) }

    func showCurrentWeek() { weekOffset = 0 }

    /// A date chosen in the calendar: show its week and open its check-in.
    func openPickedDate() {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: min(pickedDate, .now))
        let today = calendar.startOfDay(for: .now)
        let daysBack = calendar.dateComponents([.day], from: day, to: today).day ?? 0
        weekOffset = -(daysBack / 7)
        pendingDay = day
        showsDatePicker = false
    }

    func openPendingDay() {
        guard let pendingDay else { return }
        self.pendingDay = nil
        openDay(pendingDay)
    }

    func openDay(_ day: Date) {
        editingDay = DaySelection(id: LocalDay.key(for: day))
    }

    func openCheckIn(_ checkIn: DailyCheckIn) {
        editingDay = DaySelection(id: checkIn.dayKey)
    }

    func hasCheckIn(on day: Date) -> Bool {
        let key = LocalDay.key(for: day)
        return checkIns.contains { $0.dayKey == key }
    }

    /// e.g. "No migraine · Sleep 7.5 h · Stress Tense · 3 triggers"
    func checkInSummary(_ checkIn: DailyCheckIn) -> String {
        var parts: [String] = []
        switch checkIn.migraineValue {
        case 1?: parts.append("Migraine")
        case 0?: parts.append("No migraine")
        default: break
        }
        if let hours = checkIn.sleepHours { parts.append(String(format: "Sleep %.1f h", hours)) }
        if let stress = checkIn.stress { parts.append("Stress \(stress.label)") }
        let present = checkIn.modelTriggers.values.filter { $0 == 1 }.count
        parts.append("\(present) trigger\(present == 1 ? "" : "s")")
        return parts.joined(separator: " · ")
    }

    /// The seven days of the selected week, oldest first. Week 0 ends today.
    var weekDays: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard let end = calendar.date(byAdding: .day, value: weekOffset * 7, to: today) else { return [] }
        return (0..<7).reversed().compactMap {
            calendar.date(byAdding: .day, value: -$0, to: end)
        }
    }

    /// A day is highlighted if any episode touches it (not only its start day).
    func hasEpisode(on day: Date) -> Bool {
        let key = LocalDay.key(for: day)
        return episodes.contains { $0.dayKeys.contains(key) }
    }

    func medicationSummary(_ episode: MigraineEpisode) -> String {
        "Duration: \(episode.durationHours) hrs • Med: \(episode.medications.first?.name ?? "None")"
    }

    func symptomSummary(_ episode: MigraineEpisode) -> String? {
        episode.symptoms.isEmpty ? nil : "Symptom: \(episode.symptoms.prefix(2).joined(separator: ", "))"
    }

    /// Deletes locally (queued for the server) and updates the affected days.
    func delete(_ episode: MigraineEpisode) {
        dependencies.store.deleteEpisode(episode)
        dependencies.sync.requestSync()
        load()
    }
}
