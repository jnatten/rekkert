import RekkertCore
import SwiftUI

extension View {
    /// A size picked for the wrist that still grows with the reader's text size.
    func watchFont(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default,
        relativeTo style: Font.TextStyle = .footnote
    ) -> some View {
        modifier(WatchFont(size: size, weight: weight, design: design, style: style))
    }

    func watchCard(padding: CGFloat = 10) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GlassTheme.card, in: .rect(cornerRadius: 16, style: .continuous))
    }

    func watchPrimaryButton() -> some View {
        buttonStyle(.borderedProminent)
            .tint(GlassTheme.accentFill)
            .foregroundStyle(.white)
    }
}

private struct WatchFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let weight: Font.Weight
    let design: Font.Design

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, style: Font.TextStyle) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

/// A row of the watch's lists of things to do: a glass capsule, or a solid one where the
/// watch has no glass.
struct WatchGlassRowStyle: ButtonStyle {
    var tint: Color?
    var alignment: Alignment = .leading

    func makeBody(configuration: Configuration) -> some View {
        WatchGlassRowBody(configuration: configuration, tint: tint, alignment: alignment)
    }
}

private struct WatchGlassRowBody: View {
    @Environment(\.isEnabled) private var isEnabled
    let configuration: ButtonStyleConfiguration
    let tint: Color?
    let alignment: Alignment

    var body: some View {
        configuration.label
            .watchFont(14, weight: .medium)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .multilineTextAlignment(alignment == .leading ? .leading : .center)
            .foregroundStyle(tint ?? GlassTheme.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 38, alignment: alignment)
            .background((tint ?? .clear).opacity(0.22), in: Capsule())
            .glassSurface(in: Capsule())
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.65 : 1) : 0.4)
    }
}

struct WatchGlassRow: View {
    let title: String
    let systemImage: String?
    var tint: Color?
    var role: ButtonRole?
    var alignment: Alignment = .leading
    let action: () -> Void

    init(
        _ title: String,
        systemImage: String? = nil,
        tint: Color? = nil,
        role: ButtonRole? = nil,
        alignment: Alignment = .leading,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
        self.role = role
        self.alignment = alignment
        self.action = action
    }

    var body: some View {
        Button(role: role, action: action) {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
        .buttonStyle(WatchGlassRowStyle(tint: tint, alignment: alignment))
    }
}

/// Both of a court's colours, in the new look's shades.
struct WatchCourtSwatch: View {
    @Environment(\.refreshedPalette) private var palette
    let index: Int
    var size: CGFloat = 8

    var body: some View {
        let court = palette.court(index)
        HStack(spacing: 0) {
            court.color(.a)
            court.color(.b)
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.25))
        .accessibilityHidden(true)
    }
}
