import Foundation

// Codable mirrors of the backend JSON (see SERVER_DESIGN.md §6).
// Keys are mapped explicitly with `CodingKeys` instead of a snake-case
// strategy, because a strategy would also rewrite trigger IDs used as
// dictionary keys (`sleep_deprivation` → `sleepDeprivation`).

// MARK: - Users

struct CreateUserRequest: Encodable, Sendable {
    let displayName: String?
    let timezone: String

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case timezone
    }
}

struct CreateUserResponse: Decodable, Sendable {
    let userID: String

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
    }
}

/// Free-form profile stored on the server as JSON.
struct ProfileDTO: Codable, Sendable {
    var fullName: String?
    var email: String?
    var dateOfBirth: String?
    var sex: String?
    var heightCM: Double?
    var weightKG: Double?
    var migraineFrequency: String?
    var knownTriggers: [String]?
    var auraTypes: [String]?
    /// Scale the Low / High boundaries to the user's usual migraine rate (default on).
    var personalBands: Bool?

    enum CodingKeys: String, CodingKey {
        case fullName = "full_name"
        case email
        case dateOfBirth = "date_of_birth"
        case sex
        case heightCM = "height_cm"
        case weightKG = "weight_kg"
        case migraineFrequency = "migraine_frequency"
        case knownTriggers = "known_triggers"
        case auraTypes = "aura_types"
        case personalBands = "personal_bands"
    }
}

struct UpdateMeRequest: Encodable, Sendable {
    var displayName: String?
    var timezone: String?
    var latitude: Double?
    var longitude: Double?
    var profile: ProfileDTO?

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case timezone, latitude, longitude, profile
    }

    /// Only send the fields that are set.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(displayName, forKey: .displayName)
        try container.encodeIfPresent(timezone, forKey: .timezone)
        try container.encodeIfPresent(latitude, forKey: .latitude)
        try container.encodeIfPresent(longitude, forKey: .longitude)
        try container.encodeIfPresent(profile, forKey: .profile)
    }
}

struct MeResponse: Decodable, Sendable {
    let userID: String
    let displayName: String?
    let timezone: String?
    let hasLocation: Bool?
    let profile: ProfileDTO?

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case displayName = "display_name"
        case timezone
        case hasLocation = "has_location"
        case profile
    }
}

// MARK: - Diary

/// Rich app inputs kept next to the model values, so the UI and the PDF can
/// show "6.5 h sleep" instead of just "sleep_deprivation: 0".
struct CheckInRawDTO: Codable, Sendable {
    var sleepHours: Double?
    var stressLevel: Int?
    var waterCups: Int?
    var caffeineCups: Int?
    var tookPreventative: Bool?
    var preventativeMeds: [PreventativeMedDTO]?
    var foodTriggers: [String]?
    var activity: String?
    var nicotine: Bool?
    var cyclePhase: String?
    var noMigraineConfirmed: Bool?
    var explicitTriggers: [String: Bool]?
    /// Separate Cheese / Chocolate answers; absent on entries from before the split.
    var foodItems: [String: Bool]?
    var weatherSummary: String?

    enum CodingKeys: String, CodingKey {
        case sleepHours = "sleep_hours"
        case stressLevel = "stress_level"
        case waterCups = "water_cups"
        case caffeineCups = "caffeine_cups"
        case tookPreventative = "took_preventative"
        case preventativeMeds = "preventative_meds"
        case foodTriggers = "food_triggers"
        case activity
        case nicotine
        case cyclePhase = "cycle_phase"
        case noMigraineConfirmed = "no_migraine_confirmed"
        case explicitTriggers = "explicit_triggers"
        case foodItems = "food_items"
        case weatherSummary = "weather_summary"
    }
}

struct PreventativeMedDTO: Codable, Sendable {
    let name: String
    let dosage: String
}

struct DiaryEntryRequest: Encodable, Sendable {
    let migraine: Int?
    /// Only known values. A missing key means "unknown" to the model.
    let triggers: [String: Int]
    let sources: [String: String]
    let raw: CheckInRawDTO
    let clientUpdatedAt: String

    enum CodingKeys: String, CodingKey {
        case migraine, triggers, sources, raw
        case clientUpdatedAt = "client_updated_at"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        // `migraine: null` is sent explicitly — it means "unknown".
        try container.encode(migraine, forKey: .migraine)
        try container.encode(triggers, forKey: .triggers)
        try container.encode(sources, forKey: .sources)
        try container.encode(raw, forKey: .raw)
        try container.encode(clientUpdatedAt, forKey: .clientUpdatedAt)
    }
}

