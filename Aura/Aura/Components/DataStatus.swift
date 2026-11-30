import SwiftUI

// Components that show *how much* the app knows: unknown answers,
// research-only estimates and offline data.

/// A trigger chip with three states: unknown (outlined), Yes (brand) and
/// No (struck through). Tapping cycles the value with `TriState.next(after:)`.
/// Small mark next to the name of a trigger the user created, so custom
/// triggers can be told apart from the 18 standard ones everywhere.
struct CustomTriggerMark: View {
    var body: some View {
        Image(systemName: "person.crop.circle.fill")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Theme.Palette.brand.opacity(0.75))
            .accessibilityLabel("Custom trigger")
    }
}

struct TriStateChip: View {
    let title: String
    let value: Bool?
    /// Shown as a small "auto" mark when the value was derived, not tapped.
    var isDerived: Bool = false
    /// The user's own trigger: gets the `CustomTriggerMark`.
    var isCustom: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.auraCaptionStrong)
                if isCustom { CustomTriggerMark() }
                if let value {
                    Text(value ? "Yes" : "No")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(foreground.opacity(0.12), in: .capsule)
                }
                if isDerived && value != nil {
                    Text("auto")
                        .font(.system(size: 9, weight: .semibold))
                        .opacity(0.7)
                }
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(background)
            .clipShape(.rect(cornerRadius: Theme.Radius.chip))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.chip)
                    .stroke(border, style: StrokeStyle(lineWidth: 1, dash: value == nil ? [3, 3] : []))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isCustom ? "\(title), custom trigger" : title)
        .accessibilityValue(value == nil ? "Not answered" : (value == true ? "Yes" : "No"))
    }

    // Unset → Yes → No. "No" is a real answer, so it is shown clearly, not crossed out.
    private var icon: String {
        switch value {
        case true?: "checkmark"
        case false?: "minus"
        case nil: "questionmark"
        }
    }

    private var foreground: Color {
        switch value {
        case true?: Theme.Palette.brand
        case false?: Theme.Palette.low
        case nil: Theme.Palette.inkMuted
        }
    }

    private var background: Color {
        switch value {
        case true?: Theme.Palette.brandSoft
        case false?: Theme.Palette.lowSoft
        case nil: Theme.Palette.surface
        }
    }

    private var border: Color {
        switch value {
        case true?: Theme.Palette.brand
        case false?: Theme.Palette.lowFill
        case nil: Theme.Palette.border
        }
    }
}

/// Like `CounterRow`, but starts empty ("Not logged") until the user taps it.
struct OptionalCounterRow: View {
    let title: String
    /// Singular unit, e.g. "cup"; an "s" is added for every other count.
    let unit: String
    @Binding var value: Int?
    var range: ClosedRange<Int> = 0...20

    var body: some View {
        HStack {
            Text(title)
                .font(.auraSubheadStrong)
                .foregroundStyle(Theme.Palette.ink)

            Spacer()

            if let current = value {
                HStack(spacing: 16) {
                    stepButton("minus") {
                        if current > range.lowerBound { value = current - 1 }
                    }
                    Text("\(current) \(current == 1 ? unit : unit + "s")")
                        .font(.auraCaptionStrong)
                        .foregroundStyle(Theme.Palette.ink)
                        .frame(minWidth: 58)
                        .multilineTextAlignment(.center)
                    stepButton("plus") {
                        if current < range.upperBound { value = current + 1 }
                    }
                    Button {
                        value = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.Palette.inkFaint)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear \(title)")
                }
            } else {
                Button {
                    value = range.lowerBound
                } label: {
                    Text("Not logged — tap to add")
                        .font(.auraCaptionStrong)
                        .foregroundStyle(Theme.Palette.brand)
                }
                .buttonStyle(.plain)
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

/// Small grey explanation under an input, e.g. "Counts as poor sleep below 6 h".
struct InputHint: View {
    let text: String
    var icon: String = "info.circle"

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .padding(.top, 2)
            Text(text)
                .font(.auraFootnote)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.Palette.inkFaint)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Non-blocking notice that the server kept a newer copy of something.
struct ConflictBanner: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 13, weight: .semibold))
                .padding(.top, 1)
            Text(message)
                .font(.auraFootnoteStrong)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .foregroundStyle(Theme.Palette.moderate)
        .padding(12)
        .background(Theme.Palette.moderateSoft)
        .clipShape(.rect(cornerRadius: Theme.Radius.chip))
        .task(id: message) {
            // Goes away on its own; the newer version is already on screen.
            try? await Task.sleep(for: .seconds(8))
            onDismiss()
        }
    }
}

/// Shown under every probability: the PAMP-7 model is a research model
/// (`clinical_validation = false`), not a medical device.
struct ResearchDisclaimer: View {
    var text: String = "Research estimate, not medical advice. The PAMP-7 model has not been clinically validated."

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.system(size: 12, weight: .medium))
            Text(text)
                .font(.auraFootnote)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.Palette.inkFaint)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Tells the user what a forecast is based on and whether it is current.
struct ForecastStatusBadge: View {
    let forecast: ForecastDTO
    /// True when the forecast is a cached copy (server unreachable or from an earlier day).
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if isStale {
                badge(
                    icon: "wifi.slash",
                    text: "As of \(LocalDay.shortLabel(for: forecast.asOfDate)) · offline",
                    tint: Theme.Palette.moderate,
                    background: Theme.Palette.moderateSoft
                )
            }
            badge(icon: modeIcon, text: modeText, tint: Theme.Palette.brand, background: Theme.Palette.brandSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var modeIcon: String {
        forecast.mode == .population ? "person.3" : "clock.arrow.circlepath"
    }

    private var modeText: String {
        switch forecast.mode {
        case .population:
            return "General estimate — keep logging to personalise it"
        case .history:
            let last = forecast.lastObservedDate.map(LocalDay.shortLabel(for:)) ?? "your last entry"
            return "Based on data up to \(last)"
        case .current:
            return "Based on your diary through today"
        }
    }

    private func badge(icon: String, text: String, tint: Color, background: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
            Text(text)
                .font(.auraFootnoteStrong)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(background)
        .clipShape(.capsule)
    }
}
