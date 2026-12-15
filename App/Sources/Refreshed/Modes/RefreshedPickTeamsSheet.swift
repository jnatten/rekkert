import RekkertCore
import SwiftUI

/// The teams for the round in play, or for the next one, set by swapping two players at a time.
/// Nothing reaches another device until it is confirmed.
struct RefreshedPickTeamsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.refreshedPalette) private var palette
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
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            footer(PickText.hint)
                            side(.a, draft, in: session)
                            side(.b, draft, in: session)
                            if !draft.sitOuts.isEmpty {
                                header("Sitting out").padding(.top, 12)
                                card(draft.sitOuts, in: session)
                            }
                            notes(draft, in: session)
                        }
                        .padding(.horizontal, GlassTheme.margin)
                        .padding(.vertical, 8)
                    }
                } else {
                    ContentUnavailableView("No round", systemImage: "sportscourt")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassTheme.background.ignoresSafeArea())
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

    @ViewBuilder
    private func side(_ side: TeamSide, _ draft: LineupDraft, in session: FriendlySession) -> some View {
        HStack(spacing: 6) {
            Circle().fill(palette.color(side)).frame(width: 9, height: 9)
                .accessibilityHidden(true)
            Text(draft.teams[side].map(session.name).joined(separator: " & "))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GlassTheme.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.top, side == .b ? 12 : 0)
        card(draft.teams[side], in: session)
    }

    private func card(_ players: [PlayerID], in session: FriendlySession) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(players.enumerated()), id: \.element) { index, player in
                if index > 0 { divider }
                row(player, in: session)
            }
        }
        .padding(.vertical, 4)
        .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
    }

    private func row(_ player: PlayerID, in session: FriendlySession) -> some View {
        let isSelected = selected == player
        return Button {
            tap(player)
        } label: {
            HStack(spacing: 12) {
                Text(session.name(player))
                    .foregroundStyle(GlassTheme.text)
                Spacer(minLength: 8)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(GlassTheme.accentText)
                }
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: GlassTheme.control + 6, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func notes(_ draft: LineupDraft, in session: FriendlySession) -> some View {
        let unkept = draft.unkept(in: session)
        let turnsAway = PickText.turnsAway(model.store.olderPeersTurnedAwayByPicking)
        if !unkept.isEmpty || turnsAway != nil {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(unkept, id: \.self) { rule in
                    Label(PairingText.unkept(rule, in: session, offered: true), systemImage: "exclamationmark.triangle")
                }
                if let turnsAway {
                    Label(turnsAway, systemImage: "iphone.slash")
                }
            }
            .font(.footnote)
            .foregroundStyle(GlassTheme.secondary)
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
    }

    private func header(_ text: String) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(GlassTheme.secondary)
            .padding(.horizontal, 16)
    }

    private func footer(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(GlassTheme.secondary)
            .padding(.horizontal, 16)
    }

    private var divider: some View {
        Rectangle().fill(GlassTheme.hairline).frame(height: 1).padding(.leading, 16)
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
