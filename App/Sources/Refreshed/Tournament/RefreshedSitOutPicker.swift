import RekkertCore
import SwiftUI

/// Who sits the round in play out, for when the draw benched somebody who is here and not
/// somebody who is late. The round is drawn again around the pick.
struct RefreshedSitOutPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var pick = SitOutPick()

    private var tournament: Tournament? { TournamentView.tournament(model) }

    var body: some View {
        NavigationStack {
            Group {
                if let tournament, let round = tournament.currentRound {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            players(tournament, round)
                            preview(tournament)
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
            .navigationTitle("Who sits out?")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                #if DEBUG
                if let name = DemoLaunch.sitOutPick,
                   let player = tournament?.players.first(where: { $0.name == name }) {
                    pick = SitOutPick(chosen: [player.id])
                }
                #endif
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Redraw", action: redraw)
                        .disabled(redrawn == nil)
                }
            }
        }
    }

    @ViewBuilder
    private func players(_ tournament: Tournament, _ round: Round) -> some View {
        let notes = SitOutPick.notes(in: tournament)
        header("Round \(round.index + 1)")
        VStack(spacing: 0) {
            ForEach(Array(tournament.players.enumerated()), id: \.element.id) { index, player in
                if index > 0 { divider }
                let isChosen = pick.chosen.contains(player.id)
                Button {
                    pick.toggle(player.id, in: tournament)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(player.name)
                                .foregroundStyle(GlassTheme.text)
                            if let note = notes[player.id] {
                                Text(note)
                                    .font(.caption)
                                    .foregroundStyle(GlassTheme.secondary)
                            }
                        }
                        Spacer(minLength: 8)
                        if isChosen {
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
                .disabled(pick.isClosed(player.id, in: tournament))
                .opacity(pick.isClosed(player.id, in: tournament) ? 0.4 : 1)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
        .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
        footer(SitOutPick.footer(for: tournament))
    }

    @ViewBuilder
    private func preview(_ tournament: Tournament) -> some View {
        if !tournament.canRedrawCurrentRound {
            Text(SitOutPick.tooLate)
                .foregroundStyle(GlassTheme.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
                .padding(.top, 12)
        } else if let bench = pick.preview(in: tournament) {
            header("Sitting out").padding(.top, 12)
            VStack(spacing: 0) {
                ForEach(Array(bench.enumerated()), id: \.element) { index, id in
                    if index > 0 { divider }
                    HStack {
                        Text(tournament.player(id)?.name ?? "")
                            .foregroundStyle(GlassTheme.text)
                        Spacer()
                        Text(pick.chosen.contains(id) ? "Picked" : "Chosen fairly")
                            .foregroundStyle(GlassTheme.secondary)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: GlassTheme.control + 6)
                }
            }
            .padding(.vertical, 4)
            .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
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

    private var redrawn: [PlayerID]? {
        tournament.flatMap { pick.redrawn(in: $0) }
    }

    private func redraw() {
        guard let bench = redrawn else { return }
        model.store.redrawRound(sittingOut: bench)
        dismiss()
    }
}
