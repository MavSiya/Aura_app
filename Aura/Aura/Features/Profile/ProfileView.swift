import SwiftUI

struct ProfileView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: ProfileViewModel

    init(viewModel: ProfileViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScreenScaffold {
            AppHeader(title: "Profile", subtitle: "Your account & preferences") {
                Button {
                    viewModel.showsSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.Palette.brand)
                        .frame(width: 34, height: 34)
                        .background(Theme.Palette.brandSoft)
                        .clipShape(.circle)
                }
                .buttonStyle(.plain)
            }
        } content: {
            VStack(spacing: 20) {
                identityCard
                healthDetailsCard
                preferencesCard
                integrationsCard
                exportCard
                signOutButton
            }
            .padding(.top, 4)
        } bottom: {
            EmptyView()
        }
        .task(id: dependencies.store.revision) { viewModel.load() }
        .sheet(isPresented: $viewModel.showsEditData) {
            EditPersonalDataView(viewModel: EditPersonalDataViewModel(dependencies: dependencies))
        }
        .sheet(isPresented: $viewModel.showsSettings) {
            AccountSettingsView(viewModel: AccountSettingsViewModel(dependencies: dependencies))
        }
        .sheet(isPresented: $viewModel.showsExport) {
            PDFExportPreviewView(viewModel: PDFExportPreviewViewModel(dependencies: dependencies))
        }
    }

    private var identityCard: some View {
        HStack(spacing: 16) {
            Image(.avatar)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 64, height: 64)
                .clipShape(.circle)
                .overlay(Circle().stroke(Theme.Palette.brandSoft, lineWidth: 3))

            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.displayName)
                    .font(Theme.Font.outfit(.bold, 20))
                    .foregroundStyle(Theme.Palette.ink)
                Text(viewModel.memberSinceText)
                    .font(.auraCaption)
                    .foregroundStyle(Theme.Palette.inkMuted)
            }

            Spacer()
        }
        .auraCard()
    }

    private var healthDetailsCard: some View {
        SectionCard(title: "Personal Health Details") {
            VStack(spacing: 14) {
                SettingsRow(
                    icon: "figure.stand",
                    title: "Age, Weight, Height",
                    detail: viewModel.healthSummary
                ) { viewModel.showsEditData = true }

                SettingsRow(
                    icon: "brain.head.profile",
                    title: "Migraine Preferences",
                    detail: viewModel.migrainePreferences
                ) { viewModel.showsEditData = true }
            }
        }
    }

    private var preferencesCard: some View {
        SectionCard(title: "App Preferences") {
            VStack(spacing: 14) {
                SettingsRow(
                    icon: "bell",
                    title: "Daily Check-in Reminder",
                    detail: viewModel.reminderText,
                    showsChevron: false
                )
                SettingsRow(
                    icon: "exclamationmark.bubble",
                    title: "High Risk Alert Notifications",
                    detail: viewModel.highRiskAlertsText,
                    showsChevron: false
                )
                personalBandsRow
            }
        }
    }

    /// Low / High boundaries scaled to the user's usual migraine rate.
    private var personalBandsRow: some View {
        Toggle(isOn: Binding(
            get: { viewModel.personalBands },
            set: { isOn in Task { await viewModel.setPersonalBands(isOn) } }
        )) {
            HStack(spacing: 14) {
                Image(systemName: "slider.horizontal.below.rectangle")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.Palette.brand)
                    .frame(width: 34, height: 34)
                    .background(Theme.Palette.brand.opacity(0.12))
                    .clipShape(.rect(cornerRadius: Theme.Radius.control))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Personal Risk Bands")
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.ink)
                    Text(viewModel.personalBandsDetail)
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(Theme.Palette.brand)
    }

    private var integrationsCard: some View {
        SectionCard(title: "Integrations & Security") {
            VStack(spacing: 14) {
                SettingsRow(
                    icon: "heart.text.square",
                    title: "Apple Health Sync",
                    detail: viewModel.healthSyncText,
                    showsChevron: false
                )
                SettingsRow(
                    icon: "lock.shield",
                    title: "Privacy & Data Storage",
                    detail: viewModel.storageText,
                    showsChevron: false
                )
            }
        }
    }

    private var exportCard: some View {
        SectionCard(title: "Export") {
            SettingsRow(
                icon: "doc.text",
                title: "Export as PDF",
                detail: "Generate a shareable migraine diary report"
            ) { viewModel.showsExport = true }
        }
    }

    private var signOutButton: some View {
        SecondaryButton(
            title: "Sign Out",
            icon: "rectangle.portrait.and.arrow.right",
            tint: Theme.Palette.inkMuted,
            background: Theme.Palette.surface
        ) {
            viewModel.signOut()
        }
    }
}