struct DiaryEntryDTO: Decodable, Sendable {
    let date: String
    let migraine: Int?
    let triggers: [String: Int?]
    let sources: [String: String]?
    let raw: CheckInRawDTO?
    let clientUpdatedAt: String?
    let serverUpdatedAt: String?
    let seq: Int?
    let deleted: Bool?
    /// Only on `PUT` responses: `false` when the server kept a newer copy
    /// (our write lost last-write-wins) and this body is that copy.
    var applied: Bool?

    enum CodingKeys: String, CodingKey {
        case date, migraine, triggers, sources, raw, seq, deleted, applied
        case clientUpdatedAt = "client_updated_at"
        case serverUpdatedAt = "server_updated_at"
    }

    /// Known trigger values only (nulls dropped).
    var knownTriggers: [String: Int] {
        triggers.compactMapValues { $0 }
    }
}

struct DiaryPullResponse: Decodable, Sendable {
    let entries: [DiaryEntryDTO]
    let triggers: [TriggerDTO]
    let episodes: [EpisodeDTO]
    let latestSeq: Int

    enum CodingKeys: String, CodingKey {
        case entries, triggers, episodes
        case latestSeq = "latest_seq"
    }
}

// MARK: - Custom triggers

struct CreateTriggerRequest: Encodable, Sendable {
    let id: String
    let name: String
    let category: String
    let icon: String
}

struct UpdateTriggerRequest: Encodable, Sendable {
    let name: String
    let category: String
    let icon: String
    let archived: Bool
}

struct TriggerDTO: Decodable, Sendable {
    let id: String
    let name: String
    let category: String?
    let icon: String?
    let archived: Bool?
}

// MARK: - Episodes

struct MedicationDTO: Codable, Sendable {
    let name: String
    // Optional: the server stores meds as free-form JSON, and one partial row
    // must not make the whole sync pull fail to decode.
    let dosage: String?
    let takenAt: String?
    let isPreventative: Bool?

    enum CodingKeys: String, CodingKey {
        case name, dosage
        case takenAt = "taken_at"
        case isPreventative = "is_preventative"
    }
}

struct EpisodeRequest: Encodable, Sendable {
    let startedAt: String
    let endedAt: String?
    let pain: Int
    let symptoms: [String]
    let location: String
    let relief: String
    let reliefAt: String?
    let notes: String
    let meds: [MedicationDTO]
    let clientUpdatedAt: String

    enum CodingKeys: String, CodingKey {
        case startedAt = "started_at"
        case endedAt = "ended_at"
        case pain, symptoms, location, relief
        case reliefAt = "relief_at"
        case notes, meds
        case clientUpdatedAt = "client_updated_at"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(startedAt, forKey: .startedAt)
        try container.encode(endedAt, forKey: .endedAt)
        try container.encode(pain, forKey: .pain)
        try container.encode(symptoms, forKey: .symptoms)
        try container.encode(location, forKey: .location)
        try container.encode(relief, forKey: .relief)
        try container.encode(reliefAt, forKey: .reliefAt)
        try container.encode(notes, forKey: .notes)
        try container.encode(meds, forKey: .meds)
        try container.encode(clientUpdatedAt, forKey: .clientUpdatedAt)
    }
}

struct EpisodeDTO: Decodable, Sendable {
    let id: String
    let startedAt: String
    let endedAt: String?
    let pain: Int?
    let symptoms: [String]?
    let location: String?
    let relief: String?
    let reliefAt: String?
    let notes: String?
    let meds: [MedicationDTO]?
    let deleted: Bool?
    let clientUpdatedAt: String?
    /// Only on `PUT` responses, see `DiaryEntryDTO.applied`.
    var applied: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case startedAt = "started_at"
        case endedAt = "ended_at"
        case pain, symptoms, location, relief
        case reliefAt = "relief_at"
        case notes, meds, deleted, applied
        case clientUpdatedAt = "client_updated_at"
    }
}

// MARK: - Forecast

struct ForecastDTO: Codable, Sendable {
    /// `population` (no usable diary), `history` (diary is stale) or `current`.
    enum Mode: String, Codable, Sendable {
        case population, history, current
    }

    struct Day: Codable, Sendable, Identifiable {
        let date: String
        let probability: Double
        let baseProbability: Double?
        let band: RiskBand

        var id: String { date }
        /// Whole percent for display, e.g. 0.123 → 12.
        var percent: Int { Int((probability * 100).rounded()) }

        enum CodingKeys: String, CodingKey {
            case date, probability, band
            case baseProbability = "base_probability"
        }
    }

    struct Explanation: Codable, Sendable, Identifiable {
        enum Direction: String, Codable, Sendable { case raises, lowers }
        enum Strength: String, Codable, Sendable { case low, medium, high }

        let trigger: String
        let label: String?
        let direction: Direction
        let strength: Strength

