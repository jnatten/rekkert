import RekkertCore
import SwiftUI

/// Every round so far, newest first: who played whom, how it went, and who sat out.
struct RefreshedRoundsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            Group {
                if let tournament = TournamentView.tournament(model) {
                    ScrollView {
                        LazyVStack(spacing: GlassTheme.cardSpacing) {
                            ForEach(tournament.rounds.reversed()) { round in
                                card(round, tournament)
                            }
                        }
                        .padding(.horizontal, GlassTheme.margin)
                        .padding(.vertical, 8)
                    }
                } else {
                    ContentUnavailableView("No rounds", systemImage: "clock")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassTheme.background.ignoresSafeArea())
            .navigationTitle("Rounds")
        }
    }

    private func card(_ round: Round, _ tournament: Tournament) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("Round \(round.index + 1)")
                    .font(.headline)
                    .foregroundStyle(GlassTheme.text)
                if round.isCancelled {
                    Text("· Cancelled")
                        .font(.subheadline)
                        .foregroundStyle(GlassTheme.secondary)
                }
            }
            ForEach(round.matches) { match in
                let court = CourtSummary(tournament: tournament, round: round, match: match)
                if match.courtIndex != round.matches.first?.courtIndex {
                    Rectangle().fill(GlassTheme.hairline).frame(height: 1)
                }
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(TeamSide.allCases, id: \.self) { side in
                            Text(court.names(side))
                                .font(.subheadline)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 8)
                    Text("\(court.status.line.a)–\(court.status.line.b)")
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .fontDesign(.rounded)
                }
                .foregroundStyle(round.isCancelled ? GlassTheme.secondary : GlassTheme.text)
                .accessibilityElement(children: .combine)
            }
            if !round.sitOuts.isEmpty {
                Text("Out: " + round.sitOuts.compactMap { tournament.player($0)?.name }.joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(GlassTheme.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
    }
}
