import SwiftUI

struct BasicInfoSetupView: View {
    @State private var viewModel: BasicInfoSetupViewModel

    init(viewModel: BasicInfoSetupViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    VStack(spacing: 12) {
                        Text("STEP 2 OF 2")
                            .font(.auraFootnoteBold)
                            .foregroundStyle(Theme.Palette.brand)
                            .tracking(1.2)
                        AuraLogo(size: 64)
                        VStack(spacing: 6) {
                            Text("Complete Your Profile")
                                .font(.auraTitleL)
                                .foregroundStyle(Theme.Palette.ink)
                                .multilineTextAlignment(.center)
                            Text("Help us personalize your migraine tracking and risk analysis.")
                                .font(.auraSubhead)
                                .foregroundStyle(Theme.Palette.inkMuted)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.top, 16)

                    form.padding(.top, 20)
                }
                .padding(.horizontal, Theme.Spacing.screen)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: 10) {
                if let message = viewModel.errorMessage {
                    Text(message)
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.high)
                        .multilineTextAlignment(.center)
                }
                PrimaryButton(title: viewModel.isWorking ? "Creating account…" : "Continue", isEnabled: viewModel.canContinue) {
                    Task { await viewModel.finish() }
                }
            }
            .padding(Theme.Spacing.screen)
        }
        .background(Theme.Palette.canvas)
    }

    private var form: some View {
        VStack(spacing: 14) {
            DisclosureField(label: "Date of Birth", icon: "calendar") {
                DatePicker("", selection: $viewModel.dateOfBirth, in: ...Date.now, displayedComponents: .date)
                    .labelsHidden()
                Spacer()
            }

            DisclosureField(label: "Sex", icon: "person") {
                Picker("Sex", selection: $viewModel.sex) {
                    Text(BasicInfoSetupViewModel.sexPlaceholder).tag(BasicInfoSetupViewModel.sexPlaceholder)
                    ForEach(viewModel.sexOptions, id: \.self) { Text($0).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .tint(viewModel.sex == BasicInfoSetupViewModel.sexPlaceholder ? Theme.Palette.inkFaint : Theme.Palette.ink)
                Spacer()
            }

            InputField(label: "Height", placeholder: "e.g., 170 cm", icon: "ruler", text: $viewModel.height, keyboard: .decimalPad)
            InputField(label: "Weight", placeholder: "e.g., 65 kg", icon: "scalemass", text: $viewModel.weight, keyboard: .decimalPad)

            DisclosureField(label: "How often do you experience migraines?", icon: "brain.head.profile") {
                Picker("Frequency", selection: $viewModel.frequency) {
                    Text(BasicInfoSetupViewModel.frequencyPlaceholder).tag(BasicInfoSetupViewModel.frequencyPlaceholder)
                    ForEach(viewModel.frequencyOptions, id: \.self) { Text($0).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .tint(viewModel.frequency == BasicInfoSetupViewModel.frequencyPlaceholder ? Theme.Palette.inkFaint : Theme.Palette.ink)
                Spacer()
            }

            InputField(
                label: "Known Triggers (optional)",
                placeholder: "e.g., stress, bright light, weather",
                icon: "bolt",
                text: $viewModel.triggers
            )
        }
    }
}
