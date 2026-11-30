import SwiftUI

struct EditPersonalDataView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: EditPersonalDataViewModel

    init(viewModel: EditPersonalDataViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScreenScaffold {
                AppHeader(title: "Edit Personal Data", showsWordmark: false)
            } content: {
                VStack(spacing: 20) {
                    avatarBlock

                    SectionCard(title: "Personal Information") {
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
                            DisclosureField(label: "Date of Birth", icon: "calendar") {
                                DatePicker("", selection: $viewModel.dateOfBirth, in: ...Date.now, displayedComponents: .date)
                                    .labelsHidden()
                                Spacer()
                            }
                            DisclosureField(label: "Sex", icon: "person.crop.circle") {
                                Picker("Sex", selection: $viewModel.sex) {
                                    Text("Not set").tag("")
                                    ForEach(viewModel.sexOptions, id: \.self) { Text($0).tag($0) }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                                Spacer()
                            }
                            HStack(spacing: 12) {
                                InputField(
                                    label: "Height (cm)",
                                    placeholder: "170",
                                    icon: "ruler",
                                    text: $viewModel.height,
                                    keyboard: .decimalPad
                                )
                                InputField(
                                    label: "Weight (kg)",
                                    placeholder: "65",
                                    icon: "scalemass",
                                    text: $viewModel.weight,
                                    keyboard: .decimalPad
                                )
                            }
                        }
                    }

                    SectionCard(title: "Migraine History") {
                        VStack(spacing: 14) {
                            InputField(
                                label: "Known Triggers",
                                placeholder: "Stress, Weather, Sleep",
                                icon: "bolt",
                                text: $viewModel.knownTriggers
                            )
                            InputField(
                                label: "Aura Type",
                                placeholder: "Visual, Photophobia",
                                icon: "eye",
                                text: $viewModel.auraTypes
                            )
                            InputField(
                                label: "Average Frequency",
                                placeholder: "3-4 per month",
                                icon: "calendar.badge.clock",
                                text: $viewModel.frequency
                            )
                        }
                    }
                }
                .padding(.top, 4)
            } bottom: {
                VStack(spacing: 8) {
                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.auraFootnote)
                            .foregroundStyle(Theme.Palette.high)
                            .multilineTextAlignment(.center)
                    }
                    PrimaryButton(
                        title: viewModel.isSaving ? "Saving…" : "Save Changes",
                        icon: "checkmark",
                        isEnabled: !viewModel.isSaving
                    ) {
                        Task { if await viewModel.save() { dismiss() } }
                    }
                }
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.vertical, 12)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.inkMuted)
                }
            }
        }
    }

    private var avatarBlock: some View {
        VStack(spacing: 10) {
            Image(.avatar)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 88, height: 88)
                .clipShape(.circle)
                .overlay(Circle().stroke(Theme.Palette.brandSoft, lineWidth: 3))
            Text("Edit Photo")
                .font(.auraSubheadStrong)
                .foregroundStyle(Theme.Palette.brand)
        }
    }
}
