import Foundation
import Observation
import SwiftData

/// The on-device cache (SwiftData). ViewModels read and write through here
/// instead of touching `ModelContext` directly.
///
/// The server is the source of truth; this store only keeps a copy for
/// offline use plus an outbox (`needsSync` flags and `PendingDeletion`).
/// `revision` increases after every change, so screens know when to reload.
@MainActor
@Observable
final class LocalStore {
    @ObservationIgnored let context: ModelContext

    /// Bumped on every save. Views use `.task(id: store.revision)` to reload.
    private(set) var revision = 0

    init(context: ModelContext) {
        self.context = context
    }

    // MARK: Reads

    func profile() -> UserProfile? {
        (try? context.fetch(FetchDescriptor<UserProfile>()))?.first
    }

    func profileOrCreate() -> UserProfile {
        if let profile = profile() { return profile }
        let profile = UserProfile()
        context.insert(profile)
        return profile
    }

    /// Newest first.
    func checkIns() -> [DailyCheckIn] {
        let descriptor = FetchDescriptor<DailyCheckIn>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    func checkIn(for dayKey: String) -> DailyCheckIn? {
        var descriptor = FetchDescriptor<DailyCheckIn>(predicate: #Predicate { $0.dayKey == dayKey })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    func checkInOrCreate(for dayKey: String) -> DailyCheckIn {
        if let existing = checkIn(for: dayKey) { return existing }
        let checkIn = DailyCheckIn(dayKey: dayKey)
        context.insert(checkIn)
        return checkIn
    }

    /// Newest first.
    func episodes() -> [MigraineEpisode] {
        let descriptor = FetchDescriptor<MigraineEpisode>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    func episode(uuid: UUID) -> MigraineEpisode? {
        var descriptor = FetchDescriptor<MigraineEpisode>(predicate: #Predicate { $0.uuid == uuid })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    func activeEpisode() -> MigraineEpisode? {
        episodes().first { $0.isActive }
    }

    /// Non-archived custom triggers, oldest first.
    func customTriggers(includeBuiltIn: Bool = false) -> [CustomTrigger] {
        let descriptor = FetchDescriptor<CustomTrigger>(sortBy: [SortDescriptor(\.createdAt)])
        let all = (try? context.fetch(descriptor)) ?? []
        return all.filter { !$0.archived && (includeBuiltIn || !$0.isBuiltIn) }
    }

    /// Icon for any trigger ID; custom triggers use the icon the user picked.
    func triggerIcon(for id: String) -> String {
        NumericInput(rawValue: id)?.icon ?? StandardTrigger(rawValue: id)?.icon
            ?? FoodItem(rawValue: id)?.icon ?? customTrigger(id: id)?.iconName ?? "bolt"
    }

    func customTrigger(id: String) -> CustomTrigger? {
        var descriptor = FetchDescriptor<CustomTrigger>(predicate: #Predicate { $0.triggerID == id })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    func snapshot(kind: String) -> ForecastSnapshot? {
        var descriptor = FetchDescriptor<ForecastSnapshot>(predicate: #Predicate { $0.kind == kind })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    func pendingDeletions() -> [PendingDeletion] {
        let descriptor = FetchDescriptor<PendingDeletion>(sortBy: [SortDescriptor(\.createdAt)])
        return (try? context.fetch(descriptor)) ?? []
    }

    // MARK: Writes

    /// Saves the context and tells observers that data changed.
    func save() {
        try? context.save()
        revision += 1
    }

    /// Creates the built-in "dehydration" custom trigger the first time.
    func ensureBuiltInTriggers() {
        guard customTrigger(id: BuiltInTrigger.dehydrationID) == nil else { return }
        context.insert(CustomTrigger(
            triggerID: BuiltInTrigger.dehydrationID,
            name: BuiltInTrigger.dehydrationName,
            category: .lifestyle,
            iconName: "drop",
            showsInQuickTriggers: false,
            isBuiltIn: true
        ))
        save()
    }

    /// Recomputes the model values of a check-in from its raw inputs.
    func recomputeModelValues(for checkIn: DailyCheckIn) {
        var input = checkIn.mapperInput
        input.dehydrationTriggerID = customTrigger(id: BuiltInTrigger.dehydrationID)?.triggerID
        let output = TriggerMapper.map(input)
        checkIn.modelTriggers = output.triggers
        checkIn.triggerSources = output.sources
    }

    /// Keeps every day's `migraine` value in line with the episodes.
    ///
    /// Run after an episode is saved or deleted, and before each sync (an
    /// ongoing episode reaches a new day at midnight). Days that change are
    /// marked for upload; days covered by an episode get a check-in if they
    /// don't have one yet.
    func reconcileMigraineDays() {
        let covered = EpisodeDayResolver.coveredDays(episodes())
        for dayKey in covered where checkIn(for: dayKey) == nil {
            context.insert(DailyCheckIn(dayKey: dayKey))
        }
        for checkIn in checkIns() {
            let value = EpisodeDayResolver.migraineValue(
                dayKey: checkIn.dayKey,
                coveredDays: covered,
                confirmedNone: checkIn.migraineConfirmedNone,
                reportedByServer: checkIn.migraineReported
            )
            if value != checkIn.migraineValue {
                checkIn.migraineValue = value
                checkIn.touch()
            }
        }
    }

    func deleteEpisode(_ episode: MigraineEpisode) {
        context.insert(PendingDeletion(kind: .episode, key: episode.uuid.uuidString.lowercased()))
        context.delete(episode)
        reconcileMigraineDays()
        save()
    }

    /// Removes every episode and check-in, here and (via the outbox) on the server.
    func clearHistory() {
        for episode in episodes() {
            context.insert(PendingDeletion(kind: .episode, key: episode.uuid.uuidString.lowercased()))
            context.delete(episode)
        }
        for checkIn in checkIns() {
            context.insert(PendingDeletion(kind: .diary, key: checkIn.dayKey))
            context.delete(checkIn)
        }
        save()
    }

    /// Wipes the whole cache — used on sign-out and account deletion.
    func wipeAll() {
        try? context.delete(model: MedicationDose.self)
        try? context.delete(model: MigraineEpisode.self)
        try? context.delete(model: DailyCheckIn.self)
        try? context.delete(model: CustomTrigger.self)
        try? context.delete(model: UserProfile.self)
        try? context.delete(model: ForecastSnapshot.self)
        try? context.delete(model: PendingDeletion.self)
        save()
    }
}

extension DailyCheckIn {
    /// The check-in's raw inputs in the form `TriggerMapper` expects.
    var mapperInput: TriggerMapper.Input {
        var explicit: [StandardTrigger: Bool] = [:]
        for (id, value) in explicitTriggers {
            if let trigger = StandardTrigger(rawValue: id) { explicit[trigger] = value }
        }
        // The combined answer now comes from the two food answers (legacy included).
        explicit[FoodItem.modelTrigger] = nil
        return TriggerMapper.Input(
            sleepHours: sleepHours,
            stress: stress,
            waterCups: waterCups,
            caffeineCups: caffeineCups,
            foods: Set(foodTriggers).subtracting(TriggerMapper.cheeseChocolateFoods),
            foodItems: foodItems,
            activity: activity,
            nicotine: nicotine,
            cyclePhase: cyclePhase,
            explicit: explicit,
            weatherSource: weatherSource,
            custom: customTriggerValues
        )
    }
}
