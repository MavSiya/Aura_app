import SwiftUI

// MARK: - Buttons

/// Filled pill button — 56pt tall, brand fill, Figma `radius=100`.
struct PrimaryButton: View {
    let title: String
    var icon: String?
    var fill: Color = Theme.Palette.brand
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .semibold))
                }
                Text(title)
                    .font(.auraButton)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(isEnabled ? fill : Theme.Palette.inkFaint)
            .clipShape(.capsule)
            .shadow(color: (isEnabled ? fill : .clear).opacity(0.25), radius: 12, y: 6)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

/// Tinted pill button with a brand outline.
struct SecondaryButton: View {
    let title: String
    var icon: String?
    var tint: Color = Theme.Palette.brand
    var background: Color = Theme.Palette.brandSoft
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .semibold))
                }
                Text(title)
                    .font(.auraButton)
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(background)
            .clipShape(.capsule)
            .overlay(Capsule().stroke(tint, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Inputs

/// Labelled text field — 52pt container, 16pt radius, leading glyph.
struct InputField: View {
    let label: String
    let placeholder: String
    var icon: String
    @Binding var text: String
    var isSecure: Bool = false
    var keyboard: UIKeyboardType = .default
    var capitalization: TextInputAutocapitalization = .sentences

    @State private var isRevealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.auraSubheadStrong)
                .foregroundStyle(Theme.Palette.inkMuted)

            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.Palette.inkFaint)
                    .frame(width: 18)

                Group {
                    if isSecure && !isRevealed {
                        SecureField(placeholder, text: $text)
                    } else {
                        TextField(placeholder, text: $text)
                    }
                }
                .font(.auraBody)
                .foregroundStyle(Theme.Palette.ink)
                .keyboardType(keyboard)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled()

                if isSecure {
                    Button {
                        isRevealed.toggle()
                    } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Theme.Palette.inkFaint)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(Theme.Palette.surface)
            .clipShape(.rect(cornerRadius: Theme.Radius.field))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.field)
                    .stroke(Theme.Palette.border, lineWidth: 1)
            )
        }
    }
}

/// Read-only field styled like `InputField`, used for pickers and disclosures.
struct DisclosureField<Content: View>: View {
    let label: String
    let icon: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.auraSubheadStrong)
                .foregroundStyle(Theme.Palette.inkMuted)

            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.Palette.inkFaint)
                    .frame(width: 18)
                content
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(Theme.Palette.surface)
            .clipShape(.rect(cornerRadius: Theme.Radius.field))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.field)
                    .stroke(Theme.Palette.border, lineWidth: 1)
            )
        }
    }
}

/// Minus / value / plus stepper row used for water and caffeine counts.
struct CounterRow: View {
    let title: String
    let unit: String
    @Binding var value: Int
    var range: ClosedRange<Int> = 0...20

    var body: some View {
        HStack {
            Text(title)
                .font(.auraSubheadStrong)
                .foregroundStyle(Theme.Palette.ink)

            Spacer()

            HStack(spacing: 16) {
                stepButton("minus") {
                    if value > range.lowerBound { value -= 1 }
                }
                Text("\(value) \(unit)")
                    .font(.auraCaptionStrong)
                    .foregroundStyle(Theme.Palette.ink)
                    .frame(minWidth: 58)
                    .multilineTextAlignment(.center)
                stepButton("plus") {
                    if value < range.upperBound { value += 1 }
                }
            }
        }
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.Palette.brand)
                .frame(width: 30, height: 30)
                .background(Theme.Palette.brandSoft)
                .clipShape(.circle)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Chips & pills

/// Small status pill — `radius=100`, 12pt semibold uppercase label.
struct StatusPill: View {
    let text: String
    let tint: Color
    let background: Color
    var uppercase: Bool = true

    var body: some View {
        Text(uppercase ? text.uppercased() : text)
            .font(.auraFootnoteStrong)
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(background)
            .clipShape(.capsule)
    }
}

/// Selectable chip used for triggers, symptoms and filters.
struct SelectableChip: View {
    let title: String
    let isSelected: Bool
    var tint: Color = Theme.Palette.brand
    var selectedBackground: Color = Theme.Palette.brandSoft
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.auraCaptionStrong)
                .foregroundStyle(isSelected ? tint : Theme.Palette.inkMuted)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(isSelected ? selectedBackground : Theme.Palette.surface)
                .clipShape(.rect(cornerRadius: Theme.Radius.chip))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.chip)
                        .stroke(isSelected ? tint : Theme.Palette.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

/// Segmented selector rendered as a row of equal-width pills.
struct SegmentedSelector<Item: Hashable>: View {
    let items: [Item]
    let title: (Item) -> String
    @Binding var selection: Item

    var body: some View {
        HStack(spacing: 8) {
            ForEach(items, id: \.self) { item in
                let isSelected = item == selection
                Button {
                    selection = item
                } label: {
                    Text(title(item))
                        .font(.auraCaptionStrong)
                        .foregroundStyle(isSelected ? .white : Theme.Palette.inkMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(isSelected ? Theme.Palette.brand : Theme.Palette.surface)
                        .clipShape(.rect(cornerRadius: Theme.Radius.chip))
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Radius.chip)
                                .stroke(isSelected ? .clear : Theme.Palette.border, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Layout helpers

/// Card section with an Outfit Bold 16 title above the content.
struct SectionCard<Content: View>: View {
    let title: String
    var subtitle: String?
    var accessory: AnyView?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.auraSection)
                        .foregroundStyle(Theme.Palette.ink)
                    if let subtitle {
                        Text(subtitle)
                            .font(.auraCaption)
                            .foregroundStyle(Theme.Palette.inkFaint)
                    }
                }
                Spacer(minLength: 8)
                if let accessory { accessory }
            }
            content
        }
        .auraCard()
    }
}

/// Row of label + trailing value with an optional chevron, used in settings lists.
struct SettingsRow: View {
    let icon: String
    let title: String
    var detail: String?
    var tint: Color = Theme.Palette.brand
    var showsChevron: Bool = true
    var isDestructive: Bool = false
    var action: (() -> Void)?

    var body: some View {
        Button {
            action?()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(isDestructive ? Theme.Palette.high : tint)
                    .frame(width: 34, height: 34)
                    .background((isDestructive ? Theme.Palette.high : tint).opacity(0.12))
                    .clipShape(.rect(cornerRadius: Theme.Radius.control))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.auraSubheadStrong)
                        .foregroundStyle(isDestructive ? Theme.Palette.high : Theme.Palette.ink)
                    if let detail {
                        Text(detail)
                            .font(.auraFootnote)
                            .foregroundStyle(Theme.Palette.inkFaint)
                    }
                }

                Spacer(minLength: 8)

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.Palette.inkFaint)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
    }
}

/// Privacy reassurance line shown at the bottom of the auth screens.
struct PrivacyNote: View {
    var text: String = "Your diary syncs only with your Aura server"

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.shield")
                .font(.system(size: 13, weight: .medium))
            Text(text)
                .font(.auraCaption)
        }
        .foregroundStyle(Theme.Palette.inkFaint)
    }
}

/// Inline text link pair — "Don't have an account? Sign Up".
struct NavigationHelper: View {
    let question: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Text(question)
                .font(.auraSubhead)
                .foregroundStyle(Theme.Palette.inkMuted)
            Button(action: action) {
                Text(actionTitle)
                    .font(.auraSubheadStrong)
                    .foregroundStyle(Theme.Palette.brand)
            }
            .buttonStyle(.plain)
        }
    }
}
