import Foundation
import Observation

/// Edits the profile locally and mirrors it to the server (`PATCH /v1/me`).
@MainActor
@Observable
final class EditPersonalDataViewModel {
    var fullName = ""
    var email = ""
    var dateOfBirth = Date.now
    var sex = ""
    var height = ""
    var weight = ""
    var knownTriggers = ""
    var auraTypes = ""
    var frequency = ""

    private(set) var isSaving = false
    /// Shown when the server didn't accept the change; the local copy is kept.
    private(set) var errorMessage: String?

    let sexOptions = ["Female", "Male", "Other", "Prefer not to say"]

    @ObservationIgnored private let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        guard let profile = dependencies.store.profile() else { return }
        fullName = profile.fullName
        email = profile.email
        dateOfBirth = profile.dateOfBirth ?? .now
        sex = profile.sex
        height = profile.heightCM > 0 ? String(format: "%.0f", profile.heightCM) : ""
        weight = profile.weightKG > 0 ? String(format: "%.0f", profile.weightKG) : ""
        knownTriggers = profile.knownTriggers.joined(separator: ", ")
        auraTypes = profile.auraTypes.joined(separator: ", ")
        frequency = profile.migraineFrequency
    }

    /// Returns `true` when the sheet can close.
    func save() async -> Bool {
        let profile = dependencies.store.profileOrCreate()
        profile.fullName = fullName.trimmingCharacters(in: .whitespaces)
        profile.email = email.trimmingCharacters(in: .whitespaces)
        profile.dateOfBirth = dateOfBirth
        profile.sex = sex
        profile.heightCM = Double(height.replacingOccurrences(of: ",", with: ".")) ?? profile.heightCM
        profile.weightKG = Double(weight.replacingOccurrences(of: ",", with: ".")) ?? profile.weightKG
        profile.knownTriggers = Self.splitList(knownTriggers)
        profile.auraTypes = Self.splitList(auraTypes)
        profile.migraineFrequency = frequency
        dependencies.store.save()

        isSaving = true
        defer { isSaving = false }
        do {
            try await dependencies.api.updateMe(UpdateMeRequest(
                displayName: profile.fullName.isEmpty ? nil : profile.fullName,
                profile: profile.dto
            ))
            errorMessage = nil
            return true
        } catch {
            errorMessage = "Saved on this device, but the server couldn't be reached. Try again when you're online."
            return false
        }
    }

    private static func splitList(_ value: String) -> [String] {
        value.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}
