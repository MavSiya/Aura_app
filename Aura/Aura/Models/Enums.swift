import Foundation

// MARK: - Check-in inputs

enum StressLevel: Int, Codable, CaseIterable, Identifiable {
    case calm = 0, relaxed, neutral, tense, overwhelmed
    var id: Int { rawValue }

    /// SF Symbol for the daily check-in scale (emoji don't render on every simulator).
    var symbol: String {
        switch self {
        case .calm: "leaf.fill"
        case .relaxed: "sun.max.fill"
        case .neutral: "equal.circle.fill"
        case .tense: "bolt.fill"
        case .overwhelmed: "tornado"
        }
    }

    var label: String {
        switch self {
        case .calm: "Calm"
        case .relaxed: "Relaxed"
        case .neutral: "Neutral"
        case .tense: "Tense"
        case .overwhelmed: "Overwhelmed"
        }
    }

    /// Coarse label shown on the dashboard tiles.
    var summary: String {
        switch self {
        case .calm, .relaxed: "Low"
        case .neutral: "Moderate"
        case .tense, .overwhelmed: "High"
        }
    }
}

enum ActivityLevel: String, Codable, CaseIterable, Identifiable {
    case none = "None", light = "Light", moderate = "Moderate", intense = "Intense"
    var id: String { rawValue }

    /// Case-insensitive, so "light" from the seeded demo diary restores too.
    init?(lenient raw: String) {
        guard let match = Self.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(raw) == .orderedSame })
        else { return nil }
        self = match
    }
}

enum CyclePhase: String, Codable, CaseIterable, Identifiable {
    case menstruation = "Menstruation", ovulation = "Ovulation"
    case luteal = "Luteal Phase", pms = "PMS"
    var id: String { rawValue }

    init?(lenient raw: String) {
        guard let match = Self.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(raw) == .orderedSame })
        else { return nil }
        self = match
    }
}

enum PainRelief: String, Codable {
    case ongoing, improved, resolved
}

enum TriggerCategory: String, Codable, CaseIterable, Identifiable {
    case food = "Food", environment = "Environment", lifestyle = "Lifestyle"
    case hormonal = "Hormonal", other = "Other"
    var id: String { rawValue }
}

// MARK: - Forecast

/// Risk band as computed by the server: Low < 10 %, Moderate 10–25 %, High ≥ 25 %, or
/// boundaries scaled to the user's usual migraine rate (`ForecastDTO.bands`).
/// The app never computes bands itself, so the PDF and the screens always agree.
enum RiskBand: String, Codable, Sendable {
    case low, moderate, high

    /// Uppercase label shown inside the gauge and on pills.
    var title: String {
        switch self {
        case .low: "LOW RISK"
        case .moderate: "MODERATE RISK"
        case .high: "HIGH RISK"
        }
    }

    /// Short label, e.g. "Low".
    var shortTitle: String {
        switch self {
        case .low: "Low"
        case .moderate: "Moderate"
        case .high: "High"
        }
    }
}

/// Where a trigger value in the diary came from. Sent to the server in `sources`.
enum TriggerSource: String, Codable, Sendable {
    /// Calculated from another input (e.g. sleep hours → sleep deprivation).
    case derived
    /// Set by the user on a chip.
    case manual
    /// Weather suggestion accepted with "OK".
    case autoConfirmed = "auto_confirmed"
    /// Weather suggestion changed by the user.
    case autoEdited = "auto_edited"
}
