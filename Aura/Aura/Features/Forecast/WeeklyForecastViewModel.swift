import Foundation
import Observation
import SwiftUI

/// The 7-day PAMP-7 forecast exactly as the server returned it.
///
/// Each day's probability is shown on its own — the days are never summed
/// or averaged into a "weekly" probability (they are not independent).
@MainActor
@Observable
final class WeeklyForecastViewModel {
    /// The day tapped in the 7-day outlook; `nil` falls back to the peak day.
    var selectedDayID: String?

    private let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    var forecast: ForecastDTO? { dependencies.forecast.forecast }
    var isStale: Bool { dependencies.forecast.isStale }
    var days: [ForecastDTO.Day] { forecast?.days ?? [] }
    var peak: ForecastDTO.Day? { forecast?.peak }

    var selectedDay: ForecastDTO.Day? {
        days.first { $0.id == selectedDayID } ?? peak
    }

    var selectedIsPeak: Bool { selectedDay?.id == peak?.id }

    func select(_ day: ForecastDTO.Day) {
        selectedDayID = day.id
    }

    func refresh() async {
        await dependencies.forecast.refresh()
    }

    var dateRange: String {
        guard let first = days.first, let last = days.last,
              let start = LocalDay.date(from: first.date), let end = LocalDay.date(from: last.date)
        else { return "" }
        let format = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return "\(start.formatted(format)) – \(end.formatted(format))"
    }

    /// The highest band of the week — a label, not a combined probability.
    var weekBand: RiskBand {
        peak?.band ?? .low
    }

    var statusSummary: String {
        let elevated = days.filter { $0.band != .low }.count
        guard elevated > 0 else {
            return "None of the next 7 days show elevated estimated risk. Keep up your current routine."
        }
        let drivers = raisingExplanations.prefix(2).map { $0.displayName.lowercased() }
        let because = drivers.isEmpty ? "your recent diary" : drivers.joined(separator: " and ")
        return "\(elevated) of the next 7 days show elevated estimated risk, mostly linked to \(because)."
    }

    var explanations: [ForecastDTO.Explanation] { forecast?.explanations ?? [] }

    private var raisingExplanations: [ForecastDTO.Explanation] {
        explanations.filter { $0.direction == .raises }
    }

    var customTriggers: [ForecastDTO.CustomTriggerStatus] { forecast?.customTriggers ?? [] }

    func customTriggerName(_ status: ForecastDTO.CustomTriggerStatus) -> String {
        status.name ?? dependencies.store.customTrigger(id: status.id)?.name ?? StandardTrigger.label(for: status.id)
    }

    func customTriggerDetail(_ status: ForecastDTO.CustomTriggerStatus) -> String {
        switch status.status {
        case .active:
            return "Personal weight learned from your diary"
        case .learning:
            let present = status.present ?? 0
            let events = status.events ?? 0
            return "Learning — logged on \(present) day\(present == 1 ? "" : "s"), \(events) with a migraine"
        }
    }

    /// Practical advice for the triggers that raise the risk right now.
    var recommendations: [String] {
        let advice = raisingExplanations.compactMap { explanation -> String? in
            switch NumericInput(rawValue: explanation.trigger) {
            case .sleepHours?: "Keep close to your usual sleep schedule"
            case .stressLevel?: "Plan a short relaxation break"
            case nil: StandardTrigger(rawValue: explanation.trigger)?.advice
            }
        }
        let unique = advice.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        return unique.isEmpty
            ? ["Keep logging your daily check-in", "Stay hydrated throughout the day"]
            : Array(unique.prefix(3))
    }

    var forecastTriggerText: String {
        let names = raisingExplanations.prefix(2).map { $0.displayName.lowercased() }
        guard !names.isEmpty else {
            return "No single trigger stands out. Keep logging to sharpen this estimate."
        }
        return "Recent \(names.joined(separator: " and ")) contribute most to this estimate."
    }

    /// Advice is only shown from the Moderate band up; at Low risk there is nothing to act on.
    var bands: ForecastDTO.BandThresholds { forecast?.bands ?? .fixed }

    var showsRecommendations: Bool { (selectedDay?.band ?? .low) != .low }

    func icon(for explanation: ForecastDTO.Explanation) -> String {
        dependencies.store.triggerIcon(for: explanation.trigger)
    }
}

extension ForecastDTO.Explanation {
    var icon: String {
        NumericInput(rawValue: trigger)?.icon ?? StandardTrigger(rawValue: trigger)?.icon ?? "bolt"
    }

    /// e.g. "Strongly raises your estimated risk". Strength is said in words here
    /// (not "Low / High") so it can't be mistaken for a risk band.
    var detail: String {
        let verb = strength.adverb + (direction == .raises ? "raises" : "lowers")
        switch NumericInput(rawValue: trigger) {
        case .sleepHours?: return "Sleep vs. your usual \(verb) risk"
        case .stressLevel?: return "Stress vs. your usual \(verb) risk"
        case nil: return (verb.prefix(1).uppercased() + verb.dropFirst()) + " your estimated risk"
        }
    }

    /// Colour only shows the direction: red raises, green lowers.
    var tint: Color { direction == .raises ? Theme.Palette.high : Theme.Palette.low }
    var background: Color { direction == .raises ? Theme.Palette.highSoft : Theme.Palette.lowSoft }
}

extension ForecastDTO.Explanation.Strength {
    /// Filled bars of the 3-bar strength meter.
    var level: Int {
        switch self {
        case .low: 1
        case .medium: 2
        case .high: 3
        }
    }

    /// "strongly " / "" / "slightly ", placed before "raises" / "lowers".
    var adverb: String {
        switch self {
        case .low: "slightly "
        case .medium: ""
        case .high: "strongly "
        }
    }
}

extension StandardTrigger {
    /// A short preventive action for when this trigger raises the risk.
    var advice: String {
        switch self {
        case .sleepDeprivation: "Prioritize sleep tonight (target 7–8 hours)"
        case .oversleep: "Keep a regular wake-up time"
        case .stress, .emotionalChange: "Plan a short relaxation break"
        case .exercise: "Choose moderate rather than intense exercise"
        case .fatigue: "Schedule rest between demanding tasks"
        case .hormonalChange: "Take preventive medication as prescribed"
        case .weatherChange: "Stay hydrated and keep medication at hand"
        case .sunlight: "Wear sunglasses outdoors"
        case .noise: "Take breaks from noisy places"
        case .odor: "Avoid strong smells where you can"
        case .alcohol: "Skip alcohol for the next few days"
        case .fasting: "Eat regular meals — don't skip breakfast"
        case .overeating: "Keep meals moderate in size"
        case .cheeseChocolate: "Limit aged cheese and chocolate"
        case .caffeine: "Keep caffeine to 2 cups or fewer"
        case .smoking: "Cut down on smoking"
        case .traveling: "Keep your routine while travelling"
        }
    }
}
