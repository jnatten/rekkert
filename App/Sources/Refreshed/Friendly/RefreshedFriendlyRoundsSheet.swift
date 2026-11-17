import RekkertCore
import SwiftUI

/// The evening so far: who is winning it, and every round that has been played.
struct RefreshedFriendlyRoundsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.refreshedPalette) private var palette
    let session: FriendlySession

    private var played: [FriendlyRound] { session.playedRounds }

    var body: some View {
        NavigationStack {
            Group {
                if played.isEmpty {
                    ContentUnavailableView(
                        "Nothing played yet",
                        systemImage: "list.bullet.rectangle",
                        description: Text("Rounds show up here as they are played.")
                    )
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: GlassTheme.cardSpacing) {
                            standings
                            ForEach(played.reversed()) { round in
                                card(round)
                            }
                        }
                        .padding(.horizontal, GlassTheme.margin)
                        .padding(.vertical, 8)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassTheme.background.ignoresSafeArea())
            .navigationTitle("Rounds")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var standings: some View {
        let standings = Leaderboard.standings(for: session)
        return VStack(alignment: .leading, spacing: 8) {
            Text("Standings")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GlassTheme.secondary)
                .padding(.horizontal, 16)
            RankedCard {
                ForEach(Array(standings.enumerated()), id: \.element.id) { index, standing in
                    if index > 0 { RankedDivider() }
                    RankedRow(
                        rank: index + 1,
                        name: standing.player.name,
                        figure: "\(standing.roundsWon)",
                        unit: "won · \(standing.gamesFor) games",
                        isLeader: index == 0
                    )
                    .accessibilityValue("\(standing.roundsWon) won, \(standing.gamesFor) games")
                }
            }
        }
    }

    private func card(_ round: FriendlyRound) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Round \(round.index + 1)")
                .font(.headline)
                .foregroundStyle(GlassTheme.text)
            ForEach(TeamSide.allCases, id: \.self) { side in
                HStack(spacing: 10) {
                    Circle().fill(palette.color(side)).frame(width: 10, height: 10)
                        .accessibilityHidden(true)
                    Text(session.names(side, in: round))
                        .foregroundStyle(GlassTheme.text)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text("\(round.games[side])")
                        .font(.title3.weight(.bold).monospacedDigit())
                        .fontDesign(.rounded)
                        .foregroundStyle(GlassTheme.text)
                }
                .accessibilityElement(children: .combine)
            }
            if round.isStopped {
                Text("Stopped part-way")
                    .font(.caption)
                    .foregroundStyle(GlassTheme.secondary)
            }
            if !round.sitOuts.isEmpty {
                Text("Sitting out: \(session.sitOutNames(in: round).joined(separator: ", "))")
                    .font(.caption)
                    .foregroundStyle(GlassTheme.secondary)
            }
            ForEach(round.unkept, id: \.self) { rule in
                Label(PairingText.unkept(rule, in: session, offered: false), systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(GlassTheme.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
    }
}
