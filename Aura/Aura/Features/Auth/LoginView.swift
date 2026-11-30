import SwiftUI

struct LoginView: View {
    @State private var viewModel: AuthViewModel

    init(viewModel: AuthViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    VStack(spacing: 24) {
                        AuraLogo(size: 80)
                        VStack(spacing: 8) {
                            Text("Welcome Back")
                                .font(.auraTitleXL)
                                .foregroundStyle(Theme.Palette.ink)
                            Text("Log in to track your migraine triggers and keep predicting your wellness trends.")
                                .font(.auraBody)
                                .foregroundStyle(Theme.Palette.inkMuted)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.top, 32)

                    VStack(spacing: 16) {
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
                            placeholder: "Enter your password",
                            icon: "lock",
                            text: $viewModel.password,
                            isSecure: true,
                            capitalization: .never
                        )

                        HStack {
                            Spacer()
                            Button("Forgot Password?") { viewModel.showsForgotAlert = true }
                                .font(.auraSubheadStrong)
                                .foregroundStyle(Theme.Palette.brand)
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 32)
                }
                .padding(.horizontal, Theme.Spacing.screen)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: 20) {
                PrimaryButton(title: "Log In", isEnabled: viewModel.canSubmit) {
                    Task { await viewModel.logIn() }
                }
                DemoAccountButton(viewModel: viewModel)
                NavigationHelper(question: "Don't have an account?", actionTitle: "Sign Up") {
                    viewModel.showRegistration()
                }
                PrivacyNote()
            }
            .padding(Theme.Spacing.screen)
        }
        .background(Theme.Palette.canvas)
        .serverSettingsButton(isPresented: $viewModel.showsServerSettings)
        .alert("Reset Password", isPresented: $viewModel.showsForgotAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("If an account exists for \(viewModel.email.isEmpty ? "your email" : viewModel.email), a reset link is on its way.")
        }
    }
}
