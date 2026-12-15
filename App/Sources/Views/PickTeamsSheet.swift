import RekkertCore
import SwiftUI

/// The teams for the round in play, or for the next one, set by swapping two players at a time,
/// so the line-up is whole at every tap. Nothing reaches another device until it is confirmed.
struct PickTeamsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.teamPalette) private var palette
    @State private var draft: LineupDraft?
    @State private var selected: PlayerID?

    private var session: FriendlySession? {
        guard case .friendly(let value)? = model.store.state else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            Group {
                if let session, let draft {
                    List {
                        side(.a, draft, in: session)
                        side(.b, draft, in: session)
                        if !draft.sitOuts.isEmpty { bench(draft, in: session) }
                        notes(draft, in: session)
                    }
                } else {
                    ContentUnavailableView("No round", systemImage: "sportscourt")
                }
            }
            .navigationTitle(draft.map { PickText.sheetTitle($0.pickable) } ?? PickText.pickTeams)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if let draft {
                        Button(PickText.confirm(draft.pickable)) {
                            model.store.pickTeams(draft)
                            dismiss()
                        }
                    }
                }
            }
        }
        .onAppear {
            if draft == nil { draft = session?.lineupDraft() }
        }
        .onChange(of: session?.pickableRound) { _, now in
            if now != draft?.pickable { dismiss() }
        }
        .onChange(of: model.store.canPickTeams) { _, can in
            if !can { dismiss() }
        }
    }

    private func side(_ side: TeamSide, _ draft: LineupDraft, in session: FriendlySession) -> some View {
        Section {
            ForEach(draft.teams[side], id: \.self) { row($0, in: session) }
        } header: {
            HStack(spacing: 6) {
                Circle().fill(palette.color(side)).frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                Text(draft.teams[side].map(session.name).joined(separator: " & "))
            }
        } footer: {
            if side == .a { Text(PickText.hint) }
        }
    }

    private func bench(_ draft: LineupDraft, in session: FriendlySession) -> some View {
        Section("Sitting out") {
            ForEach(draft.sitOuts, id: \.self) { row($0, in: session) }
        }
    }

    @ViewBuilder
    private func notes(_ draft: LineupDraft, in session: FriendlySession) -> some View {
        let unkept = draft.unkept(in: session)
        let turnsAway = PickText.turnsAway(model.store.olderPeersTurnedAwayByPicking)
        if !unkept.isEmpty || turnsAway != nil {
            Section {
                ForEach(unkept, id: \.self) { rule in
                    Label(PairingText.unkept(rule, in: session, offered: true), systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if let turnsAway {
                    Label(turnsAway, systemImage: "iphone.slash")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func row(_ player: PlayerID, in session: FriendlySession) -> some View {
        let isSelected = selected == player
        return Button {
            tap(player)
        } label: {
            HStack {
                Text(session.name(player))
                    .foregroundStyle(Color.primary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                }
            }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func tap(_ player: PlayerID) {
        guard let chosen = selected else {
            selected = player
            return
        }
        if chosen != player, let draft, let session {
            let next = draft.swapping(chosen, player)
            if next != draft {
                self.draft = next
                AccessibilityNotification.Announcement(PickText.swapped(chosen, player, in: session)).post()
            }
        }
        selected = nil
    }
}
