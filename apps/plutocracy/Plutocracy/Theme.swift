// Theme: design tokens for the app. Gemini restyles here (see docs/ui-contract.md).
// Scaffold only: nothing uses these tokens yet. Views may adopt them one screen at a time.
// Rules: system colors only (they adapt to dark mode), fonts built on Dynamic Type text styles (never fixed
// point sizes), no game values or number formatting in this file. CGFloat is allowed in this file by the
// float rule in docs/ui-contract.md; each layout constant is also marked `// layout`.
import SwiftUI

enum Theme {
    // MARK: Colors (semantic names; values are system colors that adapt to light and dark mode)

    enum Palette {
        static let background = Color(.systemBackground)
        static let surface = Color(.secondarySystemBackground)
        static let accent = Color.accentColor
        static let positive = Color.green
        static let negative = Color.red
        static let warning = Color.orange
        static let textPrimary = Color.primary
        static let textSecondary = Color.secondary
        /// Heat gauge ramp: low, mid, high.
        static let heatLow = Color.green
        static let heatMid = Color.yellow
        static let heatHigh = Color.red
    }

    // MARK: Fonts (Dynamic Type text styles, so every token scales with the user's text size)

    enum Typography {
        static let title = Font.title2.bold()
        static let headline = Font.headline
        static let body = Font.body
        static let caption = Font.footnote
        /// Money and counts: monospaced digits so columns do not jitter.
        static let number = Font.body.monospacedDigit()
        static let numberSmall = Font.footnote.monospacedDigit()
    }

    // MARK: Spacing and corner radii

    enum Spacing {
        static let xs: CGFloat = 2 // layout
        static let s: CGFloat = 4 // layout
        static let m: CGFloat = 8 // layout
        static let l: CGFloat = 16 // layout
        static let xl: CGFloat = 24 // layout
    }

    enum Radius {
        static let small: CGFloat = 6 // layout
        static let medium: CGFloat = 12 // layout
        static let large: CGFloat = 20 // layout
    }
}
