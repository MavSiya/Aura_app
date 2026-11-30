import Foundation
import SwiftData

/// An acute migraine attack. Synced with `PUT /v1/episodes/{uuid}`.
/// Episodes are not model inputs themselves; they decide the daily
/// `migraine` value (see `EpisodeDayResolver`).
@Model
final class MigraineEpisode {
    @Attribute(.unique) var uuid: UUID
    var startedAt: Date
    var endedAt: Date?
    /// Peak pain on a 1–10 scale.
    var painLevel: Int
    var symptoms: [String]
    var location: String
    var reliefRaw: String
    var reliefAt: Date?
    var notes: String
    @Relationship(deleteRule: .cascade, inverse: \MedicationDose.episode)
    var medications: [MedicationDose]

    var updatedAt: Date
    var needsSync: Bool

    init(
        uuid: UUID = UUID(),
        startedAt: Date = .now,
        endedAt: Date? = nil,
        painLevel: Int = 5,
        symptoms: [String] = [],
        location: String = "",
        relief: PainRelief = .ongoing,
        reliefAt: Date? = nil,
        notes: String = ""
    ) {
        self.uuid = uuid
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.painLevel = painLevel
        self.symptoms = symptoms
        self.location = location
        self.reliefRaw = relief.rawValue
        self.reliefAt = reliefAt
        self.notes = notes
        self.medications = []
        self.updatedAt = .now
        self.needsSync = true
    }

    var relief: PainRelief {
        get { PainRelief(rawValue: reliefRaw) ?? .ongoing }
        set { reliefRaw = newValue.rawValue }
    }

    var isActive: Bool { endedAt == nil }

    /// Elapsed duration, measured to `endedAt` or to now while still active.
    var duration: TimeInterval {
        (endedAt ?? .now).timeIntervalSince(startedAt)
    }

    var durationHours: Int { max(0, Int(duration / 3600)) }

    /// Severity bucket driving the diary filter chips and colour coding.
    var severity: String {
        switch painLevel {
        case ...3: "Mild"
        case 4...6: "Moderate"
        default: "Severe"
        }
    }

    /// Every local day this episode touches. An ongoing episode runs through today.
    var dayKeys: [String] {
        LocalDay.keys(from: startedAt, through: endedAt ?? .now)
    }

    func touch() {
        updatedAt = .now
        needsSync = true
    }
}

/// A medication dose — either acute (on an episode) or preventative (on a check-in).
@Model
final class MedicationDose {
    var name: String
    var dosage: String
    var takenAt: Date
    /// True for daily preventatives, false for acute rescue medication.
    var isPreventative: Bool
    var episode: MigraineEpisode?
    var checkIn: DailyCheckIn?

    init(name: String, dosage: String = "", takenAt: Date = .now, isPreventative: Bool = false) {
        self.name = name
        self.dosage = dosage
        self.takenAt = takenAt
        self.isPreventative = isPreventative
    }
}
