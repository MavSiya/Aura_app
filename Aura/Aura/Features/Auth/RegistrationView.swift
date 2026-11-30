import Observation
import SwiftUI

/// Step 1 of sign-up: collects name and email. The account is created on
/// the server at the end of step 2 (`BasicInfoSetupViewModel`).
@MainActor
@Observable
final class RegistrationViewModel {
    var fullName = ""
    var email = ""
    var password = ""
    var confirmPassword = ""

    var canSubmit: Bool {
        !fullName.isEmpty && email.contains("@") && password.count >= 6 && password == confirmPassword
    }

    var passwordsMismatch: Bool {
        !confirmPassword.isEmpty && password != confirmPassword
    }

    func submit(appState: AppState) {
        appState.pendingName = fullName
        appState.pendingEmail = email
        appState.route = .verifyEmail
    }
}

struct RegistrationView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = RegistrationViewModel()

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    VStack(spacing: 16) {
                        AuraLogo(size: 64)
                        VStack(spacing: 6) {
                            Text("Create Account")
                                .font(.auraTitleL)
                                .foregroundStyle(Theme.Palette.ink)
                            Text("Start tracking your physical triggers and ambient environment.")
                                .font(.auraSubhead)
                                .foregroundStyle(Theme.Palette.inkMuted)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.top, 24)

                    VStack(spacing: 14) {
                        InputField(
                            label: "Full Name",
                            placeholder: "Maya Lin",
                            icon: "person",
                            text: $viewModel.fullName,
                            capitalization: .words
                        )
                        InputField(
                            label: "Email Address",
                            placeholder: "name@example.com",
                            icon: "envelope",
                            text: $viewModel.email,
                            keyboard: .emailAddress,
                            capitalization: .never
                        )
                        InputField(
                            label: "Password",
                            placeholder: "Create robust password",
                            icon: "lock",
                            text: $viewModel.password,
                            isSecure: true,
                            capitalization: .never
                        )
                        InputField(
                            label: "Confirm Password",
                            placeholder: "Repeat your password",
                            icon: "lock",
                            text: $viewModel.confirmPassword,
                            isSecure: true,
                            capitalization: .never
                        )

                        if viewModel.passwordsMismatch {
                            Text("Passwords do not match.")
                                .font(.auraFootnote)
                                .foregroundStyle(Theme.Palette.high)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.top, 24)
                }
                .padding(.horizontal, Theme.Spacing.screen)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: 16) {
                PrimaryButton(title: "Sign Up", isEnabled: viewModel.canSubmit) {
                    viewModel.submit(appState: appState)
                }
                Text("By signing up, you agree to Aura's Terms of Service and Privacy Policy.")
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkFaint)
                    .multilineTextAlignment(.center)
                NavigationHelper(question: "Already have an account?", actionTitle: "Log In") {
                    appState.route = .login
                }
            }
            .padding(Theme.Spacing.screen)
        }
        .background(Theme.Palette.canvas)
    }
}
