import RekkertCore
import SwiftUI

/// Home's presets to put in order, change or remove. The order is the watch's too.
struct EditPresetsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var editingPreset: Preset?
    @State private var deletingPreset: Preset?
    @ScaledMetric(relativeTo: .body) private var glyphSide: CGFloat = 30

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(model.store.presets.presets) { preset in
                        Button {
                            editingPreset = preset
                        } label: {
                            HStack(spacing: 12) {
                                ModeGlyph(
                                    symbol: preset.configuration.symbol,
                                    mode: GameMode(preset.configuration),
                                    side: glyphSide,
                                    font: .body
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name)
                                        .foregroundStyle(GlassTheme.text)
                                    Text(preset.configuration.summary)
                                        .font(.footnote)
                                        .foregroundStyle(GlassTheme.secondary)
                                }
                            }
                        }
                        .accessibilityLabel("\(preset.name), \(preset.configuration.summary)")
                    }
                    .onMove { model.store.movePresets(fromOffsets: $0, toOffset: $1) }
                    .onDelete { offsets in
                        deletingPreset = offsets.first.map { model.store.presets.presets[$0] }
                    }
                } footer: {
                    Text(PresetsFooter.text(editing: true))
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Presets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .presetDeleteConfirmation($deletingPreset)
            .sheet(item: $editingPreset) { preset in
                NewSessionView(editing: preset)
            }
            .onChange(of: model.store.presets.isEmpty) { _, isEmpty in
                if isEmpty { dismiss() }
            }
        }
    }
}
