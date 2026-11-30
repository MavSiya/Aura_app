import SwiftUI

// MARK: - Add custom trigger

struct AddTriggerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: AddTriggerViewModel

    init(viewModel: AddTriggerViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScreenScaffold {
                AppHeader(
                    title: "Add Custom Trigger",
                    subtitle: "Define your personal migraine trigger",
                    showsWordmark: false
                )
            } content: {
                VStack(spacing: 20) {
                    formCard
                }
                .padding(.top, 4)
            } bottom: {
                PrimaryButton(title: "Save Trigger", isEnabled: viewModel.canSave) { viewModel.save() }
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
            .sheet(item: $viewModel.savedTrigger) { trigger in
                TriggerAddedView(
                    trigger: trigger,
                    onBackToTracking: {
                        viewModel.savedTrigger = nil
                        dismiss()
                    },
                    onAddAnother: { viewModel.reset() }
                )
            }
        }
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            fieldGroup(label: "Trigger Name") {
                TextField("e.g., Bright lights", text: $viewModel.name)
                    .font(.auraSubhead)
                    .foregroundStyle(Theme.Palette.ink)
                    .padding(.horizontal, 16)
                    .frame(height: 41)
                    .background(Theme.Palette.canvas)
                    .clipShape(.rect(cornerRadius: Theme.Radius.chip))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.chip)
                            .stroke(Theme.Palette.border, lineWidth: 1)
                    )
            }

            fieldGroup(label: "Category") {
                Menu {
                    Picker("Category", selection: $viewModel.category) {
                        ForEach(TriggerCategory.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                } label: {
                    HStack {
                        Text(viewModel.category.rawValue)
                            .font(.auraSubhead)
                            .foregroundStyle(Theme.Palette.ink)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.Palette.inkMuted)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 41)
                    .background(Theme.Palette.canvas)
                    .clipShape(.rect(cornerRadius: Theme.Radius.chip))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.chip)
                            .stroke(Theme.Palette.border, lineWidth: 1)
                    )
                }
            }

            fieldGroup(label: "Choose Icon") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 10) {
                    ForEach(viewModel.icons, id: \.self) { icon in
                        let isSelected = icon == viewModel.iconName
                        Button {
                            viewModel.iconName = icon
                        } label: {
                            Image(systemName: icon)
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(isSelected ? Theme.Palette.brand : Theme.Palette.inkFaint)
                                .frame(width: 44, height: 44)
                                .background(isSelected ? Theme.Palette.brandSoft : Theme.Palette.canvas)
                                .clipShape(.circle)
                                .overlay(
                                    Circle().stroke(
                                        isSelected ? Theme.Palette.brand : Theme.Palette.border,
                                        lineWidth: isSelected ? 2 : 1
                                    )
                                )
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(icon.replacingOccurrences(of: ".", with: " "))
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }

            fieldGroup(label: "Notes (Optional)") {
                TextField(
                    "Add details about brightness, source etc.",
                    text: $viewModel.notes,
                    axis: .vertical
                )
                .font(.auraSubhead)
                .foregroundStyle(Theme.Palette.ink)
                .lineLimit(2...4)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Theme.Palette.canvas)
                .clipShape(.rect(cornerRadius: Theme.Radius.chip))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.chip)
                        .stroke(Theme.Palette.border, lineWidth: 1)
                )
            }

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Add to Quick Triggers")
                        .font(.auraSubheadBold)
                        .foregroundStyle(Theme.Palette.ink)
                    Text("Show on daily tracking by default")
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkMuted)
                }
                Spacer()
                Toggle("", isOn: $viewModel.showsInQuickTriggers)
                    .labelsHidden()
                    .tint(Theme.Palette.brand)
            }
        }
        .auraCard()
    }

    private func fieldGroup<Content: View>(
        label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.auraSubheadBold)
                .foregroundStyle(Theme.Palette.ink)
            content()
        }
    }
}
