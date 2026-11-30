import SwiftUI

/// Brand mark — concentric rounded squares with a white centre dot.
/// Sizes in the design: 96 (onboarding), 80 (login), 64 (registration).
struct AuraLogo: View {
    var size: CGFloat = 64

    var body: some View {
        RoundedRectangle(cornerRadius: size / 2)
            .fill(Theme.Palette.brandSoft)
            .frame(width: size, height: size)
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.34)
                    .fill(Theme.Palette.brand)
                    .frame(width: size * 0.68, height: size * 0.68)
                    .overlay {
                        Circle()
                            .fill(.white)
                            .frame(width: size * 0.25, height: size * 0.25)
                    }
            }
            .shadow(color: Theme.Palette.brand.opacity(0.2), radius: 12, y: 6)
    }
}

/// The `AURA` wordmark pill shown in the top-right of the main screens.
struct AuraWordmark: View {
    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(Theme.Palette.brand)
                .frame(width: 8, height: 8)
            Text("AURA")
                .font(.auraLabelCaps)
                .foregroundStyle(Theme.Palette.brand)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.Palette.brandSoft)
        .clipShape(.capsule)
    }
}

/// Screen header — Outfit Bold 24 title with a 14pt subtitle and optional
/// wordmark or trailing accessory.
struct AppHeader<Trailing: View>: View {
    let title: String
    var subtitle: String?
    var showsWordmark: Bool = true
    var onBack: (() -> Void)?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.Palette.ink)
                        .frame(width: 36, height: 36)
                        .background(Theme.Palette.surface)
                        .clipShape(.circle)
                        .overlay(Circle().stroke(Theme.Palette.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.auraTitle)
                    .foregroundStyle(Theme.Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let subtitle {
                    Text(subtitle)
                        .font(.auraSubhead)
                        .foregroundStyle(Theme.Palette.inkMuted)
                }
            }

            Spacer(minLength: 8)

            trailing
            if showsWordmark { AuraWordmark() }
        }
        .padding(.horizontal, Theme.Spacing.screen)
        .padding(.vertical, 16)
    }
}

extension AppHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, showsWordmark: Bool = true, onBack: (() -> Void)? = nil) {
        self.init(
            title: title,
            subtitle: subtitle,
            showsWordmark: showsWordmark,
            onBack: onBack,
            trailing: { EmptyView() }
        )
    }
}

/// Custom bottom tab bar matching the design's 5-tab layout with a tinted
/// rounded-square icon well behind the active item.
struct AuraTabBar: View {
    @Binding var selection: AppState.Tab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppState.Tab.allCases) { tab in
                let isActive = tab == selection
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: isActive ? .semibold : .medium))
                            .foregroundStyle(isActive ? Theme.Palette.brand : Theme.Palette.inkFaint)
                            .frame(width: 28, height: 28)
                            .background(isActive ? Theme.Palette.brandSoft : .clear)
                            .clipShape(.rect(cornerRadius: Theme.Radius.control))

                        Text(tab.rawValue)
                            .font(isActive ? .auraTabActive : .auraTab)
                            .foregroundStyle(isActive ? Theme.Palette.brand : Theme.Palette.inkFaint)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .background {
            Theme.Palette.surface
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Theme.Palette.border)
                        .frame(height: 1)
                }
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

/// Circular risk gauge — a 160pt ring with the percentage and band inside.
/// The arc sweeps proportionally to the score and is tinted by band.
struct RiskGauge: View {
    let score: Int
    let band: RiskBand
    var size: CGFloat = 160

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.Palette.canvas)
                .overlay(Circle().stroke(Theme.Palette.border, lineWidth: 1))

            Circle()
                .trim(from: 0, to: Double(min(max(score, 0), 100)) / 100)
                .stroke(
                    band.fillColor,
                    style: StrokeStyle(lineWidth: size * 0.075, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .padding(size * 0.05)
                .animation(.easeInOut(duration: 0.6), value: score)

            VStack(spacing: 4) {
                Text("\(score)%")
                    .font(Theme.Font.outfit(.extrabold, size * 0.2))
                    .foregroundStyle(Theme.Palette.ink)
                Text(band.title)
                    .font(Theme.Font.sans(.bold, size * 0.0875))
                    .foregroundStyle(band.textColor)
            }
            .frame(width: size * 0.775, height: size * 0.775)
            .background(Theme.Palette.surface)
            .clipShape(.circle)
            .shadow(color: Theme.Shadow.color, radius: 10, y: 4)
        }
        .frame(width: size, height: size)
    }
}

extension RiskBand {
    var textColor: Color {
        switch self {
        case .low: Theme.Palette.low
        case .moderate: Theme.Palette.moderate
        case .high: Theme.Palette.high
        }
    }

    var fillColor: Color {
        switch self {
        case .low: Theme.Palette.lowFill
        case .moderate: Theme.Palette.moderate
        case .high: Theme.Palette.high
        }
    }

    var softColor: Color {
        switch self {
        case .low: Theme.Palette.lowSoft
        case .moderate: Theme.Palette.moderateSoft
        case .high: Theme.Palette.highSoft
        }
    }
}

/// Small metric tile used in the dashboard's "Today's Check-in Metrics" row.
struct MetricTile: View {
    let icon: String
    let caption: String
    let value: String
    let tint: Color
    let background: Color

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)

            VStack(spacing: 2) {
                Text(caption.uppercased())
                    .font(.auraTileCaps)
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(value)
                    .font(.auraFootnoteStrong)
                    .foregroundStyle(Theme.Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(background)
        .clipShape(.rect(cornerRadius: Theme.Radius.field))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.field)
                .stroke(tint.opacity(0.6), lineWidth: 1)
        )
    }
}

/// Horizontal correlation / progress bar used on the Insights screen.
struct CorrelationBar: View {
    let title: String
    let percent: Int
    var tint: Color = Theme.Palette.brand
    /// Wording after the number, e.g. "% of days with a migraine".
    var caption: String = "% correlation"
    /// Shows the custom-trigger mark after the title.
    var isCustom: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.auraSubheadStrong)
                    .foregroundStyle(Theme.Palette.ink)
                if isCustom { CustomTriggerMark() }
                Spacer()
                Text("\(percent)\(caption)")
                    .font(.auraFootnoteStrong)
                    .foregroundStyle(tint)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.Palette.canvas)
                    Capsule()
                        .fill(tint)
                        .frame(width: proxy.size.width * Double(min(max(percent, 0), 100)) / 100)
                }
            }
            .frame(height: 8)
        }
    }
}

/// Screen scaffold: canvas background, header, scrolling content and tab bar.
struct ScreenScaffold<Header: View, Content: View, Bottom: View>: View {
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content
    @ViewBuilder var bottom: Bottom

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                content
                    .padding(.horizontal, Theme.Spacing.screen)
                    .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            bottom
        }
        .background(Theme.Palette.canvas)
    }
}
