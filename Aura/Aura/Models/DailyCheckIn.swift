import Foundation
import SwiftData

/// One diary day. This is the local cache of `PUT /v1/diary/{date}`.
///
/// Every input is optional: `nil` means "not logged", which the model treats
/// as unknown. Never replace a missing value with a default — sending 0 for
/// something the user didn't answer would tell the model "trigger absent".
@Model
final class DailyCheckIn {
    /// Local date, `YYYY-MM-DD`. One check-in per day.
    @Attribute(.unique) var dayKey: String
    /// Start of the local day, for sorting and display.
    var date: Date

    // MARK: Raw inputs (what the user entered)

    var sleepHours: Double?
    var stressRaw: Int?
    var waterCups: Int?
    var caffeineCups: Int?
    var tookPreventativeMeds: Bool
    @Relationship(deleteRule: .cascade, inverse: \MedicationDose.checkIn)
    var preventativeMeds: [MedicationDose]
    /// Food chips such as "Cheese" or "Wine".
    var foodTriggers: [String]
    var activityRaw: String?
    var nicotine: Bool?
    var cyclePhaseRaw: String?
    /// The user answered "No migraine today".
    var migraineConfirmedNone: Bool
    /// The server reported a migraine for this day without an episode we know of.
    var migraineReported: Bool
    /// Chip answers for standard triggers (`StandardTrigger.rawValue` → yes/no).
    /// An answer here overrides anything derived from the raw inputs.
    var explicitTriggers: [String: Bool]
    /// Answers for the user's custom triggers (`CustomTrigger.triggerID` → yes/no).
    var customTriggerValues: [String: Bool]
    /// Separate Cheese / Chocolate answers (`FoodItem.rawValue` → yes/no).
    /// Empty on entries made before the split, see `foodItems`.
    var foodItemAnswers: [String: Bool] = [:]
    /// How the weather answer was given, see `TriggerSource`.
    var weatherSourceRaw: String?
    /// Evidence text from the weather suggestion, e.g. "Pressure −7 hPa".
    var weatherSummary: String?

    // MARK: Model values (computed by `TriggerMapper` on save)

    /// Final 0/1 values sent to the server. Missing key = unknown.
    var modelTriggers: [String: Int]
    var triggerSources: [String: String]
    /// Daily migraine value: 1, 0 or `nil` (unknown). See `EpisodeDayResolver`.
    var migraineValue: Int?

    // MARK: Sync

    var updatedAt: Date
    var needsSync: Bool
    var serverUpdatedAt: Date?

    init(dayKey: String) {
        self.dayKey = dayKey
        self.date = LocalDay.date(from: dayKey) ?? Calendar.current.startOfDay(for: .now)
        self.tookPreventativeMeds = false
        self.preventativeMeds = []
        self.foodTriggers = []
        self.migraineConfirmedNone = false
        self.migraineReported = false
        self.explicitTriggers = [:]
        self.customTriggerValues = [:]
        self.modelTriggers = [:]
        self.triggerSources = [:]
        self.updatedAt = .now
        self.needsSync = true
    }

    var stress: StressLevel? {
        get { stressRaw.flatMap(StressLevel.init(rawValue:)) }
        set { stressRaw = newValue?.rawValue }
    }

    var activity: ActivityLevel? {
        get { activityRaw.flatMap(ActivityLevel.init(lenient:)) }
        set { activityRaw = newValue?.rawValue }
    }

    var cyclePhase: CyclePhase? {
        get { cyclePhaseRaw.flatMap(CyclePhase.init(lenient:)) }
        set { cyclePhaseRaw = newValue?.rawValue }
    }

    /// Cheese / Chocolate answers. Entries from before the split only have the
    /// combined `cheese_chocolate` answer (or an old Cheese / Chocolate food
    /// chip); its value is used for both foods.
    var foodItems: [FoodItem: Bool] {
        get {
            if !foodItemAnswers.isEmpty {
                return Dictionary(uniqueKeysWithValues: foodItemAnswers.compactMap { key, value in
                    FoodItem(rawValue: key).map { ($0, value) }
                })
            }
            if let legacy = explicitTriggers[FoodItem.modelTrigger.rawValue] {
                return [.cheese: legacy, .chocolate: legacy]
            }
            if !Set(foodTriggers).isDisjoint(with: TriggerMapper.cheeseChocolateFoods) {
                return [.cheese: true, .chocolate: true]
            }
            return [:]
        }
        set {
            foodItemAnswers = Dictionary(uniqueKeysWithValues: newValue.map { ($0.key.rawValue, $0.value) })
        }
    }

    var weatherSource: TriggerSource? {
        get { weatherSourceRaw.flatMap(TriggerSource.init(rawValue:)) }
        set { weatherSourceRaw = newValue?.rawValue }
    }

    /// Marks the day as changed so `SyncService` pushes it.
    func touch() {
        updatedAt = .now
        needsSync = true
    }
}
