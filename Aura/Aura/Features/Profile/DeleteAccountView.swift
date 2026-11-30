import SwiftUI

struct DeleteAccountView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: DeleteAccountViewModel

    init(viewModel: DeleteAccountViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScreenScaffold {
                AppHeader(title: "Delete Account", showsWordmark: false)
            } content: {
                VStack(spacing: 20) {
                    VStack(spacing: 14) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(Theme.Palette.high)

                        Text("Are you sure?")
                            .font(Theme.Font.outfit(.extrabold, 24))
                            .foregroundStyle(Theme.Palette.ink)

                        Text("This action is permanent and cannot be undone. All of your data will be permanently deleted, including:")
                            .font(.auraSubhead)
                            .foregroundStyle(Theme.Palette.inkMuted)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 8)

                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(viewModel.consequences, id: \.self) { item in
                            HStack(spacing: 10) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Theme.Palette.high)
                                Text(item)
                                    .font(.auraCaption)
                                    .foregroundStyle(Theme.Palette.ink)
                                Spacer()
                            }
                        }
                    }
                    .padding(Theme.Spacing.cardPadding)
                    .background(Theme.Palette.highSoft)
                    .clipShape(.rect(cornerRadius: Theme.Radius.card))

                    SectionCard(title: "Confirm Deletion") {
                        InputField(
                            label: "Type DELETE to confirm",
                            placeholder: "DELETE",
                            icon: "keyboard",
                            text: $viewModel.confirmation,
                            capitalization: .characters
                        )
                    }
                }
                .padding(.top, 4)
            } bottom: {
                VStack(spacing: 10) {
                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.auraFootnote)
                            .foregroundStyle(Theme.Palette.high)
                            .multilineTextAlignment(.center)
                    }
                    PrimaryButton(
                        title: "Delete My Account",
                        icon: "trash",
                        fill: Theme.Palette.high,
                        isEnabled: viewModel.canDelete
                    ) {
                        Task { await viewModel.deleteAccount() }
                    }
                    Button("Cancel") { dismiss() }
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.inkMuted)
                        .buttonStyle(.plain)
                }
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.vertical, 12)
            }
        }
    }
}
