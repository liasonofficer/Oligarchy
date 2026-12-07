// Theme: design tokens for the pixel-art office diorama UI (docs/ui-contract.md, docs/plutocracy-art-brief.md).
// Palette tokens match the 32-colour isometric office style reference (deep navy, walnut brown, brass, cream,
// muted teal, warning red) and adapt cleanly between light and dark mode via Assets.xcassets.
// Fonts use Dynamic Type text styles exclusively (never fixed point sizes).
import PlutocracyCore
import SwiftUI

enum Theme {
    // MARK: Pixel-art diorama assets (Assets.xcassets)

    enum Art {
        static let officeTier2 = "OfficeTier2"
    }

    // MARK: Colors (adaptive light/dark semantic palette)

    enum Palette {
        static let background = Color("ThemeBackground")
        static let surface = Color("ThemeSurface")
        static let surfaceElevated = Color("ThemeSurfaceElevated")
        static let border = Color("ThemeBorder")
        static let borderBrass = Color("ThemeBorderBrass")
        static let accent = Color("ThemeAccent")
        static let accentForeground = Color("ThemeAccentForeground")
        static let positive = Color("ThemePositive")
        static let negative = Color("ThemeNegative")
        static let warning = Color("ThemeWarning")
        static let textPrimary = Color("ThemeTextPrimary")
        static let textSecondary = Color("ThemeTextSecondary")
        static let brass = Color("ThemeBrass")
        /// Deep navy backdrop behind the isometric office diorama cutaway.
        static let dioramaCanvas = Color("ThemeDioramaCanvas")
        static let overlaySurface = Color("ThemeOverlaySurface")
        static let overlayText = Color("ThemeOverlayText")
        static let overlaySubtext = Color("ThemeOverlaySubtext")
        static let overlayBrass = Color("ThemeOverlayBrass")
        static let overlayHeatLow = Color("ThemeOverlayHeatLow")
        static let overlayHeatMid = Color("ThemeOverlayHeatMid")
        static let overlayHeatHigh = Color("ThemeOverlayHeatHigh")
        /// Ink tokens drawn directly over the cream pixel-art whiteboard.
        static let whiteboardInk = Color("ThemeWhiteboardInk")
        static let whiteboardAlert = Color("ThemeWhiteboardAlert")
        /// Antitrust Risk gauge ramp: calm (teal), watched (amber), investigation/indicted (red).
        static let heatLow = Color("ThemeHeatLow")
        static let heatMid = Color("ThemeHeatMid")
        static let heatHigh = Color("ThemeHeatHigh")

        static func riskColor(for level: RiskLevel) -> Color {
            switch level {
            case .calm: return heatLow
            case .watched: return heatMid
            case .investigation, .indicted: return heatHigh
            }
        }

        static func overlayRiskColor(for level: RiskLevel) -> Color {
            switch level {
            case .calm: return overlayText
            case .watched: return overlayHeatMid
            case .investigation, .indicted: return overlayHeatHigh
            }
        }

        static func whiteboardRiskColor(for level: RiskLevel) -> Color {
            switch level {
            case .calm: return whiteboardInk
            case .watched, .investigation, .indicted: return whiteboardAlert
            }
        }
    }

    // MARK: Fonts (Dynamic Type text styles, scaling up to AX5)

    enum Typography {
        static let display = Font.system(.largeTitle, design: .serif, weight: .bold)
        static let title = Font.system(.title2, design: .serif, weight: .bold)
        static let sectionHeading = Font.system(.subheadline, design: .serif, weight: .semibold)
        static let headline = Font.headline
        static let headlineSerif = Font.system(.headline, design: .serif, weight: .semibold)
        static let body = Font.body
        static let subheadline = Font.subheadline
        static let caption = Font.footnote
        static let badge = Font.caption.weight(.semibold)
        /// Money and counts: monospaced digits so columns do not jitter.
        static let numberHero = Font.system(.title, design: .serif, weight: .bold).monospacedDigit()
        static let number = Font.body.monospacedDigit()
        static let numberSmall = Font.footnote.monospacedDigit()
    }

    // MARK: Spacing, strokes, metrics, and corner radii

    enum Spacing {
        static let xs: CGFloat = 2 // layout
        static let s: CGFloat = 4 // layout
        static let m: CGFloat = 8 // layout
        static let ml: CGFloat = 12 // layout
        static let l: CGFloat = 16 // layout
        static let xl: CGFloat = 24 // layout
    }

    enum Radius {
        static let xs: CGFloat = 2 // layout
        static let small: CGFloat = 4 // layout
        static let medium: CGFloat = 8 // layout
        static let large: CGFloat = 12 // layout
    }

    enum Stroke {
        static let hairline: CGFloat = 1 // layout
        static let brassFrame: CGFloat = 2 // layout
        static let accentBar: CGFloat = 3 // layout
    }

    enum Metrics {
        static let gaugeHeight: CGFloat = 14 // layout
        static let seatPip: CGFloat = 9 // layout
        static let minTouchHeight: CGFloat = 46 // layout
        static let dioramaDashboardPortrait: CGFloat = 250 // layout
        static let dioramaDashboardLandscape: CGFloat = 155 // layout
        static let dioramaRunPortrait: CGFloat = 330 // layout
        static let dioramaRunLandscape: CGFloat = 220 // layout
        static let dioramaCompact: CGFloat = 170 // layout
        static let panHintPadding: CGFloat = 10 // layout
        /// Exact 2:1 isometric slope (+0.50 vertical per +1.0 horizontal) on the right office wall.
        static let whiteboardShear: CGFloat = 0.50 // visual
    }

    enum Opacity {
        static let badgeFill: Double = 0.14 // visual
        static let overlayGlass: Double = 0.90 // visual
        static let hotspotIdle: Double = 0.10 // visual
        static let hotspotSelected: Double = 0.26 // visual
        static let brassHairline: Double = 0.70 // visual
        static let scrimMid: Double = 0.72 // visual
        static let scrimSolid: Double = 0.96 // visual
    }
}
