import SwiftUI

/// "‹ Round n of m ›" in a glass capsule, its ends closed at the first and the newest round.
struct RoundSwitcher: View {
    let index: Int
    let count: Int
    let onPrevious: () -> Void
    let onNext: () -> Void

    private var hasPrevious: Bool { index > 0 }
    private var hasNext: Bool { index < count - 1 }

    var body: some View {
        HStack(spacing: 0) {
            chevron("Previous round", "chevron.left", isEnabled: hasPrevious, action: onPrevious)
            Text("Round \(index + 1) of \(count)")
                .font(.body.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .padding(.horizontal, 2)
                .accessibilityHidden(true)
            chevron("Next round", "chevron.right", isEnabled: hasNext, action: onNext)
        }
        .padding(.horizontal, 2)
        .glassSurface(in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Round")
        .accessibilityValue("\(index + 1) of \(count)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if hasNext { onNext() }
            case .decrement: if hasPrevious { onPrevious() }
            @unknown default: break
            }
        }
    }

    private func chevron(_ title: String, _ symbol: String, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.bold))
                .foregroundStyle(GlassTheme.accentText)
                .frame(width: GlassTheme.control, height: GlassTheme.control)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.28)
        .accessibilityLabel(title)
    }
}
