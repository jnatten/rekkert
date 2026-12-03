import RekkertCore
import SwiftUI

/// The table, best first.
struct RefreshedStandingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            Group {
                if let tournament = TournamentView.tournament(model) {
                    let standings = Leaderboard.standings(for: tournament)
                    ScrollView {
                        RankedCard {
                            ForEach(Array(standings.enumerated()), id: \.element.id) { index, standing in
                                if index > 0 { RankedDivider() }
                                RankedRow(
                                    rank: index + 1,
                                    name: standing.player.name,
                                    detail: standing.summary(isLadder: tournament.isLadder),
                                    note: AwayText.stretches(standing.away),
                                    figure: "\(standing.figure(isLadder: tournament.isLadder))",
                                    isLeader: index == 0
                                )
                            }
                        }
                        .padding(.horizontal, GlassTheme.margin)
                        .padding(.vertical, 8)
                    }
                } else {
                    ContentUnavailableView("No tournament", systemImage: "list.number")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassTheme.background.ignoresSafeArea())
            .navigationTitle("Standings")
        }
    }
}

/// A card of rows separated by hairlines.
struct RankedCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0, content: content)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
    }
}

struct RankedDivider: View {
    var body: some View {
        Rectangle().fill(GlassTheme.hairline).frame(height: 1).padding(.leading, 52)
    }
}

/// A rank, a name with a line under it, and the figure it is ranked by.
struct RankedRow: View {
    let rank: Int
    let name: String
    var detail: String?
    var note: String?
    let figure: String
    var unit: String?
    var isLeader = false

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .fontDesign(.rounded)
                .foregroundStyle(GlassTheme.secondary)
                .frame(minWidth: 24, alignment: .trailing)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.body.weight(isLeader ? .semibold : .regular))
                    .foregroundStyle(GlassTheme.text)
                ForEach([detail, note].compactMap(\.self), id: \.self) { line in
                    Text(line)
                        .font(.caption)
                        .foregroundStyle(GlassTheme.secondary)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 0) {
                Text(figure)
                    .font(.title3.weight(.bold).monospacedDigit())
                    .fontDesign(.rounded)
                    .foregroundStyle(GlassTheme.text)
                if let unit {
                    Text(unit)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(GlassTheme.secondary)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}
