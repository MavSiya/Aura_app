import Foundation

/// Simple, honest counts from the user's own diary: on the days a trigger
/// was present, how often was a migraine logged?
///
/// This is descriptive statistics, not the model, and an association is
/// not a cause. Only days where both the trigger and the migraine value are
/// known are counted — unknown is never treated as "no".
enum AssociationCalculator {

    /// One input day: known trigger values and the migraine value.
    struct Day {
        let triggers: [String: Int]
        let migraine: Int?
    }

    struct Association: Identifiable, Equatable {
        let triggerID: String
        /// Days with the trigger present (and migraine known).
        let presentDays: Int
        /// Of those, days with a migraine.
        let migraineDaysWhenPresent: Int
        /// Days with the trigger absent (and migraine known).
        let absentDays: Int
        let migraineDaysWhenAbsent: Int

        var id: String { triggerID }

        /// Share of trigger days that had a migraine, 0–100.
        var percentWhenPresent: Int {
            presentDays == 0 ? 0 : Int((Double(migraineDaysWhenPresent) / Double(presentDays) * 100).rounded())
        }

        /// How many times more often a migraine was logged with the trigger
        /// than without it. `nil` when there's nothing to compare against.
        var ratio: Double? {
            guard absentDays > 0, presentDays > 0, migraineDaysWhenAbsent > 0 else { return nil }
            let present = Double(migraineDaysWhenPresent) / Double(presentDays)
            let absent = Double(migraineDaysWhenAbsent) / Double(absentDays)
            return present / absent
        }
    }

    /// Triggers present on at least `minimumDays` days, strongest first.
    static func associations(_ days: [Day], minimumDays: Int = 3) -> [Association] {
        var ids = Set<String>()
        for day in days { ids.formUnion(day.triggers.keys) }

        return ids.compactMap { id -> Association? in
            var present = 0, presentHits = 0, absent = 0, absentHits = 0
            for day in days {
                guard let migraine = day.migraine, let value = day.triggers[id] else { continue }
                if value == 1 {
                    present += 1
                    presentHits += migraine
                } else {
                    absent += 1
                    absentHits += migraine
                }
            }
            guard present >= minimumDays else { return nil }
            return Association(
                triggerID: id,
                presentDays: present,
                migraineDaysWhenPresent: presentHits,
                absentDays: absent,
                migraineDaysWhenAbsent: absentHits
            )
        }
        .sorted { ($0.percentWhenPresent, $1.triggerID) > ($1.percentWhenPresent, $0.triggerID) }
    }
}

extension AssociationCalculator.Day {
    init(_ checkIn: DailyCheckIn) {
        // Cheese and chocolate are counted separately, not as the model's combined trigger.
        var triggers = checkIn.modelTriggers
        triggers[FoodItem.modelTrigger.rawValue] = nil
        for (item, value) in checkIn.foodItems { triggers[item.rawValue] = value ? 1 : 0 }
        self.init(triggers: triggers, migraine: checkIn.migraineValue)
    }
}
