import Foundation
import Observation

/// The Profile tab: a read-only summary of the cached profile.
@MainActor
@Observable
final class ProfileViewModel {
    private(set) var profile: UserProfile?
    var showsEditData = false
    var showsSettings = false
    var showsExport = false

    @ObservationIgnored let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    func load() {
        profile = dependencies.store.profile()
    }

    var displayName: String {
        guard let name = profile?.fullName, !name.isEmpty else { return "Your Profile" }
        return name
    }

    var memberSinceText: String {
        "Aura user since \(profile?.memberSince.formatted(.dateTime.month(.wide).year()) ?? "today")"
    }

    var healthSummary: String {
        guard let profile else { return "Not set" }
        var parts: [String] = []
        if let age = profile.age { parts.append("\(age) yrs") }
        if profile.weightKG > 0 { parts.append(String(format: "%.0f kg", profile.weightKG)) }
        if profile.heightCM > 0 { parts.append(String(format: "%.0f cm", profile.heightCM)) }
        return parts.isEmpty ? "Not set" : parts.joined(separator: " • ")
    }

    var migrainePreferences: String {
        guard let types = profile?.auraTypes, !types.isEmpty else { return "Not set" }
        return types.joined(separator: ", ")
    }

    var reminderText: String {
        guard let profile, profile.checkInReminderEnabled else { return "Disabled" }
        return "Enabled — \(profile.checkInReminderTime.formatted(date: .omitted, time: .shortened))"
    }

    var personalBands: Bool { profile?.personalBandsEnabled ?? true }

    var personalBandsDetail: String {
        guard personalBands else { return "Off · High from 25%, Low below 10% for everyone" }
        return dependencies.forecast.forecast?.bands.summary ?? "Low / High follow how often you usually have a migraine"
    }

    /// Saves locally, tells the server and reloads the forecast so the bands match.
    func setPersonalBands(_ isOn: Bool) async {
        let profile = dependencies.store.profileOrCreate()
        profile.personalBandsEnabled = isOn
        dependencies.store.save()
        self.profile = profile
        _ = try? await dependencies.api.updateMe(UpdateMeRequest(profile: profile.dto))
        await dependencies.forecast.refresh()
    }

    var highRiskAlertsText: String { profile?.highRiskAlertsEnabled == true ? "Enabled" : "Disabled" }
    var healthSyncText: String { profile?.healthSyncEnabled == true ? "Sync active" : "Off" }

    /// "Synced 14:02", "Offline — changes will sync later", ...
    var storageText: String {
        let sync = dependencies.sync
        if sync.isOffline { return "Offline — changes sync later" }
        if let last = sync.lastSyncedAt {
            return "Synced with your server \(last.formatted(date: .omitted, time: .shortened))"
        }
        return "Synced with your Aura server"
    }

    func signOut() {
        dependencies.signOut()
    }
}
