import SwiftUI
import UIKit

/// Specimen Vitrine: a felt ground, specimens lifted on lids, brass for the tint.
/// Neutrals come from one tonal ramp per appearance; green and red stay reserved for added and removed.
enum Theme {
    /// Deepest felt: the sidebar.
    static let feltDeep = dynamic(light: 0xE4DDCE, dark: 0x0F1424, contrastLight: 0xD8CFBC, contrastDark: 0x090C17)
    /// Felt under the code.
    static let felt = dynamic(light: 0xEEE8DC, dark: 0x141B2E, contrastLight: 0xE6DECE, contrastDark: 0x0E1322)
    /// The lid a specimen sits on: one ramp step off the felt.
    static let lid = dynamic(light: 0xFAF7F0, dark: 0x1E2740, contrastLight: 0xFFFFFF, contrastDark: 0x2C3858)
    /// A lid behind the focused one: one step back toward the felt.
    static let lidDimmed = dynamic(light: 0xF5F1E8, dark: 0x1A2238)
    /// The bright top edge of a lid's glass.
    static let glint = dynamic(light: 0xFFFFFF, dark: 0xE9E4D8, lightAlpha: 0.9, darkAlpha: 0.22)
    /// Accession tag band on top of a lid.
    static let tag = dynamic(light: 0xF2EDE2, dark: 0x252F4C, contrastLight: 0xE6DCC8, contrastDark: 0x384670)
    /// The single hairline every divider and lid edge uses.
    static let hairline = dynamic(light: 0x1B2233, dark: 0xE9E4D8, lightAlpha: 0.14, darkAlpha: 0.16)
    /// Brass: the app tint and the changed-file mark.
    static let brass = dynamic(light: 0x8C6A24, dark: 0xC9A55A)
    /// Brass for text: the darker step keeps small type above 4.5:1 on linen.
    static let brassText = dynamic(light: 0x6B4F14, dark: 0xC9A55A)
    /// Added and removed as text. System green and red stay for bands and the rail; on linen they are too light to read.
    static let addedInk = dynamic(light: 0x1B6E2F, dark: 0x30D158)
    static let removedInk = dynamic(light: 0xB3261E, dark: 0xFF6961)
    /// Ink on a brass label.
    static let onBrass = dynamic(light: 0xFAF7F0, dark: 0x141B2E)

    /// `contrastLight`/`contrastDark` replace the ramp step under Increase Contrast, so felt, lid and tag sit further apart.
    private static func dynamic(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1,
                                contrastLight: UInt32? = nil, contrastDark: UInt32? = nil) -> Color {
        Color(UIColor { traits in
            let high = traits.accessibilityContrast == .high
            // Increase Contrast: translucent hairlines and glints double in strength.
            let boost: CGFloat = high ? 2.2 : 1
            return traits.userInterfaceStyle == .dark
                ? color(high ? contrastDark ?? dark : dark, min(darkAlpha * boost, 1))
                : color(high ? contrastLight ?? light : light, min(lightAlpha * boost, 1))
        })
    }

    private static func color(_ hex: UInt32, _ alpha: CGFloat) -> UIColor {
        UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}
