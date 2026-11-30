import Foundation

/// Turns what the user entered on the check-in form into the 0/1/unknown
/// trigger values the PAMP-7 model expects.
///
/// This is the single place where app inputs meet the model contract.
/// Rules (PLAN.md §3.2):
/// - sleep < 6 h → `sleep_deprivation`, sleep > 9 h → `oversleep`
/// - stress ≥ Tense → `stress`
/// - caffeine > 2 cups → `caffeine`
/// - Cheese and Chocolate are answered separately; `cheese_chocolate` = 1 if
///   either is Yes, 0 if both are No, unknown otherwise. Wine / Alcohol chip → `alcohol`
/// - activity Intense → `exercise` (Moderate stays unknown unless the user answers)
/// - Menstruation, PMS or Ovulation → `hormonal_change`
/// - nicotine → `smoking`
/// - water < 4 cups → custom trigger `dehydration`
/// - everything else only comes from the tri-state chips
///
/// A chip answer (`explicit`) always wins over a derived value. An input the
/// user didn't fill in gives *no* value — never a 0.
enum TriggerMapper {

    /// Everything the mapper needs from one day.
    struct Input {
        var sleepHours: Double?
        var stress: StressLevel?
        var waterCups: Int?
        var caffeineCups: Int?
        var foods: Set<String> = []
        /// Separate Cheese / Chocolate answers.
        var foodItems: [FoodItem: Bool] = [:]
        var activity: ActivityLevel?
        var nicotine: Bool?
        var cyclePhase: CyclePhase?
        /// Chip answers for standard triggers.
        var explicit: [StandardTrigger: Bool] = [:]
        /// How the weather answer was given (defaults to manual).
        var weatherSource: TriggerSource?
        /// Answers for user-defined custom triggers.
        var custom: [String: Bool] = [:]
        /// ID of the built-in dehydration trigger, once it exists.
        var dehydrationTriggerID: String?
    }

    struct Output: Equatable {
        /// Known values only. A missing key means "unknown".
        var triggers: [String: Int] = [:]
        var sources: [String: String] = [:]
    }

    /// Food chips that count as each model trigger.
    static let cheeseChocolateFoods: Set<String> = ["Cheese", "Chocolate"]
    static let alcoholFoods: Set<String> = ["Wine", "Alcohol"]

    static func map(_ input: Input) -> Output {
        var output = Output()

        func set(_ id: String, _ value: Bool?, _ source: TriggerSource) {
            guard let value else { return }
            output.triggers[id] = value ? 1 : 0
            output.sources[id] = source.rawValue
        }

        // 1. Values derived from the raw inputs.
        for trigger in StandardTrigger.allCases {
            set(trigger.rawValue, derivedValue(for: trigger, input), .derived)
        }
        if let id = input.dehydrationTriggerID, let water = input.waterCups {
            set(id, water < 4, .derived)
        }

        // 2. Chip answers override anything derived.
        for (trigger, value) in input.explicit {
            let source = trigger == .weatherChange ? (input.weatherSource ?? .manual) : .manual
            set(trigger.rawValue, value, source)
        }
        for (id, value) in input.custom {
            set(id, value, .manual)
        }
        return output
    }

    /// What the raw inputs say about one trigger, or `nil` if they say nothing.
    static func derivedValue(for trigger: StandardTrigger, _ input: Input) -> Bool? {
        switch trigger {
        case .sleepDeprivation:
            return input.sleepHours.map { $0 < 6 }
        case .oversleep:
            return input.sleepHours.map { $0 > 9 }
        case .stress:
            return input.stress.map { $0.rawValue >= StressLevel.tense.rawValue }
        case .caffeine:
            return input.caffeineCups.map { $0 > 2 }
        case .cheeseChocolate:
            // Either food is Yes → Yes; both No → No; otherwise unknown.
            // An old food chip only ever says "yes".
            if !input.foods.isDisjoint(with: cheeseChocolateFoods) { return true }
            let answers = FoodItem.allCases.map { input.foodItems[$0] }
            if answers.contains(true) { return true }
            return answers.allSatisfy { $0 == false } ? false : nil
        case .alcohol:
            return input.foods.isDisjoint(with: alcoholFoods) ? nil : true
        case .exercise:
            guard let activity = input.activity, activity != .moderate else { return nil }
            return activity == .intense
        case .hormonalChange:
            return input.cyclePhase.map { $0 != .luteal }
        case .smoking:
            return input.nicotine
        default:
            return nil
        }
    }

    /// The value a chip should show: the user's answer, else the derived value.
    static func effectiveValue(for trigger: StandardTrigger, _ input: Input) -> Bool? {
        input.explicit[trigger] ?? derivedValue(for: trigger, input)
    }
}
