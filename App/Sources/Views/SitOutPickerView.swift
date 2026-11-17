import RekkertCore
import SwiftUI

/// Who sits the round in play out, for when the draw benched somebody who is here and not
/// somebody who is late. The round is drawn again around the pick, so this is only offered
/// while nothing has been played in it.
struct SitOutPickerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var pick = SitOutPick()

    var body: some View {
        NavigationStack {
            Group {
                if let tournament = TournamentView.tournament(model), let round = tournament.currentRound {
                    List {
                        playerSection(tournament, round)
                        previewSection(tournament, round)
                    }
                } else {
                    ContentUnavailableView("No round", systemImage: "sportscourt")
                }
            }
            .navigationTitle("Who sits out?")
            .task {
                #if DEBUG
                if let name = DemoLaunch.sitOutPick,
                   let player = TournamentView.tournament(model)?.players.first(where: { $0.name == name }) {
                    pick = SitOutPick(chosen: [player.id])
                }
                #endif
            }
            .navigationBarTitleDisplayMode(.inline)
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
    private func playerSection(_ tournament: Tournament, _ round: Round) -> some View {
        let notes = SitOutPick.notes(in: tournament)

        Section {
            ForEach(tournament.players) { player in
                let isChosen = pick.chosen.contains(player.id)
                Button {
                    pick.toggle(player.id, in: tournament)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(player.name)
                                .foregroundStyle(Color.primary)
                            if let note = notes[player.id] {
                                Text(note)
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                        Spacer()
                        if isChosen {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.tint)
                        }
                    }
                    .contentShape(.rect)
                }
                .disabled(pick.isClosed(player.id, in: tournament))
            }
        } header: {
            Text("Round \(round.index + 1)")
        } footer: {
            Text(SitOutPick.footer(for: tournament))
        }
    }

    @ViewBuilder
    private func previewSection(_ tournament: Tournament, _ round: Round) -> some View {
        if !tournament.canRedrawCurrentRound {
            Section {
                Text(SitOutPick.tooLate)
                    .foregroundStyle(.secondary)
            }
        } else if let bench = pick.preview(in: tournament) {
            Section("Sitting out") {
                ForEach(bench, id: \.self) { id in
                    HStack {
                        Text(tournament.player(id)?.name ?? "")
                        Spacer()
                        Text(pick.chosen.contains(id) ? "Picked" : "Chosen fairly")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var redrawn: [PlayerID]? {
        TournamentView.tournament(model).flatMap { pick.redrawn(in: $0) }
    }

    private func redraw() {
        guard let bench = redrawn else { return }
        model.store.redrawRound(sittingOut: bench)
        dismiss()
    }
}