        var id: String { trigger }
        var displayName: String {
            label ?? NumericInput(rawValue: trigger)?.label ?? StandardTrigger.label(for: trigger)
        }
    }

    /// Personal use of the exact sleep hours / stress level (model v16).
    /// The 18 binary triggers always count; these only add a per-user
    /// adjustment once there is enough of the user's own data.
    struct NumericPersonalization: Codable, Sendable, Identifiable {
        enum Status: String, Codable, Sendable {
            /// Not enough data yet.
            case learning
            /// The personal effect is used in the forecast.
            case active
            /// Enough data, but it didn't help on the user's own past — weight 0.
            case inactive
            case unknown

            init(from decoder: Decoder) throws {
                let raw = try decoder.singleValueContainer().decode(String.self)
                self = Status(rawValue: raw) ?? .unknown
            }
        }

        let id: String
        let label: String?
        let status: Status
        let knownDays: Int?
        let neededDays: Int?
        let events: Int?
        let nonEvents: Int?
        let neededEvents: Int?
        let direction: Explanation.Direction?
        let strength: Explanation.Strength?

        enum CodingKeys: String, CodingKey {
            case id, label, status, events, direction, strength
            case knownDays = "known_days"
            case neededDays = "needed_days"
            case nonEvents = "non_events"
            case neededEvents = "needed_events"
        }

        var displayName: String { label ?? NumericInput(rawValue: id)?.label ?? StandardTrigger.label(for: id) }
    }

    struct CustomTriggerStatus: Codable, Sendable, Identifiable {
        enum Status: String, Codable, Sendable { case learning, active }

        let id: String
        let name: String?
        let status: Status
        let present: Int?
        let absent: Int?
        let events: Int?
        let nonEvents: Int?

        enum CodingKeys: String, CodingKey {
            case id, name, status, present, absent, events
            case nonEvents = "non_events"
        }
    }

    /// Where the bands start for this user (`band` of every day already uses them).
    struct BandThresholds: Codable, Sendable, Equatable {
        enum Status: String, Codable, Sendable {
            /// Fixed 10 % / 25 % server-wide.
            case fixed
            /// Fixed until there is enough of the user's own diary.
            case learning
            /// Scaled to the user's usual migraine rate.
            case personal
            /// The user turned personal bands off.
            case off
            case unknown

            init(from decoder: Decoder) throws {
                let raw = try decoder.singleValueContainer().decode(String.self)
                self = Status(rawValue: raw) ?? .unknown
            }
        }

        let low: Double
        let high: Double
        let status: Status
        let usualRate: Double?
        let knownDays: Int?
        let events: Int?
        let nonEvents: Int?
        let neededDays: Int?
        let neededEvents: Int?

        /// What servers without personal bands use.
        static let fixed = BandThresholds(
            low: 0.10, high: 0.25, status: .fixed, usualRate: nil,
            knownDays: nil, events: nil, nonEvents: nil, neededDays: nil, neededEvents: nil
        )

        var lowPercent: Int { Int((low * 100).rounded()) }
        var highPercent: Int { Int((high * 100).rounded()) }
        var isPersonal: Bool { status == .personal }

        /// e.g. "High for you from 41 % · you usually have a migraine on 20 % of days".
        var summary: String {
            switch status {
            case .personal:
                let usual = usualRate.map { " · you usually have a migraine on \(Int(($0 * 100).rounded()))% of days" } ?? ""
                return "High for you from \(highPercent)%, Low below \(lowPercent)%\(usual)"
            case .learning:
                let days = "\(knownDays ?? 0)/\(neededDays ?? 30) days"
                let needed = neededEvents ?? 4
                let outcomes = "\(min(events ?? 0, needed))/\(needed) migraine and \(min(nonEvents ?? 0, needed))/\(needed) migraine-free days"
                return "Standard bands (High from 25%) until your diary has \(days), \(outcomes)"
            case .off:
                return "Off · High from 25%, Low below 10% for everyone"
            case .fixed, .unknown:
                return "High from \(highPercent)%, Low below \(lowPercent)%"
            }
        }

        enum CodingKeys: String, CodingKey {
            case low, high, status, events
            case usualRate = "usual_rate"
            case knownDays = "known_days"
            case nonEvents = "non_events"
            case neededDays = "needed_days"
            case neededEvents = "needed_events"
        }
    }

    struct ModelInfo: Codable, Sendable {
        let name: String
        let sha: String?
        let clinicalValidation: Bool

        enum CodingKeys: String, CodingKey {
            case name, sha
            case clinicalValidation = "clinical_validation"
        }
    }

