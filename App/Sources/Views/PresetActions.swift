import RekkertCore
import SwiftUI

/// A preset being renamed from Home, and the name being typed for it.
struct PresetRenaming {
    var preset: Preset?
    var text = ""

    mutating func begin(_ preset: Preset) {
        text = preset.name
        self.preset = preset
    }
}

/// What Home says under its presets, in either look.
enum PresetsFooter {
    static func text(editing: Bool) -> String {
        editing
            ? "Drag to reorder. Tap one to change it."
            : AppModel.canPairWatch
            ? "Saved setups, ready on your Apple Watch in the same order. Press and hold one to edit or rename it."
            : "Saved setups. Press and hold one to edit or rename it."
    }
}

extension AppModel {
    /// Starts a preset at once, or holds it in `pending` for the step-off confirmation when
    /// starting it would take this phone off somebody else's sharing.
    func start(_ preset: Preset, orHoldIn pending: inout Preset?) {
        if store.startingOwnMatchLeavesSharing {
            pending = preset
        } else {
            store.start(preset)
        }
    }
}

extension View {
    /// Home's "Rename preset" alert. An empty name is ignored.
    func presetRenameAlert(_ renaming: Binding<PresetRenaming>) -> some View {
        modifier(PresetRenameAlert(renaming: renaming))
    }

    /// Asks before starting a preset that `AppModel.start(_:orHoldIn:)` held back.
    func presetStepOffConfirmation(_ pending: Binding<Preset?>) -> some View {
        modifier(PresetStepOff(pending: pending))
    }
}

private struct PresetRenameAlert: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var renaming: PresetRenaming

    func body(content: Content) -> some View {
        content.alert(
            "Rename preset",
            isPresented: Binding(
                get: { renaming.preset != nil },
                set: { if !$0 { renaming.preset = nil } }
            )
        ) {
            TextField("Name", text: $renaming.text)
                .textInputAutocapitalization(.words)
            Button("Cancel", role: .cancel) {}
            Button("Save") { rename() }
        }
    }

    private func rename() {
        let name = renaming.text.trimmingCharacters(in: .whitespaces)
        guard let preset = renaming.preset, !name.isEmpty else { return }
        model.store.updatePreset(preset.id) { $0.name = name }
    }
}

private struct PresetStepOff: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var pending: Preset?

    func body(content: Content) -> some View {
        content.stepOffConfirmation(isPresented: Binding(
            get: { pending != nil },
            set: { if !$0 { pending = nil } }
        )) {
            if let pending { model.store.start(pending) }
            pending = nil
        }
    }
}
