import RekkertCore
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The new look's tokens. Named apart from SwiftUI's own `Glass`, which is the material.
enum GlassTheme {
    static let background = adaptive(dark: 0x000000, light: 0xF2F2F7)
    static let card = adaptive(dark: 0x1C1C1E, light: 0xFFFFFF)
    static let raised = adaptive(dark: 0x2C2C2E, light: 0xE5E5EA)
    static let text = adaptive(dark: 0xFFFFFF, light: 0x000000)
    static let secondary = adaptive(dark: 0xA1A1A6, light: 0x6C6C70)
    static let hairline = adaptive(dark: 0xFFFFFF, darkOpacity: 0.12, light: 0x000000, lightOpacity: 0.10)
    static let track = adaptive(dark: 0xFFFFFF, darkOpacity: 0.14, light: 0x000000, lightOpacity: 0.08)
    static let accentText = adaptive(dark: 0x0A84FF, light: 0x0066D6)
    static let accentFill = Color(hex: 0x0A66F0)
    static let selectedText = adaptive(dark: 0x64B2FF, light: 0x0066D6)
    static let destructive = adaptive(dark: 0xFF453A, light: 0xD70015)
    static let settled = adaptive(dark: 0x30D158, light: 0x1A7F37)
    /// Behind anything written on a team colour.
    static let chip = Color.black.opacity(0.18)

    static let cardRadius: CGFloat = 26
    static let panelRadius: CGFloat = 30
    static let panelGap: CGFloat = 8
    static let margin: CGFloat = 16
    static let cardSpacing: CGFloat = 12
    static let control: CGFloat = 44

    static func tint(_ mode: GameMode) -> Color {
        switch mode {
        case .traditional: adaptive(dark: 0x0A84FF, light: 0x0066D6)
        case .pointCount: adaptive(dark: 0x40C8E0, light: 0x0A7C91)
        case .winnerCourt: adaptive(dark: 0x8482FF, light: 0x4B48C8)
        case .friendly: adaptive(dark: 0xFF9F0A, light: 0xC25400)
        case .americano: adaptive(dark: 0x30D158, light: 0x1A7F37)
        case .mexicano: adaptive(dark: 0xFF6482, light: 0xD3164A)
        }
    }

    static func scoreFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    /// Nonisolated, like `RefreshedPalette.color`: SwiftUI resolves a dynamic colour on its render
    /// thread, and a provider that inherited the target's main-actor default traps there.
    nonisolated static func adaptive(
        dark: Int, darkOpacity: Double = 1,
        light: Int, lightOpacity: Double = 1
    ) -> Color {
        #if os(watchOS)
        Color(hex: dark).opacity(darkOpacity)
        #else
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(rgb: TeamShades.RGB(hex: dark), alpha: darkOpacity)
                : UIColor(rgb: TeamShades.RGB(hex: light), alpha: lightOpacity)
        })
        #endif
    }
}

extension Color {
    nonisolated init(hex: Int) {
        self.init(TeamShades.RGB(hex: hex))
    }

    nonisolated init(_ rgb: TeamShades.RGB) {
        self.init(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

#if canImport(UIKit) && !os(watchOS)
extension UIColor {
    nonisolated convenience init(rgb: TeamShades.RGB, alpha: Double = 1) {
        self.init(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha)
    }
}
#endif

/// Which colour each side is drawn in, in the new look. The same questions as `TeamPalette`,
/// answered from `TeamShades`.
struct RefreshedPalette: Sendable, Hashable {
    var isSwapped = false
    /// Courts turned round on their own, read against `isSwapped`.
    var swappedCourts: Set<Int> = []
    var court = 0

    init(isSwapped: Bool = false, swappedCourts: Set<Int> = []) {
        self.isSwapped = isSwapped
        self.swappedCourts = swappedCourts
    }

    init(display: DisplayPreferences) {
        self.init(isSwapped: display.areColorsSwapped, swappedCourts: Set(display.swappedCourts))
    }

    func court(_ index: Int) -> RefreshedPalette {
        var palette = self
        palette.court = index
        return palette
    }

    nonisolated func color(_ side: TeamSide) -> Color {
        #if os(watchOS)
        Color(shade(side).dark)
        #else
        let shade = shade(side)
        return Color(UIColor { traits in
            UIColor(rgb: traits.userInterfaceStyle == .dark ? shade.dark : shade.light)
        })
        #endif
    }

    func ink(_ side: TeamSide) -> Color { Color(shade(side).ink) }

    func blackoutInk(_ side: TeamSide) -> Color { Color(shade(side).blackoutInk) }

    func name(_ side: TeamSide) -> String { shade(side).name }

    private nonisolated func shade(_ side: TeamSide) -> TeamShades.Shade {
        let pair = TeamShades.pair(forCourt: court)
        return ((isSwapped != swappedCourts.contains(court)) ? side.other : side) == .a ? pair.a : pair.b
    }
}

extension EnvironmentValues {
    @Entry var refreshedPalette = RefreshedPalette()
}