    let asOfDate: String
    let mode: Mode
    let lastObservedDate: String?
    let daysSinceLastRecord: Int?
    let migraineToday: Int?
    let standardSignalReliability: Double?
    let days: [Day]
    let peakDay: String?
    let explanations: [Explanation]
    let customTriggers: [CustomTriggerStatus]
    /// Missing on servers older than model v16.
    let numericPersonalization: [NumericPersonalization]?
    /// Missing on servers without personal bands — use `bands`.
    let bandThresholds: BandThresholds?
    let model: ModelInfo?
    let generatedAt: String?

    enum CodingKeys: String, CodingKey {
        case asOfDate = "as_of_date"
        case mode
        case lastObservedDate = "last_observed_date"
        case daysSinceLastRecord = "days_since_last_record"
        case migraineToday = "migraine_today"
        case standardSignalReliability = "standard_signal_reliability"
        case days
        case peakDay = "peak_day"
        case explanations
        case customTriggers = "custom_triggers"
        case numericPersonalization = "numeric_personalization"
        case bandThresholds = "band_thresholds"
        case model
        case generatedAt = "generated_at"
    }

    var bands: BandThresholds { bandThresholds ?? .fixed }

    func personalization(_ input: NumericInput) -> NumericPersonalization? {
        numericPersonalization?.first { $0.id == input.rawValue }
    }

    /// Tomorrow (horizon 1) — what the Today gauge shows.
    var tomorrow: Day? { days.first }

    /// The day the server marked as the peak (falls back to the highest probability).
    var peak: Day? {
        days.first { $0.date == peakDay } ?? days.max { $0.probability < $1.probability }
    }
}

struct ForecastHistoryDTO: Codable, Sendable {
    struct Point: Codable, Sendable, Identifiable {
        let date: String
        let probability: Double
        let band: RiskBand
        /// Band boundaries that applied that day (older servers: fixed 10 % / 25 %).
        let lowThreshold: Double
        let highThreshold: Double
        var id: String { date }

        enum CodingKeys: String, CodingKey {
            case date, probability, band
            case riskH1 = "risk_h1"
            case lowThreshold = "low_threshold"
            case highThreshold = "high_threshold"
        }

        init(date: String, probability: Double, band: RiskBand, lowThreshold: Double = 0.10, highThreshold: Double = 0.25) {
            self.date = date
            self.probability = probability
            self.band = band
            self.lowThreshold = lowThreshold
            self.highThreshold = highThreshold
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            date = try container.decode(String.self, forKey: .date)
            // Accept both names the server design has used for the h=1 risk.
            probability = try container.decodeIfPresent(Double.self, forKey: .probability)
                ?? container.decode(Double.self, forKey: .riskH1)
            band = try container.decode(RiskBand.self, forKey: .band)
            lowThreshold = try container.decodeIfPresent(Double.self, forKey: .lowThreshold) ?? 0.10
            highThreshold = try container.decodeIfPresent(Double.self, forKey: .highThreshold) ?? 0.25
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(date, forKey: .date)
            try container.encode(probability, forKey: .probability)
            try container.encode(band, forKey: .band)
            try container.encode(lowThreshold, forKey: .lowThreshold)
            try container.encode(highThreshold, forKey: .highThreshold)
        }
    }

    let points: [Point]

    enum CodingKeys: String, CodingKey {
        case points
    }

    init(points: [Point]) {
        self.points = points
    }

    /// Accepts `{"points": [...]}` or a bare array.
    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self),
           let points = try? container.decode([Point].self, forKey: .points) {
            self.points = points
        } else {
            self.points = try decoder.singleValueContainer().decode([Point].self)
        }
    }
}

// MARK: - Weather

struct WeatherSuggestionDTO: Decodable, Sendable {
    struct Evidence: Decodable, Sendable {
        let pressureDeltaHpa: Double?
        let tempDeltaC: Double?
        let pressureTodayHpa: Double?
        let tempTodayC: Double?

        enum CodingKeys: String, CodingKey {
            case pressureDeltaHpa = "pressure_delta_hpa"
            case tempDeltaC = "temp_delta_c"
            case pressureTodayHpa = "pressure_today_hpa"
            case tempTodayC = "temp_today_c"
        }
    }

    let date: String
    /// 1 = weather changed, 0 = stable, `nil` = no suggestion available.
    let suggested: Int?
    let evidence: Evidence?
    let source: String?
    let reason: String?
}

// MARK: - Health

struct HealthDTO: Decodable, Sendable {
    let status: String
    let modelLoaded: Bool?
    let modelSha: String?
    let modelVersion: String?

    enum CodingKeys: String, CodingKey {
        case status
        case modelLoaded = "model_loaded"
        case modelSha = "model_sha"
        case modelVersion = "model_version"
    }
}

struct APIErrorBody: Decodable, Sendable {
    let code: String?
    let message: String?
}
