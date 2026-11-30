import SwiftUI

struct AccountSettingsView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: AccountSettingsViewModel

    init(viewModel: AccountSettingsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScreenScaffold {
                AppHeader(title: "Account Settings", showsWordmark: false)
            } content: {
                VStack(spacing: 20) {
                    SectionCard(title: "Account") {
                        VStack(spacing: 14) {
                            SettingsRow(icon: "person.text.rectangle", title: "Edit Personal Data") {
                                viewModel.showsEditData = true
                            }
                            SettingsRow(icon: "key", title: "Change Password", detail: "Not available with demo sign-in", showsChevron: false)
                            SettingsRow(icon: "square.and.arrow.up", title: "Export My Data") {
                                viewModel.showsExport = true
                            }
                        }
                    }

                    SectionCard(title: "Data Management") {
                        VStack(spacing: 14) {
                            SettingsRow(
                                icon: "trash",
                                title: "Clear Migraine History",
                                detail: viewModel.historyDetail
                            ) { viewModel.confirmClearHistory = true }

                            SettingsRow(icon: "arrow.counterclockwise", title: "Reset Preferences") {
                                viewModel.confirmResetPreferences = true
                            }
                        }
                    }

                    ServerSettingsCard(viewModel: viewModel.serverSettings)

                    SectionCard(title: "Danger Zone") {
                        VStack(alignment: .leading, spacing: 12) {
                            SettingsRow(
                                icon: "person.crop.circle.badge.xmark",
                                title: "Delete Account",
                                isDestructive: true
                            ) { viewModel.showsDeleteAccount = true }

                            Text("Permanently delete your account and all tracker history. This action is irreversible.")
                                .font(.auraFootnote)
                                .foregroundStyle(Theme.Palette.inkFaint)
                        }
                    }
                }
                .padding(.top, 4)
            } bottom: {
                EmptyView()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.brand)
                }
            }
            .sheet(isPresented: $viewModel.showsEditData) {
                EditPersonalDataView(viewModel: EditPersonalDataViewModel(dependencies: dependencies))
            }
            .sheet(isPresented: $viewModel.showsExport) {
                PDFExportPreviewView(viewModel: PDFExportPreviewViewModel(dependencies: dependencies))
            }
            .sheet(isPresented: $viewModel.showsDeleteAccount) {
                DeleteAccountView(viewModel: DeleteAccountViewModel(dependencies: dependencies))
            }
            .task(id: dependencies.store.revision) { viewModel.load() }
            .alert("Clear Migraine History?", isPresented: $viewModel.confirmClearHistory) {
                Button("Cancel", role: .cancel) {}
                Button("Clear", role: .destructive) { viewModel.clearHistory() }
            } message: {
                Text("This removes all logged episodes and daily check-ins from this device and your Aura server. Your profile is kept.")
            }
            .alert("Reset Preferences?", isPresented: $viewModel.confirmResetPreferences) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) { viewModel.resetPreferences() }
            } message: {
                Text("Notification and sync settings return to their defaults.")
            }
        }
    }
}
