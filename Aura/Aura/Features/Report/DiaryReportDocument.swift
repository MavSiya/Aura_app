import SwiftUI

/// The white "paper" document. Shared by the on-screen preview and the PDF
/// renderer, so what is exported is exactly what is previewed.
struct DiaryReportDocument: View {
    let report: DiaryReport

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            documentHeader
            Rectangle()
                .fill(Theme.Palette.border)
                .frame(height: 1)

            section("Summary") { summaryGrid }
            section("Episode log") { episodeLog }
            section("Pain intensity & duration") { painSection }
            section("Symptoms") { symptomsSection }
            section("Medications & treatment effectiveness") { medicationTable }
            section("Triggers") { triggersSection }
            section("Trends & insights") { trendsCard }

            footer
        }
        .padding(24)
        .background(Theme.Palette.surface)
        .clipShape(.rect(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Theme.Palette.border, lineWidth: 1)
        )
    }

    // MARK: Header / footer

    private var documentHeader: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Aura Migraine Diary")
                    .font(.auraSection)
                    .foregroundStyle(Theme.Palette.ink)
                Text("Confidential medical summary")
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkMuted)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(report.generatedCaption)
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkMuted)
                Text(report.patientName)
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkMuted)
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("This report is for informational purposes only. Consult a healthcare provider for diagnosis and treatment.")
                .font(.auraFootnote)
                .foregroundStyle(Theme.Palette.inkMuted)
            Text(report.disclaimer)
                .font(.auraFootnote)
                .foregroundStyle(Theme.Palette.inkMuted)
            Text("Aura • Confidential")
                .font(.auraFootnote)
                .foregroundStyle(Theme.Palette.inkMuted)
        }
    }

    /// Uppercase 13pt Outfit Bold section heading, per the design.
    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .font(Theme.Font.outfit(.bold, 13))
                .foregroundStyle(Theme.Palette.inkFaint)
            content()
        }
    }

    // MARK: Summary

    private var summaryGrid: some View {
        HStack(alignment: .top, spacing: 16) {
            stat("Total episodes", "\(report.totalEpisodes)")
            stat("Avg duration", "\(report.averageDurationHours)h")
            stat("Avg pain", "\(report.averagePain)/10")
            stat("Per month", "\(report.episodesPerMonth)")
        }
    }

    private func stat(_ caption: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caption)
                .font(.auraFootnote)
                .foregroundStyle(Theme.Palette.inkMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(value)
                .font(.auraTitle)
                .foregroundStyle(Theme.Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Episode log

    private var episodeLog: some View {
        VStack(spacing: 12) {
            if report.episodes.isEmpty {
                Text("No episodes logged in this period.")
                    .font(.auraCaption)
                    .foregroundStyle(Theme.Palette.inkMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(Array(report.episodes.prefix(12).enumerated()), id: \.element.id) { index, episode in
                    episodeCard(episode, isAlternate: index.isMultiple(of: 2) == false)
                }
            }
        }
    }

    private func episodeCard(_ episode: MigraineEpisode, isAlternate: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(episode.startedAt.formatted(.dateTime.month(.abbreviated).day()))
                    .font(.auraCaptionStrong)
                    .foregroundStyle(Theme.Palette.ink)
                Spacer()
                Text(episode.isActive ? "ongoing" : "\(episode.durationHours)h")
                    .font(.auraCaption)
                    .foregroundStyle(Theme.Palette.inkMuted)
            }

            HStack {
                Text("Peak pain: \(episode.painLevel)/10")
                    .font(.auraCaption)
                    .foregroundStyle(Theme.Palette.inkMuted)
                Spacer()
                Text("Location: \(episode.location.isEmpty ? "—" : episode.location)")
                    .font(.auraCaption)
                    .foregroundStyle(Theme.Palette.inkMuted)
            }

            reportLine("Symptoms", episode.symptoms.isEmpty ? "—" : episode.symptoms.joined(separator: ", "))
            reportLine("Medication", medicationSummary(episode))
            reportLine("Relief", reliefSummary(episode))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(isAlternate ? Theme.Palette.canvas : Theme.Palette.surface)
        .clipShape(.rect(cornerRadius: Theme.Radius.chip))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.chip)
                .stroke(Theme.Palette.border, lineWidth: 1)
        )
    }

    private func reportLine(_ label: String, _ value: String) -> some View {
        Text("\(label): \(value)")
            .font(.auraCaption)
            .foregroundStyle(Theme.Palette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func medicationSummary(_ episode: MigraineEpisode) -> String {
        guard !episode.medications.isEmpty else { return "None recorded" }
        return episode.medications
            .map { $0.dosage.isEmpty ? $0.name : "\($0.name) \($0.dosage)" }
            .joined(separator: " + ")
    }

    private func reliefSummary(_ episode: MigraineEpisode) -> String {
        switch episode.relief {
        case .ongoing:
            return episode.isActive ? "Still ongoing" : "No relief recorded"
        case .improved:
            return reliefTiming(episode, prefix: "Partial relief")
        case .resolved:
            return reliefTiming(episode, prefix: "Full relief")
        }
    }

    private func reliefTiming(_ episode: MigraineEpisode, prefix: String) -> String {
        guard let reliefAt = episode.reliefAt, reliefAt > episode.startedAt else { return prefix }
        let hours = reliefAt.timeIntervalSince(episode.startedAt) / 3600
        return String(format: "%@ after %.1fh", prefix, hours)
    }

    // MARK: Pain

    private var painSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                panel {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Average pain")
                            .font(.auraFootnote)
                            .foregroundStyle(Theme.Palette.inkMuted)
                        Text("\(report.averagePain)/10")
                            .font(Theme.Font.outfit(.bold, 18))
                            .foregroundStyle(Theme.Palette.ink)
                        Text("Peak: \(report.peakPain)/10")
                            .font(.auraFootnote)
                            .foregroundStyle(Theme.Palette.inkMuted)
                    }
                }

                panel {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Duration breakdown")
                            .font(.auraFootnote)
                            .foregroundStyle(Theme.Palette.inkMuted)
                        VStack(spacing: 0) {
                            durationRow("Average", "\(report.averageDurationHours)h", isHeader: true)
                            durationRow("Longest", "\(report.longestDurationHours)h")
                            durationRow("Shortest", "\(report.shortestDurationHours)h")
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Radius.chip)
                                .stroke(Theme.Palette.border, lineWidth: 1)
                        )
                        .clipShape(.rect(cornerRadius: Theme.Radius.chip))
                    }
                }
            }

            painDistribution
        }
    }

    private func durationRow(_ label: String, _ value: String, isHeader: Bool = false) -> some View {
        HStack {
            Text(label)
                .font(.auraCaptionStrong)
                .foregroundStyle(Theme.Palette.ink)
            Spacer()
            Text(value)
                .font(.auraCaption)
                .foregroundStyle(Theme.Palette.inkMuted)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isHeader ? Theme.Palette.canvas : Theme.Palette.surface)
    }

    private var painDistribution: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pain distribution (episodes)")
                .font(.auraFootnoteStrong)
                .foregroundStyle(Theme.Palette.inkMuted)

            let distribution = report.painDistribution
            let peak = max(1, distribution.map(\.count).max() ?? 1)

            HStack(alignment: .bottom, spacing: 12) {
                ForEach(distribution, id: \.level) { entry in
                    VStack(spacing: 6) {
                        Capsule()
                            .fill(Theme.Palette.brand.opacity(0.35))
                            .frame(height: max(6, 30 * Double(entry.count) / Double(peak)))
                        Text("\(entry.level)")
                            .font(Theme.Font.sans(.regular, 11))
                            .foregroundStyle(Theme.Palette.inkMuted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 50, alignment: .bottom)
        }
    }

    // MARK: Symptoms

    private var symptomsSection: some View {
        panel {
            VStack(alignment: .leading, spacing: 8) {
                Text("Most common symptoms")
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkMuted)

                if report.symptomCounts.isEmpty {
                    Text("No symptoms recorded.")
                        .font(.auraCaption)
                        .foregroundStyle(Theme.Palette.inkMuted)
                } else {
                    VStack(spacing: 6) {
                        ForEach(report.symptomCounts.prefix(8), id: \.name) { entry in
                            HStack {
                                Text(entry.name)
                                    .font(.auraCaption)
                                    .foregroundStyle(Theme.Palette.ink)
                                Spacer()
                                Text("\(entry.count)")
                                    .font(.auraCaption)
                                    .foregroundStyle(Theme.Palette.inkMuted)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Medications

    private var medicationTable: some View {
        VStack(spacing: 0) {
            medicationRow("Medication", "Used", "Relief", "Effect", isHeader: true)
            if report.medicationRows.isEmpty {
                medicationRow("No medication recorded", "—", "—", "—")
            } else {
                ForEach(report.medicationRows) { row in
                    medicationRow(
                        row.name,
                        "\(row.used)",
                        row.averageReliefHours.map { String(format: "%.1fh", $0) } ?? "—",
                        row.effectiveness
                    )
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.chip)
                .stroke(Theme.Palette.border, lineWidth: 1)
        )
        .clipShape(.rect(cornerRadius: Theme.Radius.chip))
    }

    private func medicationRow(
        _ name: String,
        _ used: String,
        _ relief: String,
        _ effect: String,
        isHeader: Bool = false
    ) -> some View {
        let font: SwiftUI.Font = isHeader ? .auraCaptionStrong : .auraCaption
        return HStack(spacing: 8) {
            Text(name)
                .font(font)
                .foregroundStyle(Theme.Palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(used)
                .font(font)
                .foregroundStyle(isHeader ? Theme.Palette.ink : Theme.Palette.inkMuted)
                .frame(width: 40, alignment: .leading)
            Text(relief)
                .font(font)
                .foregroundStyle(isHeader ? Theme.Palette.ink : Theme.Palette.inkMuted)
                .frame(width: 52, alignment: .leading)
            Text(effect)
                .font(font)
                .foregroundStyle(isHeader ? Theme.Palette.ink : Theme.Palette.inkMuted)
                .frame(width: 68, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isHeader ? Theme.Palette.canvas : Theme.Palette.surface)
    }

    // MARK: Triggers & trends

    private var triggersSection: some View {
        VStack(spacing: 12) {
            panel {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Most frequent triggers")
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkMuted)
                    Text(report.triggerSummary)
                        .font(.auraCaption)
                        .foregroundStyle(Theme.Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            panel {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Physiological factors")
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkMuted)
                    Text(report.physiologicalSummary)
                        .font(.auraCaption)
                        .foregroundStyle(Theme.Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var trendsCard: some View {
        panel {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(report.insights, id: \.self) { line in
                    Text("• \(line)")
                        .font(.auraCaption)
                        .foregroundStyle(Theme.Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    /// Light grey inset panel used throughout the report body.
    private func panel<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Theme.Palette.canvas)
            .clipShape(.rect(cornerRadius: Theme.Radius.chip))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.chip)
                    .stroke(Theme.Palette.border, lineWidth: 1)
            )
    }
}
