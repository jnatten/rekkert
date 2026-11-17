import SwiftUI

extension View {
    /// The system's glass where the platform has it; a solid fill on older watches.
    @ViewBuilder
    func glassSurface<S: Shape>(in shape: S) -> some View {
        #if os(watchOS)
        if #available(watchOS 26, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(GlassTheme.raised, in: shape)
        }
        #else
        glassEffect(.regular, in: shape)
        #endif
    }

    func refreshedCard(padding: CGFloat = 12) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity)
            .background(GlassTheme.card, in: .rect(cornerRadius: 20, style: .continuous))
    }

    /// Anything written on a team colour sits on this, never on glass.
    func darkTintChip() -> some View {
        padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(GlassTheme.chip, in: .capsule)
            .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 1))
    }
}

struct GlassCircleButton: View {
    let title: String
    let systemImage: String
    var role: ButtonRole?
    let action: () -> Void

    init(_ title: String, systemImage: String, role: ButtonRole? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.action = action
    }

    var body: some View {
        Button(role: role, action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .frame(width: GlassTheme.control, height: GlassTheme.control)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassSurface(in: Circle())
        .accessibilityLabel(title)
    }
}

/// Two to four controls floating together, as iOS 26 toolbars do.
struct GlassCapsuleGroup<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 0) {
            content
                .labelStyle(.iconOnly)
                .font(.body.weight(.semibold))
                .frame(minWidth: GlassTheme.control, minHeight: GlassTheme.control)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 4)
        .glassSurface(in: Capsule())
    }
}
