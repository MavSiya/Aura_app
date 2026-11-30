import Foundation

/// The 18 standard triggers the PAMP-7 model was trained on.
///
/// The raw value is the exact ID the server and the model expect — never
/// rename it. `label` and `icon` are only for display.
enum StandardTrigger: String, CaseIterable, Identifiable, Codable, Sendable {
    case stress
    case oversleep
    case sleepDeprivation = "sleep_deprivation"
    case exercise
    case fatigue
    case hormonalChange = "hormonal_change"
    case emotionalChange = "emotional_change"
    case weatherChange = "weather_change"
    case sunlight
    case noise
    case odor
    case alcohol
    case fasting
    case overeating
    case cheeseChocolate = "cheese_chocolate"
    case caffeine
    case smoking
    case traveling

    var id: String { rawValue }

    var label: String {
        switch self {
        case .stress: "Stress"
        case .oversleep: "Oversleeping"
        case .sleepDeprivation: "Sleep deprivation"
        case .exercise: "Exercise"
        case .fatigue: "Fatigue"
        case .hormonalChange: "Hormonal change"
        case .emotionalChange: "Emotional change"
        case .weatherChange: "Weather change"
        case .sunlight: "Bright sunlight"
        case .noise: "Noise"
        case .odor: "Strong odor"
        case .alcohol: "Alcohol"
        case .fasting: "Skipped meals"
        case .overeating: "Overeating"
        case .cheeseChocolate: "Cheese / chocolate"
        case .caffeine: "Caffeine"
        case .smoking: "Smoking"
        case .traveling: "Traveling"
        }
    }

    var icon: String {
        switch self {
        case .stress: "brain.head.profile"
        case .oversleep, .sleepDeprivation: "moon.stars"
        case .exercise: "figure.run"
        case .fatigue: "battery.25"
        case .hormonalChange: "calendar.badge.clock"
        case .emotionalChange: "heart"
        case .weatherChange: "cloud.bolt"
        case .sunlight: "sun.max"
        case .noise: "speaker.wave.3"
        case .odor: "wind"
        case .alcohol: "wineglass"
        case .fasting: "fork.knife"
        case .overeating: "takeoutbag.and.cup.and.straw"
        case .cheeseChocolate: "birthday.cake"
        case .caffeine: "cup.and.saucer"
        case .smoking: "smoke"
        case .traveling: "airplane"
        }
    }

    /// True for the user's own triggers: not a model trigger, numeric input or food item.
    static func isCustom(_ id: String) -> Bool {
        StandardTrigger(rawValue: id) == nil && NumericInput(rawValue: id) == nil && FoodItem(rawValue: id) == nil
    }

    /// Display label for any trigger ID, including ones the app doesn't know.
    static func label(for id: String) -> String {
        StandardTrigger(rawValue: id)?.label ?? FoodItem(rawValue: id)?.label
            ?? id.replacingOccurrences(of: "_", with: " ").capitalized
    }

    static let allIDs: Set<String> = Set(allCases.map(\.rawValue))
}

/// Foods the check-in asks about separately although the model only knows
/// the combined `cheese_chocolate` trigger. The model gets
/// `cheese_chocolate = 1` if either is Yes, `0` only if both are No,
/// and no value otherwise (see `TriggerMapper`).
enum FoodItem: String, CaseIterable, Identifiable, Codable, Sendable {
    case cheese
    case chocolate

    var id: String { rawValue }

    var label: String {
        switch self {
        case .cheese: "Cheese"
        case .chocolate: "Chocolate"
        }
    }

    var icon: String {
        switch self {
        case .cheese: "triangle.lefthalf.filled"
        case .chocolate: "square.grid.3x3.square"
        }
    }

    /// The model trigger both answers feed into.
    static let modelTrigger = StandardTrigger.cheeseChocolate
}

/// The built-in custom trigger the app derives from water intake (< 4 cups).
/// It is not one of the 18 standard triggers, so the model learns it per user.
enum BuiltInTrigger {
    static let dehydrationID = "dehydration"
    static let dehydrationName = "Dehydration"
}

/// Exact values the personal model (v16) can learn from, next to the binary
/// triggers. The raw value is the ID in `raw` and in forecast explanations.
enum NumericInput: String, CaseIterable, Sendable {
    case sleepHours = "sleep_hours"
    case stressLevel = "stress_level"

    var label: String {
        switch self {
        case .sleepHours: "Sleep hours"
        case .stressLevel: "Stress level"
        }
    }

    var icon: String {
        switch self {
        case .sleepHours: "bed.double"
        case .stressLevel: "gauge.with.dots.needle.67percent"
        }
    }
}
