import SwiftUI

/// A heading over one of Home's groups.
struct HomeHeading<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(GlassTheme.text)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 10)
    }
}

extension HomeHeading where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title: title) { EmptyView() }
    }
}

/// Small print under one of Home's groups, which is where its rules are said.
struct HomeFooter<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            content()
        }
        .font(.footnote)
        .foregroundStyle(GlassTheme.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}

/// One row in a Home card: a glyph, what it does, and a line under it.
struct HomeCardRow: View {
    let title: String
    var subtitle: String?
    let symbol: String
    var role: ButtonRole?
    /// One width for every glyph, so a wide one does not push its title out of line.
    @ScaledMetric(relativeTo: .title3) private var glyphWidth: CGFloat = HomeCardRow.glyphWidth

    static let glyphWidth: CGFloat = 34

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(role == .destructive ? GlassTheme.destructive : GlassTheme.accentText)
                .frame(width: glyphWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(role == .destructive ? GlassTheme.destructive : GlassTheme.text)
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(GlassTheme.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: GlassTheme.control)
        .contentShape(.rect)
    }
}

extension View {
    /// Home's solid card.
    func homeCard() -> some View {
        background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
            .padding(.horizontal, GlassTheme.margin)
    }
}

/// A hairline between rows of a Home card, inset past the glyph.
struct HomeCardDivider: View {
    @Environment(\.displayScale) private var displayScale
    @ScaledMetric(relativeTo: .title3) private var glyphWidth: CGFloat = HomeCardRow.glyphWidth

    var body: some View {
        Rectangle()
            .fill(GlassTheme.hairline)
            .frame(height: 1 / displayScale)
            .padding(.leading, 16 + glyphWidth + 12)
    }
}
