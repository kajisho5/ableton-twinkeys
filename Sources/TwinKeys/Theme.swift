#if os(macOS)
import AppKit
import SwiftUI

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    /// A color that follows the system appearance (light / dark).
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        })
    }
}

/// All colors and sizes in one place (docs/design-review-2026-12.md). No color while everything is
/// fine; yellow needs attention; red is only the button that stops the sound.
enum Theme {
    static let windowBackground = Color.dynamic(light: 0xF4F3F0, dark: 0x1E2023)
    static let groupBackground = Color.dynamic(light: 0xFFFFFF, dark: 0x282B2F)
    static let sidebar = Color.dynamic(light: 0xEBE9E4, dark: 0x191B1E)
    static let sidebarSelection = Color.dynamic(light: 0xD9D6CF, dark: 0x34383E)
    static let separator = Color.dynamic(light: 0xD9D7D1, dark: 0x3C4046)
    static let textPrimary = Color.dynamic(light: 0x1B1D20, dark: 0xF1EFEA)
    static let textSecondary = Color.dynamic(light: 0x5C6168, dark: 0xA9AEB6)
    static let warning = Color.dynamic(light: 0x855600, dark: 0xF2B33D)
    static let warningBackground = Color.dynamic(light: 0xFBF0D6, dark: 0x33290F)
    static let stop = Color.dynamic(light: 0xB3261E, dark: 0xEF5B5B)
    static let stopBackground = Color.dynamic(light: 0xFBEAE8, dark: 0x3A1A1C)
    static let stopHover = Color.dynamic(light: 0xF8DFDC, dark: 0x331719)
    static let buttonBackground = Color.dynamic(light: 0xFFFFFF, dark: 0x34383E)
    static let buttonHover = Color.dynamic(light: 0xEFEEEA, dark: 0x3E434A)
    static let buttonPressed = Color.dynamic(light: 0xE2E0DA, dark: 0x494F57)
    static let buttonBorder = Color.dynamic(light: 0x9A9DA3, dark: 0x5B616A)

    static let body: CGFloat = 13
    static let caption: CGFloat = 12
    static let cellText: CGFloat = 14
    static let columnTitle: CGFloat = 17
    static let headline: CGFloat = 20
    static let pageTitle: CGFloat = 21
    static let controlHeight: CGFloat = 28
    static let outerPadding: CGFloat = 20
    static let groupRadius: CGFloat = 10
    static let buttonRadius: CGFloat = 7
    /// The main table's first column (row names).
    static let labelColumn: CGFloat = 126
    static let minWindow = CGSize(width: 440, height: 330)
    static let mainWindow = CGSize(width: 600, height: 500)
}
#endif
