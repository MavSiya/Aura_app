import Foundation
import Observation

/// Onboarding and Log In. Auth is mocked (no passwords on the server): a
/// device remembers which user ID belongs to each email, and "Use demo
/// account" signs in as the seeded demo user.
@MainActor
@Observable
final class AuthViewModel {
    var email = ""
    var password = ""
    var showsForgotAlert = false
    var showsServerSettings = false
    private(set) var isWorking = false
    var errorMessage: String?

    private let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    var canSubmit: Bool {
        email.contains("@") && password.count >= 6 && !isWorking
    }

    func showRegistration() { dependencies.appState.route = .registration }
    func showLogin() { dependencies.appState.route = .login }

    /// Reuses the user remembered for this email, or creates a new one.
    func logIn() async {
        let session = dependencies.session
        if let userID = session.rememberedUserID(forEmail: email) {
            dependencies.beginSession(userID: userID)
            dependencies.finishSignIn()
            return
        }
        await run {
            let created = try await self.dependencies.api.createUser(displayName: nil)
            session.remember(userID: created.userID, forEmail: self.email)
            self.dependencies.beginSession(userID: created.userID)
            let profile = self.dependencies.store.profileOrCreate()
            profile.email = self.email
            self.dependencies.store.save()
            _ = try? await self.dependencies.api.updateMe(UpdateMeRequest(profile: profile.dto))
            self.dependencies.finishSignIn()
        }
    }

    /// Signs in as the pre-seeded demo user (fixed ID on the backend).
    func useDemoAccount() async {
        await run {
            // Check the server first so a wrong address shows an error here.
            _ = try await self.dependencies.api.health()
            self.dependencies.beginSession(userID: UserSession.demoUserID)
            self.dependencies.finishSignIn()
        }
    }

    private func run(_ work: @escaping () async throws -> Void) async {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            try await work()
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? APIError.offline.errorDescription
        }
    }
}
