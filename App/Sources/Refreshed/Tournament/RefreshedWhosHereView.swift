import RekkertCore
import SwiftUI

/// Who has left the tournament and who is back, in the new look.
struct RefreshedWhosHereView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var asking: PlayerID?

    var body: some View {
        NavigationStack {
            Group {
                if let tournament = TournamentView.tournament(model) {
                    ScrollView {
                        players(tournament)
                            .padding(.horizontal, GlassTheme.margin)
                            .padding(.vertical, 8)
                    }
                    .whosHereQuestion($asking, in: tournament)
                } else {
                    ContentUnavailableView("No tournament", systemImage: "sportscourt")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassTheme.background.ignoresSafeArea())
            .navigationTitle(AwayText.sheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func players(_ tournament: Tournament) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(tournament.players.enumerated()), id: \.element.id) { index, player in
                if index > 0 {
                    Rectangle().fill(GlassTheme.hairline).frame(height: 1).padding(.leading, 16)
                }
                row(player, in: tournament)
            }
        }
        .padding(.vertical, 4)
        .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
    }

    private func row(_ player: Player, in tournament: Tournament) -> some View {
        let isAway = tournament.isAway(player.id)
        let raced = WhosHere.racedCourt(of: player.id, in: tournament)
        return Button {
            asking = player.id
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.name)
                        .foregroundStyle(isAway ? GlassTheme.secondary : GlassTheme.text)
                    if let away = AwayText.stretches(tournament.awayStretches(of: player.id)) {
                        Text(away)
                            .font(.caption)
                            .foregroundStyle(GlassTheme.secondary)
                    }
                    if let raced {
                        Text(AwayText.stillOnCourt(court: raced, round: tournament.latestRoundIndex + 1))
                            .font(.caption)
                            .foregroundStyle(GlassTheme.secondary)
                    }
                }
                Spacer(minLength: 8)
                if raced != nil {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .accessibilityLabel("Still on a court")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: GlassTheme.control + 6, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(tournament.isFinished)
    }
}
