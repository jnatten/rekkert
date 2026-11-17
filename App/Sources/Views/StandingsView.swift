import RekkertCore
import SwiftUI

struct StandingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            Group {
                if let tournament = TournamentView.tournament(model) {
                    List(Array(Leaderboard.standings(for: tournament).enumerated()), id: \.element.id) { index, standing in
                        StandingRow(rank: index + 1, standing: standing, isLadder: tournament.isLadder)
                    }
                } else {
                    ContentUnavailableView("No tournament", systemImage: "list.number")
                }
            }
            .navigationTitle("Standings")
        }
    }
}

struct StandingRow: View {
    let rank: Int
    let standing: Standing
    var isLadder = false

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 24, alignment: .trailing)

            VStack(alignment: .leading, spacing: 2) {
                Text(standing.player.name)
                Text(standing.summary(isLadder: isLadder))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let away = AwayText.stretches(standing.away) {
                    Text(away)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text("\(standing.figure(isLadder: isLadder))")
                .font(.title3.bold().monospacedDigit())
        }
    }
}
