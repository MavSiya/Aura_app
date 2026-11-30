import Foundation
import Observation
import SwiftUI

/// Logs a new migraine episode or edits an existing one.
///
/// An episode decides the `migraine` value of every day it touches, so on
/// save every date in the old *and* new range is re-sent to the server
/// (a shortened episode must clear the days it no longer covers).
@MainActor
@Observable
final class MigraineEntryViewModel {
    /// A medication row being edited.
    struct DoseDraft: Identifiable {
        let id = UUID()
        var name: String
        var dosage: String
        var takenAt: Date
    }

    static let symptomOptions = [
        "Aura", "Nausea", "Light Sensitivity", "Sound Sensitivity",
        "Neck Pain", "Visual Disturbances", "Vomiting", "Dizziness"
    ]
    static let locationOptions = [
        "Left temple", "Right temple", "Left side", "Right side",
        "Forehead", "Bilateral", "Behind the eyes"
    ]

    var startedAt = Date.now
    var painLevel = 7
    var symptoms: Set<String> = []
    var location = ""
    var relief: PainRelief = .ongoing
    var reliefAt = Date.now
    var doses: [DoseDraft] = []

    let episode: MigraineEpisode?
    private let dependencies: AppDependencies

    /// `startDate` sets the start of a new episode logged for a past day; such
    /// an episode starts as resolved so it doesn't run on through today.
    init(dependencies: AppDependencies, episode: MigraineEpisode?, startDate: Date? = nil) {
        self.dependencies = dependencies
        self.episode = episode
        guard let episode else {
            if let startDate {
                startedAt = startDate
                if !Calendar.current.isDateInToday(startDate) {
                    relief = .resolved
                    reliefAt = startDate.addingTimeInterval(4 * 3600)
                }
            }
            return
        }
        startedAt = episode.startedAt
        painLevel = episode.painLevel
        symptoms = Set(episode.symptoms)
        location = episode.location
        relief = episode.relief
        reliefAt = episode.reliefAt ?? .now
        doses = episode.medications
            .filter { !$0.isPreventative }
            .map { DoseDraft(name: $0.name, dosage: $0.dosage, takenAt: $0.takenAt) }
    }

    var title: String { episode == nil ? "Log Episode" : (episode?.isActive == true ? "Active Episode" : "Edit Episode") }
    var isActive: Bool { episode?.isActive == true }

    var painDescriptor: String {
        switch painLevel {
        case ...3: "Mild Pain"
        case 4...6: "Moderate Pain"
        case 7...8: "Severe Pain"
        default: "Unbearable"
        }
    }

    var painTint: Color {
        switch painLevel {
        case ...3: Theme.Palette.low
        case 4...6: Theme.Palette.moderate
        default: Theme.Palette.high
        }
    }

    func toggleSymptom(_ symptom: String) {
        if symptoms.contains(symptom) { symptoms.remove(symptom) } else { symptoms.insert(symptom) }
    }

    func selectLocation(_ option: String) {
        location = location == option ? "" : option
    }

    func toggleRelief(_ option: PainRelief) {
        relief = relief == option ? .ongoing : option
    }

    func addDose() {
        doses.append(DoseDraft(name: "", dosage: "", takenAt: .now))
    }

    func removeDose(_ id: UUID) {
        doses.removeAll { $0.id == id }
    }

    func save(endEpisode: Bool) {
        let store = dependencies.store
        let oldDays = episode?.dayKeys ?? []
        let target = episode ?? {
            let new = MigraineEpisode(startedAt: startedAt)
            store.context.insert(new)
            return new
        }()

        target.startedAt = startedAt
        target.painLevel = painLevel
        target.symptoms = symptoms.sorted()
        target.location = location
        target.relief = relief
        target.reliefAt = relief == .ongoing ? nil : reliefAt

        for existing in target.medications { store.context.delete(existing) }
        target.medications = doses
            .filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { draft in
                let dose = MedicationDose(name: draft.name, dosage: draft.dosage, takenAt: draft.takenAt)
                store.context.insert(dose)
                return dose
            }

        if endEpisode || relief == .resolved {
            target.endedAt = max(relief == .resolved ? reliefAt : .now, startedAt)
        }
        target.touch()

        // Re-send every day the episode covered before or covers now.
        for dayKey in Set(oldDays).union(target.dayKeys) {
            store.checkInOrCreate(for: dayKey).touch()
        }
        store.reconcileMigraineDays()
        store.save()
        dependencies.sync.requestSync()
    }
}
