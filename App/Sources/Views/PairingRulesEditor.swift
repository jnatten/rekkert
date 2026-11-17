import RekkertCore
import SwiftUI

struct PairingRulesSection: View {
    @Binding var rules: [PairingRule]
    @Binding var editing: PairingRuleEdit?
    let players: [Player]
    var forecast: PairingForecast?
    var kinds: [PairingRule.Kind] = [.apart, .together]
    var notes: [String] = []

    private var session: FriendlySession { FriendlySession(players: players, pairingRules: rules) }

    var body: some View {
        Section {
            if players.count >= 4 {
                ForEach(rules) { rule in
                    Button { editing = PairingRuleEdit(kind: rule.kind, rule: rule) } label: {
                        HStack {
                            Text(PairingText.rule(rule, in: session))
                            Spacer()
                            if clashing.contains(rule.id) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange)
                                    .accessibilityLabel("Clashes with another rule")
                            }
                        }
                    }
                    .tint(.primary)
                }
                .onDelete { rules.remove(atOffsets: $0) }

                if kinds.contains(.apart) {
                    Button("Keep players apart…", systemImage: "person.2.slash") { editing = PairingRuleEdit(kind: .apart) }
                }
                if kinds.contains(.together) {
                    Button("Keep two together…", systemImage: "person.2") { editing = PairingRuleEdit(kind: .together) }
                }
            }
        } header: {
            Text("Pairing")
        } footer: {
            footer
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(footerLines + notes, id: \.self) { Text($0) }
        }
    }

    private var footerLines: [String] {
        if players.count < 4 { return ["Pairing rules apply when four or more play doubles."] }
        if rules.isEmpty { return ["Say who should never be partners, or who always should, to even the matches."] }
        if !rules.conflicts.isEmpty { return rules.conflicts.map { PairingText.conflict($0, in: session, rules: rules) } }
        return forecast.flatMap { PairingText.forecast($0, in: session) }.map { [$0] } ?? []
    }

    private var clashing: Set<UUID> { Set(rules.conflicts.flatMap(\.rules)) }
}

struct PairingRuleEdit: Identifiable {
    let id = UUID()
    var kind: PairingRule.Kind
    var rule: PairingRule?
}

extension View {
    /// Goes on the Form, never on the Section: a Section hands its modifiers to every row, and
    /// one sheet per row means a tap opens several, which throws away the screen underneath.
    func pairingRuleSheet(
        _ editing: Binding<PairingRuleEdit?>, rules: Binding<[PairingRule]>, players: [Player]
    ) -> some View {
        modifier(PairingRuleSheetPresenter(editing: editing, rules: rules, players: players))
    }
}

private struct PairingRuleSheetPresenter: ViewModifier {
    @Binding var editing: PairingRuleEdit?
    @Binding var rules: [PairingRule]
    let players: [Player]

    func body(content: Content) -> some View {
        content
            .task {
                #if DEBUG
                if let kind = DemoLaunch.ruleSheet.flatMap(PairingRule.Kind.init(rawValue:)) {
                    editing = PairingRuleEdit(kind: kind, rule: rules.first { $0.kind == kind })
                }
                #endif
            }
            .sheet(item: $editing) { edited in
                PairingRuleSheet(
                    kind: edited.kind, players: players, original: edited.rule,
                    others: rules.filter { $0.id != edited.rule?.id }
                ) { saved in
                    if let index = rules.firstIndex(where: { $0.id == saved.id }) {
                        rules[index] = saved
                    } else {
                        rules.append(saved)
                    }
                }
            }
    }
}

struct PairingRuleSheet: View {
    @Environment(\.dismiss) private var dismiss
    let kind: PairingRule.Kind
    let players: [Player]
    let original: PairingRule?
    var others: [PairingRule] = []
    let onDone: (PairingRule) -> Void
    @State private var picked: [PlayerID]

    init(
        kind: PairingRule.Kind, players: [Player], original: PairingRule?, others: [PairingRule] = [],
        onDone: @escaping (PairingRule) -> Void
    ) {
        self.kind = kind
        self.players = players
        self.original = original
        self.others = others
        self.onDone = onDone
        _picked = State(initialValue: original?.players ?? [])
    }

    @State private var newID = UUID()

    private var rule: PairingRule { PairingRule(id: original?.id ?? newID, kind: kind, players: picked) }

    private var clashes: [PairingConflict] {
        guard rule.isWellFormed else { return [] }
        return (others + [rule]).conflicts.filter { $0.rules.contains(rule.id) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(players) { player in
                        Button { toggle(player.id) } label: {
                            HStack {
                                Text(player.name)
                                Spacer()
                                if picked.contains(player.id) {
                                    Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                        .tint(.primary)
                        .accessibilityAddTraits(picked.contains(player.id) ? .isSelected : [])
                    }
                } footer: {
                    if let clash = clashes.first {
                        Text(PairingText.conflict(clash, in: FriendlySession(players: players), rules: others + [rule]))
                    } else {
                        Text(kind == .apart
                            ? "None of these will be partners. They can still play against each other."
                            : "These two will be partners whenever both are on court. If one sits out, the other plays with whoever is drawn.")
                    }
                }
            }
            .navigationTitle(kind == .apart ? "Keep apart" : "Keep together")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onDone(rule)
                        dismiss()
                    }
                    .disabled(!rule.isWellFormed || !clashes.isEmpty)
                }
            }
        }
    }

    private func toggle(_ id: PlayerID) {
        if let index = picked.firstIndex(of: id) {
            picked.remove(at: index)
            return
        }
        picked.append(id)
        if kind == .together, picked.count > 2 { picked.removeFirst() }
    }
}

struct PairingRulesSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let session: FriendlySession
    @State private var rules: [PairingRule]
    @State private var editing: PairingRuleEdit?

    init(session: FriendlySession) {
        self.session = session
        _rules = State(initialValue: session.pairingRules)
    }

    private var edited: FriendlySession {
        var edited = session
        edited.pairingRules = rules.pruned(to: session.players.map(\.id))
        return edited
    }

    private var notes: [String] {
        var notes = ["Changes apply from the next round. The round being played stays as it is."]
        if session.activeRules.isEmpty, !edited.activeRules.isEmpty,
           let line = PairingText.turnedAway(model.store.olderPeersTurnedAway(ifNeeding: 3)) {
            notes.append(line)
        }
        return notes
    }

    var body: some View {
        LookSwitch {
            NavigationStack {
                Form {
                    PairingRulesSection(
                        rules: $rules, editing: $editing, players: session.players, forecast: edited.forecast(), notes: notes
                    )
                }
                .pairingRuleSheet($editing, rules: $rules, players: session.players)
                .navigationTitle("Pairing rules")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            model.store.setPairingRules(rules)
                            dismiss()
                        }
                        .disabled(!rules.conflicts.isEmpty)
                    }
                }
            }
        } refreshed: {
            RefreshedPairingRulesSheet(rules: $rules, players: session.players, forecast: edited.forecast(), notes: notes) {
                model.store.setPairingRules(rules)
            }
        }
    }
}
