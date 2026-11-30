import Foundation

// MARK: - Report model

/// Aggregated diary statistics used by both the preview and the PDF.
struct DiaryReport {
    let patientName: String
    let episodes: [MigraineEpisode]
    let checkIns: [DailyCheckIn]
    let generatedAt: Date

    /// Display names for custom trigger IDs.
    let triggerNames: [String: String]

    init(
        profile: UserProfile?,
        episodes: [MigraineEpisode],
        checkIns: [DailyCheckIn],
        customTriggers: [CustomTrigger] = []
    ) {
        if let name = profile?.fullName, !name.isEmpty {
            self.patientName = name
        } else {
            self.patientName = "Aura user"
        }
        self.episodes = episodes
        self.checkIns = checkIns
        self.triggerNames = Dictionary(
            customTriggers.map { ($0.triggerID, $0.name) },
            uniquingKeysWith: { first, _ in first }
        )
        self.generatedAt = .now
    }

    /// Same wording as `ResearchDisclaimer` on the screens.
    let disclaimer = "Trigger figures are associations from the diary, not causes. "
        + "Aura's PAMP-7 risk model has not been clinically validated."

    func triggerName(_ id: String) -> String {
        triggerNames[id] ?? StandardTrigger.label(for: id)
    }

    // MARK: Range

    var startDate: Date? { episodes.last?.startedAt ?? checkIns.last?.date }
    var endDate: Date? { episodes.first?.startedAt ?? checkIns.first?.date }

    private var mediumDate: Date.FormatStyle {
        .dateTime.month(.abbreviated).day().year()
    }

    var rangeCaption: String {
        guard let startDate, let endDate else { return "Exported for \(patientName)" }
        return "Exported for \(patientName) • \(startDate.formatted(mediumDate)) – \(endDate.formatted(mediumDate))"
    }

    var generatedCaption: String {
        "Generated \(generatedAt.formatted(mediumDate))"
    }

    // MARK: Summary

    var totalEpisodes: Int { episodes.count }

    var averageDurationHours: Int {
        let closed = episodes.filter { !$0.isActive }
        guard !closed.isEmpty else { return 0 }
        return closed.map(\.durationHours).reduce(0, +) / closed.count
    }

    var averagePain: Int {
        guard !episodes.isEmpty else { return 0 }
        return Int((Double(episodes.map(\.painLevel).reduce(0, +)) / Double(episodes.count)).rounded())
    }

    var peakPain: Int { episodes.map(\.painLevel).max() ?? 0 }

    var longestDurationHours: Int {
        episodes.filter { !$0.isActive }.map(\.durationHours).max() ?? 0
    }

    var shortestDurationHours: Int {
        episodes.filter { !$0.isActive }.map(\.durationHours).min() ?? 0
    }

    /// Episodes per 30 days across the reporting window.
    var episodesPerMonth: Int {
        guard let startDate, let endDate, !episodes.isEmpty else { return 0 }
        let days = max(1, Calendar.current.dateComponents([.day], from: startDate, to: endDate).day ?? 1)
        return Int((Double(episodes.count) / Double(days) * 30).rounded())
    }

    /// Episode counts keyed by pain level, for the distribution bars.
    var painDistribution: [(level: Int, count: Int)] {
        let grouped = Dictionary(grouping: episodes, by: \.painLevel)
        let levels = grouped.keys.sorted()
        return levels.map { (level: $0, count: grouped[$0]?.count ?? 0) }
    }

    /// Symptom frequency, most common first.
    var symptomCounts: [(name: String, count: Int)] {
        var counts: [String: Int] = [:]
        for episode in episodes {
            for symptom in episode.symptoms {
                counts[symptom, default: 0] += 1
            }
        }
        return counts
            .sorted { ($0.value, $1.key) > ($1.value, $0.key) }
            .map { (name: $0.key, count: $0.value) }
    }

    /// Medication rows with usage counts and mean time-to-relief.
    struct MedicationRow: Identifiable {
        var id: String { name }
        let name: String
        let used: Int
        let averageReliefHours: Double?
        let effectiveness: String
    }

    var medicationRows: [MedicationRow] {
        struct Accumulator {
            var used = 0
            var reliefHours: [Double] = []
        }

        var grouped: [String: Accumulator] = [:]
        for episode in episodes {
            for dose in episode.medications {
                let label = dose.dosage.isEmpty ? dose.name : "\(dose.name) \(dose.dosage)"
                var entry = grouped[label] ?? Accumulator()
                entry.used += 1
                if let reliefAt = episode.reliefAt, reliefAt > dose.takenAt {
                    entry.reliefHours.append(reliefAt.timeIntervalSince(dose.takenAt) / 3600)
                }
                grouped[label] = entry
            }
        }

        return grouped
            .sorted { ($0.value.used, $1.key) > ($1.value.used, $0.key) }
            .map { name, entry in
                let mean = entry.reliefHours.isEmpty
                    ? nil
                    : entry.reliefHours.reduce(0, +) / Double(entry.reliefHours.count)
                return MedicationRow(
                    name: name,
                    used: entry.used,
                    averageReliefHours: mean,
                    effectiveness: Self.effectiveness(forReliefHours: mean)
                )
            }
    }

