import RekkertCore
import SwiftUI

/// The sets, the games and what the point is, in one line under a landscape board.
struct ContextCapsule: View {
    enum Style {
        case glass, dark, blackout
    }

    let snapshot: ScoreboardSnapshot
    let layout: ScoreboardLayout
    var style: Style = .glass

    var body: some View {
        HStack(spacing: 8) {
            if let games = snapshot.games {
                ForEach(Array(snapshot.completedSets.enumerated()), id: \.offset) { _, set in
                    Text(pair(set.games)).foregroundStyle(.secondary)
                }
                Text(pair(games)).fontWeight(.bold)
                Text(verbatim: "·").foregroundStyle(.secondary)
            }
            Text(snapshot.detail)
                .foregroundStyle(snapshot.isSuddenDeath ? AnyShapeStyle(GlassTheme.tint(.friendly)) : AnyShapeStyle(.primary))
            if let countdown = snapshot.countdown {
                Text(verbatim: "·").foregroundStyle(.secondary)
                RoundCountdownText(clock: countdown)
            } else if let start = snapshot.clockStart {
                Text(verbatim: "·").foregroundStyle(.secondary)
                ElapsedClockText(start: start).fixedSize()
            }
        }
        .font(.subheadline.weight(.semibold).monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .modifier(Surface(style: style))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .combine)
    }

    private func pair(_ games: BySide<Int>) -> String {
        let shown = layout.asShown(games)
        return "\(shown.left)–\(shown.right)"
    }

    private struct Surface: ViewModifier {
        let style: Style

        func body(content: Content) -> some View {
            switch style {
            case .glass:
                content.glassSurface(in: Capsule())
            case .dark:
                content
                    .foregroundStyle(.white)
                    .background(.black.opacity(0.45), in: .capsule)
                    .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1))
                    .environment(\.colorScheme, .dark)
            case .blackout:
                content
                    .foregroundStyle(.white)
                    .background(Color(hex: 0x1C1C1E).opacity(0.88), in: .capsule)
                    .environment(\.colorScheme, .dark)
            }
        }
    }
}
