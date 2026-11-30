import Foundation
import Observation

/// Deletes the account on the server (`DELETE /v1/account`), then signs out.
@MainActor
@Observable
final class DeleteAccountViewModel {
    var confirmation = ""
    private(set) var isDeleting = false
    private(set) var errorMessage: String?

    let consequences = [
        "Your migraine diary and history",
        "Personal health data and preferences",
        "All check-in records",
        "App settings and integrations"
    ]

    @ObservationIgnored private let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    var canDelete: Bool { confirmation == "DELETE" && !isDeleting }

    func deleteAccount() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await dependencies.api.deleteAccount()
            dependencies.signOut()
        } catch {
            // Keep the local data: the account still exists on the server.
            errorMessage = "The server couldn't be reached, so nothing was deleted. Try again when you're online."
        }
    }
}
