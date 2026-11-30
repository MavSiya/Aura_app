import SwiftUI

struct OnboardingView: View {
    @State private var viewModel: AuthViewModel

    init(viewModel: AuthViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 40) {
                AuraLogo(size: 96)

                VStack(spacing: 12) {
                    Text("Aura")
                        .font(.auraDisplay)
                        .foregroundStyle(Theme.Palette.ink)
                    Text("Understand your migraines")
                        .font(.auraTagline)
                        .foregroundStyle(Theme.Palette.brand)
                    Text("Discover correlations, predict risk patterns, and reclaim control of your daily wellness.")
                        .font(.auraBody)
                        .foregroundStyle(Theme.Palette.inkMuted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // `Color.clear` sets the frame so the `.fill` image cannot
                // propose its own (much wider) intrinsic width to the stack.
                Color.clear
                    .frame(height: 200)
                    .overlay {
                        Image(.onboardingIllustration)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    }
                    .clipShape(.rect(cornerRadius: 32))
            }
            .padding(.horizontal, Theme.Spacing.screen)
            .padding(.top, 32)

            Spacer(minLength: 20)

            VStack(spacing: 20) {
                PrimaryButton(title: "Sign Up") {
                    viewModel.showRegistration()
                }
                SecondaryButton(title: "First-Time Login") {
                    viewModel.showLogin()
                }
                DemoAccountButton(viewModel: viewModel)
                PrivacyNote()
            }
            .padding(Theme.Spacing.screen)
        }
        .background(Theme.Palette.canvas)
        .serverSettingsButton(isPresented: $viewModel.showsServerSettings)
    }
}

/// "Use demo account" link plus any sign-in error. Shared by Onboarding and Log In.
struct DemoAccountButton: View {
    let viewModel: AuthViewModel

    var body: some View {
        VStack(spacing: 8) {
            if let message = viewModel.errorMessage {
                Text(message)
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.high)
                    .multilineTextAlignment(.center)
            }
            Button {
                Task { await viewModel.useDemoAccount() }
            } label: {
                HStack(spacing: 6) {
                    if viewModel.isWorking { ProgressView().controlSize(.small) }
                    Text("Use demo account")
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.brand)
                }
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isWorking)
        }
    }
}

extension View {
    /// Small gear in the top-right that opens the server address sheet.
    func serverSettingsButton(isPresented: Binding<Bool>) -> some View {
        overlay(alignment: .topTrailing) {
            Button {
                isPresented.wrappedValue = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.Palette.inkFaint)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Server settings")
            .padding(.trailing, 12)
        }
        .sheet(isPresented: isPresented) {
            ServerSettingsSheet()
        }
    }
}
