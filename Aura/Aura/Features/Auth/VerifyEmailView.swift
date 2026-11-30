import SwiftUI

/// Placeholder email verification step (auth is mocked, nothing is sent).
struct VerifyEmailView: View {
    @Environment(AppState.self) private var appState
    @State private var didResend = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 16) {
                AuraLogo(size: 64)
                VStack(spacing: 6) {
                    Text("Verify Your Email")
                        .font(.auraTitleL)
                        .foregroundStyle(Theme.Palette.ink)
                    Text("We've sent a verification link to your email address. Please check your inbox and click the link to confirm your account.")
                        .font(.auraSubhead)
                        .foregroundStyle(Theme.Palette.inkMuted)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, Theme.Spacing.screen)
            .padding(.top, 24)

            Circle()
                .fill(Theme.Palette.brandSoft)
                .frame(width: 160, height: 160)
                .overlay {
                    Image(systemName: "envelope.open")
                        .font(.system(size: 58, weight: .light))
                        .foregroundStyle(Theme.Palette.brand)
                }
                .padding(.vertical, 48)

            Spacer(minLength: 0)

            VStack(spacing: 16) {
                Text(didResend ? "Verification email sent." : "Didn't receive the email?")
                    .font(.auraSubhead)
                    .foregroundStyle(didResend ? Theme.Palette.low : Theme.Palette.inkFaint)

                PrimaryButton(title: "Resend Verification Email") {
                    didResend = true
                }

                // Continues the sign-up flow into profile setup.
                Button("Continue to Profile Setup") {
                    appState.route = .basicInfoSetup
                }
                .font(.auraSubheadStrong)
                .foregroundStyle(Theme.Palette.brand)
                .buttonStyle(.plain)

                Button("Back to Sign In") {
                    appState.route = .login
                }
                .font(.auraSubheadStrong)
                .foregroundStyle(Theme.Palette.inkMuted)
                .buttonStyle(.plain)
            }
            .padding(Theme.Spacing.screen)
        }
        .background(Theme.Palette.canvas)
    }
}
