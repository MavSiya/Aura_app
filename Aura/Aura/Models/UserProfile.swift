import Foundation
import SwiftData

/// Personal details shown on the Profile screen. Kept locally and mirrored
/// to the server's `profile` field on `PATCH /v1/me`.
@Model
final class UserProfile {
    var fullName: String
    var email: String
    var dateOfBirth: Date?
    var sex: String
    /// Height in centimetres.
    var heightCM: Double
    /// Weight in kilograms.
    var weightKG: Double
    var migraineFrequency: String
    var knownTriggers: [String]
    var auraTypes: [String]
    var memberSince: Date
    var checkInReminderEnabled: Bool
    var checkInReminderTime: Date
    var highRiskAlertsEnabled: Bool
    var healthSyncEnabled: Bool
    /// Low / High boundaries follow the user's usual migraine rate (server `profile.personal_bands`).
    var personalBandsEnabled: Bool = true

    init(
        fullName: String = "",
        email: String = "",
        dateOfBirth: Date? = nil,
        sex: String = "",
        heightCM: Double = 0,
        weightKG: Double = 0,
        migraineFrequency: String = "",
        knownTriggers: [String] = [],
        auraTypes: [String] = [],
        memberSince: Date = .now,
        checkInReminderEnabled: Bool = true,
        checkInReminderTime: Date = Calendar.current.date(from: DateComponents(hour: 21)) ?? .now,
        highRiskAlertsEnabled: Bool = true,
        healthSyncEnabled: Bool = false
    ) {
        self.fullName = fullName
        self.email = email
        self.dateOfBirth = dateOfBirth
        self.sex = sex
        self.heightCM = heightCM
        self.weightKG = weightKG
        self.migraineFrequency = migraineFrequency
        self.knownTriggers = knownTriggers
        self.auraTypes = auraTypes
        self.memberSince = memberSince
        self.checkInReminderEnabled = checkInReminderEnabled
        self.checkInReminderTime = checkInReminderTime
        self.highRiskAlertsEnabled = highRiskAlertsEnabled
        self.healthSyncEnabled = healthSyncEnabled
    }

    /// Age in whole years, if a birth date is known.
    var age: Int? {
        guard let dateOfBirth else { return nil }
        return Calendar.current.dateComponents([.year], from: dateOfBirth, to: .now).year
    }
}
