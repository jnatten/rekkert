import RekkertCore
import SwiftUI

/// A saved setup on Home. One tap starts it; press and hold to change, rename or delete it.
struct PresetCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let preset: Preset
    let onStart: () -> Void
    let onEdit: () -> Void
    let onRename: () -> Void
    let onDelete: () -> Void
    @ScaledMetric(relativeTo: .title3) private var glyphSide: CGFloat = 34
    @ScaledMetric(relativeTo: .title3) private var playSide: CGFloat = 30

    var body: some View {
        Button(action: onStart) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    ModeGlyph(
                        symbol: preset.configuration.symbol,
                        mode: GameMode(preset.configuration),
                        side: glyphSide,
                        font: .title3
                    )
                    Spacer(minLength: 8)
                    Image(systemName: "play.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(GlassTheme.accentText)
                        .frame(width: playSide, height: playSide)
                        .background(GlassTheme.accentText.opacity(colorScheme == .dark ? 0.18 : 0.12), in: .circle)
                }
                Text(preset.name)
                    .font(.headline)
                    .foregroundStyle(GlassTheme.text)
                    .lineLimit(2)
                    .padding(.top, 10)
                Text(preset.configuration.summary)
                    .font(.footnote)
                    .foregroundStyle(GlassTheme.secondary)
                    .lineLimit(3)
                    .padding(.top, 2)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
            .contentShape(.contextMenuPreview, .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
            .contentShape(.rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Edit…", systemImage: "slider.horizontal.3", action: onEdit)
            Button("Rename…", systemImage: "pencil", action: onRename)
            Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
        }
        .accessibilityLabel("\(preset.name), \(preset.configuration.summary)")
    }
}

extension View {
    /// The new look asks before a preset goes, from the card's menu or the Presets sheet.
    func presetDeleteConfirmation(_ deleting: Binding<Preset?>) -> some View {
        modifier(PresetDeleteConfirmation(deleting: deleting))
    }
}

private struct PresetDeleteConfirmation: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var deleting: Preset?

    func body(content: Content) -> some View {
        content.confirmationDialog(
            deleting.map { "Delete “\($0.name)”?" } ?? "",
            isPresented: Binding(
                get: { deleting != nil },
                set: { if !$0 { deleting = nil } }
            ),
            titleVisibility: .visible,
            presenting: deleting
        ) { preset in
            Button("Delete", role: .destructive) { model.store.removePreset(preset.id) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            if AppModel.canPairWatch {
                Text("It goes from your Apple Watch too.")
            }
        }
    }
}
