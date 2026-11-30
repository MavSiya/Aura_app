import SwiftUI

/// Design tokens extracted from the Aura Figma file (canvas "Diplom maga").
enum Theme {

    // MARK: - Colors

    enum Palette {
        /// #1F1E26 — primary text.
        static let ink = Color(hex: 0x1F1E26)
        /// #5E5C6B — secondary text.
        static let inkMuted = Color(hex: 0x5E5C6B)
        /// #8E8CA0 — tertiary text, placeholders, inactive icons.
        static let inkFaint = Color(hex: 0x8E8CA0)

        /// #635BFF — brand purple, primary actions.
        static let brand = Color(hex: 0x635BFF)
        /// #F1EDFF — brand tint background.
        static let brandSoft = Color(hex: 0xF1EDFF)

        /// #F8F7FC — app background.
        static let canvas = Color(hex: 0xF8F7FC)
        /// #FFFFFF — card surface.
        static let surface = Color.white
        /// #E9E7F2 — hairline borders.
        static let border = Color(hex: 0xE9E7F2)

        // Semantic status colors.
        /// #416F5C — "low / good" text.
        static let low = Color(hex: 0x416F5C)
        /// #87AFA0 — "low / good" fill.
        static let lowFill = Color(hex: 0x87AFA0)
        /// #EDF4F2 — "low / good" background.
        static let lowSoft = Color(hex: 0xEDF4F2)
        /// #4E9F83 — success accent.
        static let success = Color(hex: 0x4E9F83)

        /// #E89B44 — "moderate / warning".
        static let moderate = Color(hex: 0xE89B44)
        /// #FDF7EB — moderate background.
        static let moderateSoft = Color(hex: 0xFDF7EB)

        /// #D65C45 — "high / danger".
        static let high = Color(hex: 0xD65C45)
        /// #FDF1EE — high background.
        static let highSoft = Color(hex: 0xFDF1EE)
    }

    // MARK: - Typography

    /// Font families bundled with the app. `Outfit` is the display face,
    /// `Instrument Sans` carries body and UI copy.
    enum Font {
        static func outfit(_ weight: OutfitWeight, _ size: CGFloat) -> SwiftUI.Font {
            .custom(weight.postScriptName, size: size)
        }

        static func sans(_ weight: SansWeight, _ size: CGFloat) -> SwiftUI.Font {
            .custom(weight.postScriptName, size: size)
        }

        enum OutfitWeight {
            case semibold, bold, extrabold
            var postScriptName: String {
                switch self {
                case .semibold: "Outfit-SemiBold"
                case .bold: "Outfit-Bold"
                case .extrabold: "Outfit-ExtraBold"
                }
            }
        }

        enum SansWeight {
            case regular, medium, semibold, bold
            var postScriptName: String {
                switch self {
                case .regular: "InstrumentSans-Regular"
                case .medium: "InstrumentSans-Medium"
                case .semibold: "InstrumentSans-SemiBold"
                case .bold: "InstrumentSans-Bold"
                }
            }
        }
    }

    // MARK: - Metrics

    enum Radius {
        static let chip: CGFloat = 12
        static let control: CGFloat = 14
        static let field: CGFloat = 16
        static let card: CGFloat = 24
        static let pill: CGFloat = 100
    }

    enum Spacing {
        /// Horizontal screen inset used across every screen (24pt).
        static let screen: CGFloat = 24
        static let cardPadding: CGFloat = 20
    }

    /// Card drop shadow — Figma `DROP_SHADOW r=24`.
    enum Shadow {
        static let color = Color.black.opacity(0.05)
        static let radius: CGFloat = 12
        static let y: CGFloat = 4
    }
}

// MARK: - Semantic text styles

extension SwiftUI.Font {
    /// Outfit ExtraBold 40 — onboarding app name.
    static let auraDisplay = Theme.Font.outfit(.extrabold, 40)
    /// Outfit ExtraBold 32 — "Welcome Back".
    static let auraTitleXL = Theme.Font.outfit(.extrabold, 32)
    /// Outfit ExtraBold 30 — auth screen titles.
    static let auraTitleL = Theme.Font.outfit(.extrabold, 30)
    /// Outfit Bold 24 — screen header title.
    static let auraTitle = Theme.Font.outfit(.bold, 24)
    /// Outfit SemiBold 20 — onboarding tagline.
    static let auraTagline = Theme.Font.outfit(.semibold, 20)
    /// Outfit ExtraBold 32 — gauge value.
    static let auraMetric = Theme.Font.outfit(.extrabold, 32)
    /// Outfit Bold 16 — card / section titles.
    static let auraSection = Theme.Font.outfit(.bold, 16)
    /// Outfit Bold 12 — logo wordmark, small caps labels.
    static let auraLabelCaps = Theme.Font.outfit(.bold, 12)
    /// Outfit Bold 11 — trigger tile caption.
    static let auraTileCaps = Theme.Font.outfit(.bold, 11)

    /// Instrument Sans SemiBold 16 — button labels.
    static let auraButton = Theme.Font.sans(.semibold, 16)
    /// Instrument Sans Bold 16 — emphasised button labels.
    static let auraButtonBold = Theme.Font.sans(.bold, 16)
    /// Instrument Sans Regular 15 — body copy, field input.
    static let auraBody = Theme.Font.sans(.regular, 15)
    /// Instrument Sans SemiBold 15 — status bar clock.
    static let auraBodyStrong = Theme.Font.sans(.semibold, 15)
    /// Instrument Sans Regular 14 — subtitles.
    static let auraSubhead = Theme.Font.sans(.regular, 14)
    /// Instrument Sans SemiBold 14 — field labels, links.
    static let auraSubheadStrong = Theme.Font.sans(.semibold, 14)
    /// Instrument Sans Bold 14 — gauge status.
    static let auraSubheadBold = Theme.Font.sans(.bold, 14)
    /// Instrument Sans Regular 13 — captions.
    static let auraCaption = Theme.Font.sans(.regular, 13)
    /// Instrument Sans SemiBold 13 — emphasised captions.
    static let auraCaptionStrong = Theme.Font.sans(.semibold, 13)
    /// Instrument Sans Regular 12 — fine print.
    static let auraFootnote = Theme.Font.sans(.regular, 12)
    /// Instrument Sans SemiBold 12 — pill labels.
    static let auraFootnoteStrong = Theme.Font.sans(.semibold, 12)
    /// Instrument Sans Bold 12 — step indicator.
    static let auraFootnoteBold = Theme.Font.sans(.bold, 12)
    /// Instrument Sans Medium 11 — inactive tab labels.
    static let auraTab = Theme.Font.sans(.medium, 11)
    /// Instrument Sans SemiBold 11 — active tab label.
    static let auraTabActive = Theme.Font.sans(.semibold, 11)
}

// MARK: - Helpers

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

extension View {
    /// White card with hairline border, 24pt radius and the Figma drop shadow.
    func auraCard(padding: CGFloat = Theme.Spacing.cardPadding,
                  radius: CGFloat = Theme.Radius.card) -> some View {
        self
            .padding(padding)
            .background(Theme.Palette.surface)
            .clipShape(.rect(cornerRadius: radius))
            .overlay(
                RoundedRectangle(cornerRadius: radius)
                    .stroke(Theme.Palette.border, lineWidth: 1)
            )
            .shadow(color: Theme.Shadow.color, radius: Theme.Shadow.radius, y: Theme.Shadow.y)
    }
}
