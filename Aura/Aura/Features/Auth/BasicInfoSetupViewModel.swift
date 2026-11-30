import Foundation
import Observation

/// Step 2 of sign-up: creates the user on the server (`POST /v1/users`),
/// saves the profile locally and sends it with `PATCH /v1/me`.
@MainActor
@Observable
final class BasicInfoSetupViewModel {
    static let sexPlaceholder = "Select"
    static let frequencyPlaceholder = "Select frequency"
    let sexOptions = ["Female", "Male", "Other", "Prefer not to say"]
    let frequencyOptions = [
        "Less than 1 per month", "1-2 per month", "3-4 per month",
        "5-9 per month", "10+ per month"
    ]

    var dateOfBirth = Calendar.current.date(byAdding: .year, value: -30, to: .now) ?? .now
    var sex = BasicInfoSetupViewModel.sexPlaceholder
    var height = ""
    var weight = ""
    var frequency = BasicInfoSetupViewModel.frequencyPlaceholder
    var triggers = ""
    private(set) var isWorking = false
    var errorMessage: String?

    private let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    var canContinue: Bool {
        sex != Self.sexPlaceholder && frequency != Self.frequencyPlaceholder && !isWorking
    }

    func finish() async {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        let appState = dependencies.appState
        let name = appState.pendingName
        let email = appState.pendingEmail
        do {
            let created = try await dependencies.api.createUser(displayName: name.isEmpty ? nil : name)
            dependencies.session.remember(userID: created.userID, forEmail: email)
            dependencies.beginSession(userID: created.userID)

            let profile = dependencies.store.profileOrCreate()
            profile.fullName = name
            profile.email = email
            profile.dateOfBirth = dateOfBirth
            profile.sex = sex
            profile.heightCM = Double(height.replacingOccurrences(of: ",", with: ".")) ?? 0
            profile.weightKG = Double(weight.replacingOccurrences(of: ",", with: ".")) ?? 0
            profile.migraineFrequency = frequency
            profile.knownTriggers = triggers
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            dependencies.store.save()

            // The account exists even if this fails; the profile can be re-saved later.
            _ = try? await dependencies.api.updateMe(UpdateMeRequest(
                displayName: name.isEmpty ? nil : name,
                timezone: TimeZone.current.identifier,
                profile: profile.dto
            ))
            dependencies.finishSignIn()
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? APIError.offline.errorDescription
        }
    }
}
