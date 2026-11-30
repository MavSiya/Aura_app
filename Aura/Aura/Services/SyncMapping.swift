import Foundation
import SwiftData

// Conversions between the SwiftData cache and the API DTOs.

// MARK: - Diary

extension DailyCheckIn {
    var raw: CheckInRawDTO {
        CheckInRawDTO(
            sleepHours: sleepHours,
            stressLevel: stressRaw,
            waterCups: waterCups,
            caffeineCups: caffeineCups,
            tookPreventative: tookPreventativeMeds,
            preventativeMeds: preventativeMeds.map { PreventativeMedDTO(name: $0.name, dosage: $0.dosage) },
            foodTriggers: foodTriggers,
            activity: activityRaw,
            nicotine: nicotine,
            cyclePhase: cyclePhaseRaw,
            noMigraineConfirmed: migraineConfirmedNone,
            explicitTriggers: explicitTriggers.merging(customTriggerValues) { current, _ in current },
            foodItems: foodItemAnswers.isEmpty ? nil : foodItemAnswers,
            weatherSummary: weatherSummary
        )
    }

    var request: DiaryEntryRequest {
        DiaryEntryRequest(
            migraine: migraineValue,
            triggers: modelTriggers,
            sources: triggerSources,
            raw: raw,
            clientUpdatedAt: APITimestamp.string(from: updatedAt)
        )
    }

    /// Overwrites the local copy with the server's version.
    func apply(_ entry: DiaryEntryDTO, coveredDays: Set<String>, context: ModelContext) {
        let raw = entry.raw ?? CheckInRawDTO()
        let known = entry.knownTriggers

        sleepHours = raw.sleepHours
        stressRaw = raw.stressLevel
        waterCups = raw.waterCups
        caffeineCups = raw.caffeineCups
        tookPreventativeMeds = raw.tookPreventative ?? false
        foodTriggers = raw.foodTriggers ?? []
        activityRaw = raw.activity
        nicotine = raw.nicotine
        cyclePhaseRaw = raw.cyclePhase
        weatherSummary = raw.weatherSummary
        weatherSourceRaw = entry.sources?[StandardTrigger.weatherChange.rawValue]

        for dose in preventativeMeds { context.delete(dose) }
        preventativeMeds = (raw.preventativeMeds ?? []).map {
            let dose = MedicationDose(name: $0.name, dosage: $0.dosage, takenAt: date, isPreventative: true)
            context.insert(dose)
            return dose
        }

        // Which values were chip answers? Entries written by this app say so in
        // `raw.explicit_triggers`; for others (e.g. the seeded demo diary) we
        // treat every known value as an answer so nothing gets lost.
        let answers = raw.explicitTriggers ?? known.mapValues { $0 == 1 }
        explicitTriggers = answers.filter { StandardTrigger.allIDs.contains($0.key) }
        // Before the split only `cheese_chocolate` existed; `foodItems` then
        // reads that answer for both foods.
        foodItemAnswers = raw.foodItems ?? [:]
        if !foodItemAnswers.isEmpty { explicitTriggers[FoodItem.modelTrigger.rawValue] = nil }
        customTriggerValues = answers.filter {
            !StandardTrigger.allIDs.contains($0.key) && $0.key != BuiltInTrigger.dehydrationID
        }

        modelTriggers = known
        triggerSources = entry.sources ?? [:]

        migraineConfirmedNone = raw.noMigraineConfirmed ?? (entry.migraine == 0)
        migraineReported = entry.migraine == 1 && !coveredDays.contains(dayKey)
        migraineValue = entry.migraine

        updatedAt = entry.clientUpdatedAt.flatMap(APITimestamp.date(from:)) ?? .now
        serverUpdatedAt = entry.serverUpdatedAt.flatMap(APITimestamp.date(from:)) ?? .now
        needsSync = false
    }
}

// MARK: - Episodes

extension MigraineEpisode {
    var request: EpisodeRequest {
        EpisodeRequest(
            startedAt: APITimestamp.string(from: startedAt),
            endedAt: endedAt.map(APITimestamp.string(from:)),
            pain: painLevel,
            symptoms: symptoms,
            location: location,
            relief: reliefRaw,
            reliefAt: reliefAt.map(APITimestamp.string(from:)),
            notes: notes,
            meds: medications.map {
                MedicationDTO(
                    name: $0.name,
                    dosage: $0.dosage,
                    takenAt: APITimestamp.string(from: $0.takenAt),
                    isPreventative: $0.isPreventative
                )
            },
            clientUpdatedAt: APITimestamp.string(from: updatedAt)
        )
    }

    func apply(_ dto: EpisodeDTO, context: ModelContext) {
        startedAt = APITimestamp.date(from: dto.startedAt) ?? startedAt
        endedAt = dto.endedAt.flatMap(APITimestamp.date(from:))
        painLevel = dto.pain ?? painLevel
        symptoms = dto.symptoms ?? []
        location = dto.location ?? ""
        reliefRaw = dto.relief ?? PainRelief.ongoing.rawValue
        reliefAt = dto.reliefAt.flatMap(APITimestamp.date(from:))
        notes = dto.notes ?? ""

        for dose in medications { context.delete(dose) }
        medications = (dto.meds ?? []).map {
            let dose = MedicationDose(
                name: $0.name,
                dosage: $0.dosage ?? "",
                takenAt: $0.takenAt.flatMap(APITimestamp.date(from:)) ?? startedAt,
                isPreventative: $0.isPreventative ?? false
            )
            context.insert(dose)
            return dose
        }
        needsSync = false
    }
}

// MARK: - Custom triggers

extension CustomTrigger {
    var createRequest: CreateTriggerRequest {
        CreateTriggerRequest(id: triggerID, name: name, category: categoryRaw, icon: iconName)
    }

    var updateRequest: UpdateTriggerRequest {
        UpdateTriggerRequest(name: name, category: categoryRaw, icon: iconName, archived: archived)
    }

    func apply(_ dto: TriggerDTO) {
        name = dto.name
        if let category = dto.category { categoryRaw = category }
        if let icon = dto.icon { iconName = icon }
        archived = dto.archived ?? false
        existsOnServer = true
        needsSync = false
    }
}

// MARK: - Profile

extension UserProfile {
    /// The `profile` object for `PATCH /v1/me`.
    var dto: ProfileDTO {
        ProfileDTO(
            fullName: fullName.isEmpty ? nil : fullName,
            email: email.isEmpty ? nil : email,
            dateOfBirth: dateOfBirth.map(LocalDay.key(for:)),
            sex: sex.isEmpty ? nil : sex,
            heightCM: heightCM > 0 ? heightCM : nil,
            weightKG: weightKG > 0 ? weightKG : nil,
            migraineFrequency: migraineFrequency.isEmpty ? nil : migraineFrequency,
            knownTriggers: knownTriggers,
            auraTypes: auraTypes,
            personalBands: personalBandsEnabled
        )
    }

    func apply(_ dto: ProfileDTO) {
        if let value = dto.fullName { fullName = value }
        if let value = dto.email { email = value }
        if let value = dto.dateOfBirth { dateOfBirth = LocalDay.date(from: value) }
        if let value = dto.sex { sex = value }
        if let value = dto.heightCM { heightCM = value }
        if let value = dto.weightKG { weightKG = value }
        if let value = dto.migraineFrequency { migraineFrequency = value }
        if let value = dto.knownTriggers { knownTriggers = value }
        if let value = dto.auraTypes { auraTypes = value }
        if let value = dto.personalBands { personalBandsEnabled = value }
    }
}
