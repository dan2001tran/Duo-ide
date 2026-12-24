import SwiftUI
import UIKit

/// Liquid Glass: a soft wash of colour behind everything, glass on top of it, one clear blue for the tint.
/// Neutrals stay cool and quiet; green and red stay reserved for added and removed.
enum Theme {
    /// The wash behind the whole app. Glass only looks like glass when there is colour behind it to bend.
    static let backdrop = LinearGradient(colors: [
        dynamic(light: 0xD3E6FF, dark: 0x081A38, contrastLight: 0xE6F0FF, contrastDark: 0x030913),
        dynamic(light: 0xF1F5FC, dark: 0x020408, contrastLight: 0xFFFFFF, contrastDark: 0x000000),
        dynamic(light: 0xCDEFF0, dark: 0x042029, contrastLight: 0xE4F6F7, contrastDark: 0x020D10),
    ], startPoint: .topLeading, endPoint: .bottomTrailing)
    /// Tint inside the focused lid's glass: enough body to keep code readable, thin enough to let the wash through.
    static let lid = dynamic(light: 0xFFFFFF, dark: 0x05080F, lightAlpha: 0.25, darkAlpha: 0.6)
    /// A faint pane with no glass of its own: lids behind the focused one, and the closed file list.
    static let lidDimmed = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.4, darkAlpha: 0.06)
    /// Accession tag band on top of a lid.
    static let tag = dynamic(light: 0x0A4FA8, dark: 0xBFDCFF, lightAlpha: 0.07, darkAlpha: 0.1)
    /// The single hairline every divider and lid edge uses.
    static let hairline = dynamic(light: 0x0B2A55, dark: 0xDCEBFF, lightAlpha: 0.13, darkAlpha: 0.18)
    /// The app tint and the changed-file mark; dark enough in light mode to double as small text.
    static let accent = dynamic(light: 0x0059C2, dark: 0x6CB8FF, contrastLight: 0x00418F, contrastDark: 0x9BD0FF)
    /// Added and removed as text. System green and red stay for bands and the rail; on light glass they are too light to read.
    static let addedInk = dynamic(light: 0x17692B, dark: 0x30D158)
    static let removedInk = dynamic(light: 0xB3261E, dark: 0xFF7A72)
    /// Ink on an accent fill.
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x04142B)

    /// `contrastLight`/`contrastDark` replace the ramp step under Increase Contrast, so the wash flattens and text gains contrast.
    private static func dynamic(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1,
                                contrastLight: UInt32? = nil, contrastDark: UInt32? = nil) -> Color {
        Color(UIColor { traits in
            let high = traits.accessibilityContrast == .high
            // Increase Contrast: translucent tokens double in strength, which also makes lids nearly solid.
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
