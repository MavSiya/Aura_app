import SwiftUI

/// Routes between the authentication flow and the signed-in tab flow.
struct RootView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(AppState.self) private var appState

    var body: some View {
        ZStack {
            Theme.Palette.canvas.ignoresSafeArea()

            switch appState.route {
            case .onboarding: OnboardingView(viewModel: AuthViewModel(dependencies: dependencies))
            case .login: LoginView(viewModel: AuthViewModel(dependencies: dependencies))
            case .registration: RegistrationView()
            case .verifyEmail: VerifyEmailView()
            case .basicInfoSetup: BasicInfoSetupView(viewModel: BasicInfoSetupViewModel(dependencies: dependencies))
            case .main: MainTabView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: appState.route)
    }
}
