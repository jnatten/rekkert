import RekkertCore
import SwiftUI

/// A mode's glyph in full tint on a square of the same tint.
struct ModeGlyph: View {
    @Environment(\.colorScheme) private var colorScheme
    let symbol: String
    let mode: GameMode
    let side: CGFloat
    let font: Font

    var body: some View {
        let tint = GlassTheme.tint(mode)
        Image(systemName: symbol)
            .font(font.weight(.semibold))
            .foregroundStyle(tint)
            .frame(width: side, height: side)
            .background(
                tint.opacity(colorScheme == .dark ? 0.2 : 0.12),
                in: .rect(cornerRadius: side * 0.3, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}

/// One of the six ways to start, in Home's grid. Opens setup for that mode.
struct ModeTile: View {
    let mode: GameMode
    let action: () -> Void
    @ScaledMetric(relativeTo: .headline) private var glyphSide: CGFloat = 30

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    ModeGlyph(symbol: mode.symbol, mode: mode, side: glyphSide, font: .body)
                    Text(mode.title)
                        .font(.headline)
                        .foregroundStyle(GlassTheme.text)
                        .lineLimit(2)
                }
                Text(mode.subtitle)
                    .font(.footnote)
                    .foregroundStyle(GlassTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
            .contentShape(.rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(mode.title), \(mode.subtitle)")
    }
}
