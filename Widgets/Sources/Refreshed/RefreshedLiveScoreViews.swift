import RekkertCore
import SwiftUI
import WidgetKit

/// The new look's team colours, from the same tested table the app draws with.
struct RefreshedLivePalette {
    var isSwapped: Bool
    /// Courts turned round on their own from the watch, read against `isSwapped`.
    var swappedCourts: Set<Int> = []
    var court = 0

    func court(_ index: Int) -> RefreshedLivePalette {
        RefreshedLivePalette(isSwapped: isSwapped, swappedCourts: swappedCourts, court: index)
    }

    /// The team's fill, for tiles with white writing on them.
    func fill(_ side: TeamSide) -> Color { color(shade(side).light) }

    /// The team's colour as writing on a dark ground: the island, the Smart Stack.
    func ink(_ side: TeamSide) -> Color { color(shade(side).blackoutInk) }

    private func shade(_ side: TeamSide) -> TeamShades.Shade {
        let pair = TeamShades.pair(forCourt: court)
        return ((isSwapped != swappedCourts.contains(court)) ? side.other : side) == .a ? pair.a : pair.b
    }

    private func color(_ rgb: TeamShades.RGB) -> Color {
        Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

extension LiveScore {
    var refreshedPalette: RefreshedLivePalette {
        RefreshedLivePalette(isSwapped: colorsSwapped, swappedCourts: Set(swappedCourts ?? []))
    }
    var isRefreshed: Bool { look == .refreshed }
}

struct RefreshedLiveScoreLockScreen: View {
    let score: LiveScore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RefreshedLiveHeader(score: score)
            RefreshedLiveBody(score: score)
        }
        .padding(16)
    }
}

struct RefreshedLiveHeader: View {
    let score: LiveScore

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: score.symbol)
            Text(score.title).fontWeight(.semibold).lineLimit(1)
            Spacer(minLength: 4)
            Text(score.detail)
                .foregroundStyle(score.isSuddenDeath ? Color.orange : .secondary)
                .lineLimit(1)
            if score.countdown != nil || score.clockStart != nil {
                Text(verbatim: "·").foregroundStyle(.secondary)
                SizedLiveTiming(score: score).foregroundStyle(.secondary)
            }
        }
        .font(.subheadline)
    }
}

struct RefreshedLiveBody: View {
    let score: LiveScore

    var body: some View {
        if let result = score.result {
            Label(result, systemImage: "trophy.fill")
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        if score.isTournament {
            if !score.isOver {
                RefreshedCourtsSummary(score: score)
            }
            LeadersLine(leaders: score.leaders)
        } else if let board = score.boards.first {
            RefreshedScorebug(score: score, board: board)
        }
    }
}

/// The two teams as two tiles in their colours, the left of the phone's board first, with
/// the sets and games under them.
struct RefreshedScorebug: View {
    let score: LiveScore
    let board: LiveScore.Board

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(score.order, id: \.self) { side in
                    tile(side)
                }
            }
            if let games = board.games {
                HStack(spacing: 10) {
                    ForEach(Array(board.sets.enumerated()), id: \.offset) { _, set in
                        Text(score.pair(set.games)).foregroundStyle(.secondary)
                    }
                    Text(score.pair(games)).fontWeight(.semibold)
                }
                .font(.subheadline.monospacedDigit())
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func tile(_ side: TeamSide) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    if board.serving == side {
                        Image(systemName: "circle.fill").font(.system(size: 6))
                    }
                    Text(board.names[side]).lineLimit(1).minimumScaleFactor(0.7)
                    if board.winner == side {
                        Image(systemName: "checkmark").font(.caption2.weight(.bold))
                    }
                }
                .font(.caption.weight(.semibold))
            }
            Spacer(minLength: 4)
            Text(board.points[side])
                .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(score.refreshedPalette.fill(side), in: .rect(cornerRadius: 14, style: .continuous))
    }
}

struct RefreshedCourtsSummary: View {
    let score: LiveScore

    var body: some View {
        if score.boards.count <= 3 {
            VStack(spacing: 5) {
                ForEach(Array(score.boards.enumerated()), id: \.offset) { _, board in
                    row(board)
                }
            }
        } else {
            CourtsSummary(score: score)
        }
    }

    private func row(_ board: LiveScore.Board) -> some View {
        let palette = score.refreshedPalette.court(board.court ?? 0)
        return HStack(spacing: 8) {
            Text(board.label ?? "")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .leading)
            HStack(spacing: 5) {
                Circle().fill(palette.fill(score.order[0])).frame(width: 7, height: 7)
                Text(board.names[score.order[0]])
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            Text(score.line(board))
                .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                .fixedSize()
            HStack(spacing: 5) {
                Text(board.names[score.order[1]])
                Circle().fill(palette.fill(score.order[1])).frame(width: 7, height: 7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "checkmark")
                .font(.caption.weight(.bold))
                .opacity(board.isDone ? 1 : 0)
        }
        .font(.subheadline)
        .lineLimit(1)
    }
}

/// The Smart Stack in the new look: the same content, the points in the team's colour.
struct RefreshedLiveScoreSmall: View {
    let score: LiveScore

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(score.isTournament ? score.title : score.detail).lineLimit(1)
                Spacer(minLength: 2)
                SizedLiveTiming(score: score)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)

            if let result = score.result {
                Text(result).font(.headline).lineLimit(2).minimumScaleFactor(0.6)
            } else if score.isTournament {
                Text(score.boards.map { score.line($0) }.joined(separator: "  "))
                    .font(.system(.headline, design: .rounded).monospacedDigit())
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
            } else if let board = score.boards.first {
                HStack(spacing: 6) {
                    ForEach(score.order, id: \.self) { side in
                        Text(board.points[side])
                            .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                            .foregroundStyle(score.refreshedPalette.ink(side))
                            .frame(maxWidth: .infinity)
                    }
                }
                if let games = board.games {
                    Text(score.pair(games))
                        .font(.caption.monospacedDigit())
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(8)
    }
}