    private static func effectiveness(forReliefHours hours: Double?) -> String {
        guard let hours else { return "Adjunct" }
        switch hours {
        case ..<2: return "High"
        case ..<4: return "Moderate"
        default: return "Low"
        }
    }

    /// How often each trigger was present on a day with a migraine.
    /// Only explicit "present" values count — unknown is not "absent".
    var triggerCounts: [(name: String, count: Int)] {
        var counts: [String: Int] = [:]
        for checkIn in checkIns where checkIn.migraineValue == 1 {
            for (id, value) in checkIn.modelTriggers where value == 1 {
                counts[triggerName(id), default: 0] += 1
            }
        }

        return counts
            .sorted { ($0.value, $1.key) > ($1.value, $0.key) }
            .map { (name: $0.key, count: $0.value) }
    }

    var triggerSummary: String {
        let list = triggerCounts.prefix(6).map { "\($0.name) (\($0.count))" }
        return list.isEmpty ? "No trigger data recorded yet." : list.joined(separator: ", ")
    }

    var physiologicalSummary: String {
        let calendar = Calendar.current
        let episodeDays = Set(episodes.map { calendar.startOfDay(for: $0.startedAt) })
        let aligned = checkIns.filter {
            $0.cyclePhase != nil && episodeDays.contains(calendar.startOfDay(for: $0.date))
        }
        guard !aligned.isEmpty else {
            return "No hormonal-phase correlation recorded for this period."
        }
        let phases = Set(aligned.compactMap { $0.cyclePhase?.rawValue })
        return "Menstrual cycle: \(aligned.count) episode\(aligned.count == 1 ? "" : "s") aligned with \(phases.sorted().joined(separator: ", "))."
    }

    /// Derived insight bullets — each one is computed, not templated copy.
    var insights: [String] {
        var lines: [String] = []
        let calendar = Calendar.current

        let weekdayEpisodes = episodes.filter {
            let weekday = calendar.component(.weekday, from: $0.startedAt)
            return weekday >= 2 && weekday <= 6
        }
        if !episodes.isEmpty {
            lines.append("Episodes are more frequent on weekdays (\(weekdayEpisodes.count)/\(episodes.count)).")
        }

        let associations = AssociationCalculator.associations(checkIns.map(AssociationCalculator.Day.init))
        if let top = associations.first, top.migraineDaysWhenPresent > 0 {
            lines.append(
                "A migraine was logged on \(top.migraineDaysWhenPresent) of \(top.presentDays) days with "
                    + "\(triggerName(top.triggerID).lowercased()) (\(top.percentWhenPresent)%) — an association, not a cause."
            )
        }

        let closed = episodes.filter { !$0.isActive }
        let medicated = closed.filter { !$0.medications.isEmpty }
        let unmedicated = closed.filter { $0.medications.isEmpty }
        if !medicated.isEmpty, !unmedicated.isEmpty {
            let medicatedMean = Double(medicated.map(\.durationHours).reduce(0, +)) / Double(medicated.count)
            let unmedicatedMean = Double(unmedicated.map(\.durationHours).reduce(0, +)) / Double(unmedicated.count)
            let comparison = medicatedMean < unmedicatedMean ? "shorter" : "longer"
            lines.append(String(
                format: "Duration is %@ when medication is taken (%.0fh vs %.0fh).",
                comparison, medicatedMean, unmedicatedMean
            ))
        }

        // Pain trend: first half of the window against the second.
        if episodes.count >= 4 {
            let chronological = episodes.reversed().map(\.painLevel)
            let half = chronological.count / 2
            let early = Double(chronological.prefix(half).reduce(0, +)) / Double(half)
            let late = Double(chronological.suffix(chronological.count - half).reduce(0, +))
                / Double(chronological.count - half)
            let direction = late < early ? "decreased" : "increased"
            lines.append(String(
                format: "Pain intensity has %@ over the reporting period (avg %.1f → %.1f).",
                direction, early, late
            ))
        }

        if let best = medicationRows
            .filter({ $0.averageReliefHours != nil })
            .min(by: { ($0.averageReliefHours ?? .infinity) < ($1.averageReliefHours ?? .infinity) }) {
            lines.append("\(best.name) shows the best relief-time-to-effectiveness ratio.")
        }

        return lines.isEmpty
            ? ["Not enough logged data yet to derive trends. Keep completing daily check-ins."]
            : lines
    }
}
