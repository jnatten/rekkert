import RekkertCore
import SwiftUI

/// The in-play pairing rules in the new look, over the same rules and notes as classic.
struct RefreshedPairingRulesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var rules: [PairingRule]
    let players: [Player]
    let forecast: PairingForecast?
    let notes: [String]
    let onSave: () -> Void
    @State private var editing: PairingRuleEdit?

    var body: some View {
        NavigationStack {
            List {
                PairingRulesSection(rules: $rules, editing: $editing, players: players, forecast: forecast, notes: notes)
                    .listRowBackground(GlassTheme.card)
            }
            .pairingRuleSheet($editing, rules: $rules, players: players)
            .scrollContentBackground(.hidden)
            .background(GlassTheme.background.ignoresSafeArea())
            .tint(GlassTheme.accentText)
            .navigationTitle("Pairing rules")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave()
                        dismiss()
                    }
                    .disabled(!rules.conflicts.isEmpty)
                }
            }
        }
    }
}
