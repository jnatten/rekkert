import RekkertCore
import SwiftUI

struct RefreshedBoardMatchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.refreshedPalette) private var palette
    let board: TVBoard
    let court: TVBoard.Court
    let metrics: BoardMetrics

    private var unit: CGFloat { metrics.unit }

    /// Held on both halves whenever either has it, so the two scores stay level.
    private var showsPlayers: Bool {
        TeamSide.allCases.contains { court.sides[$0].name != nil && !court.sides[$0].players.isEmpty }
    }

    private var showsTally: Bool {
        TeamSide.allCases.contains {
            let team = court.sides[$0]
            return team.games != nil || team.roundsWon != nil || !team.sets.isEmpty
        }
    }

    var body: some View {
        let landscape = metrics.isLandscape
        let halves = landscape
            ? AnyLayout(HStackLayout(spacing: 14 * unit))
            : AnyLayout(VStackLayout(spacing: 14 * unit))

        VStack(spacing: 24 * unit) {
            HStack(spacing: 24 * unit) {
                halves {
                    panel(board.leftSide, placement: landscape ? .left : .top)
                    panel(board.leftSide.other, placement: landscape ? .right : .bottom)
                }
                if landscape, !board.standings.isEmpty {
                    RefreshedBoardStandings(standings: board.standings, metrics: metrics)
                        .frame(width: metrics.size.width * 0.26)
                }
            }
            band
        }
    }

    private func panel(_ side: TeamSide, placement: ServiceBoxes.Placement) -> some View {
        TVTeamPanel(
            side: side,
            team: court.sides[side],
            servingCourt: court.servingCourt,
            placement: placement,
            showsServiceBoxes: model.fullscreen.showsServiceBoxes,
            showsPlayers: showsPlayers,
            showsTally: showsTally,
            metrics: metrics
        )
    }

    @ViewBuilder
    private var band: some View {
        if let next = board.upNext {
            HStack(spacing: 18 * unit) {
                Text("Up next").foregroundStyle(GlassTheme.secondary)
                team(next.teams.a, .a)
                Text("vs").foregroundStyle(GlassTheme.secondary)
                team(next.teams.b, .b)
                if !next.sittingOut.isEmpty {
                    Text(verbatim: "·").foregroundStyle(GlassTheme.secondary)
                    Text("Sitting out").foregroundStyle(GlassTheme.secondary)
                    Text(next.sittingOut.joined(separator: ", "))
                }
            }
            .modifier(BandCapsule(metrics: metrics))
        } else if !board.sittingOut.isEmpty {
            SittingOutBand(names: board.sittingOut, metrics: metrics)
        }
    }

    private func team(_ name: String, _ side: TeamSide) -> some View {
        HStack(spacing: 12 * unit) {
            Circle()
                .fill(palette.color(side))
                .frame(width: 22 * unit, height: 22 * unit)
            Text(name)
        }
    }
}

struct SittingOutBand: View {
    let names: [String]
    let metrics: BoardMetrics

    var body: some View {
        HStack(spacing: 18 * metrics.unit) {
            Text("Sitting out").foregroundStyle(GlassTheme.secondary)
            Text(names.joined(separator: ", "))
        }
        .modifier(BandCapsule(metrics: metrics))
    }
}

struct BandCapsule: ViewModifier {
    let metrics: BoardMetrics

    func body(content: Content) -> some View {
        content
            .font(metrics.text(38))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 32 * metrics.unit)
            .padding(.vertical, 14 * metrics.unit)
            .background(GlassTheme.card, in: .capsule)
    }
}

/// One team's half of the TV's board: `TeamPanel`'s look, drawn from `TVBoard` and scaled for
/// a hall rather than a hand.
private struct TVTeamPanel: View {
    @Environment(\.refreshedPalette) private var palette
    @Environment(\.nearTeam) private var nearTeam
    let side: TeamSide
    let team: TVBoard.Side
    let servingCourt: ServeCourt?
    let placement: ServiceBoxes.Placement
    let showsServiceBoxes: Bool
    let showsPlayers: Bool
    let showsTally: Bool
    let metrics: BoardMetrics

    private var unit: CGFloat { metrics.unit }
    private var padding: CGFloat { 32 * unit }
    private var titleHeight: CGFloat { 76 * unit }
    private var playersHeight: CGFloat { 52 * unit }
    private var chipHeight: CGFloat { 60 * unit }
    private var tallyHeight: CGFloat { 76 * unit }
    private var spacing: CGFloat { 10 * unit }

    private var title: String { team.name ?? team.players.map(\.name).joined(separator: " & ") }
    private var server: String? { team.players.first(where: \.isServing)?.name }
    private var court: ServeCourt? { team.isServing ? servingCourt : nil }

    /// In singles the title is the server already.
    private var namedServer: String? { server.flatMap { $0 == title ? nil : $0 } }

    private var fromAcrossTheNet: Bool {
        switch placement {
        case .top: true
        case .bottom: false
        case .left, .right: side != nearTeam
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 44 * unit, style: .continuous)
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                shape.fill(palette.color(side))
                if showsServiceBoxes {
                    ServiceBoxesView(court: court, placement: placement, server: server)
                        .padding(.horizontal, 16 * unit)
                        .padding(.bottom, 16 * unit)
                        .padding(.top, padding + titleHeight + (showsPlayers ? playersHeight + spacing : 0))
                }
                VStack(spacing: spacing) {
                    header
                        .frame(height: titleHeight)
                    if showsPlayers {
                        Text(team.name == nil ? "" : team.players.map(\.name).joined(separator: " & "))
                            .font(metrics.text(40, .medium))
                            .foregroundStyle(palette.ink(side).opacity(0.85))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .frame(height: playersHeight)
                    }
                    serverChip
                        .frame(height: chipHeight)
                        .padding(.top, showsServiceBoxes ? 24 * unit : 0)
                    Spacer(minLength: 0)
                    Text(team.points)
                        .font(GlassTheme.scoreFont(size: scoreSize(in: geometry.size)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.3)
                        .contentTransition(.numericText())
                    Spacer(minLength: 0)
                    if showsTally {
                        tally
                            .frame(height: tallyHeight)
                    }
                }
                .padding(padding)
            }
        }
        .foregroundStyle(palette.ink(side))
        .accessibilityElement(children: .combine)
        .animation(.snappy, value: team)
        .animation(.snappy, value: servingCourt)
    }

    private var header: some View {
        HStack(spacing: 18 * unit) {
            if team.isServing {
                Circle()
                    .fill(.white)
                    .frame(width: 18 * unit, height: 18 * unit)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(metrics.text(60, .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if team.isWinner {
                Image(systemName: "trophy.fill")
                    .font(metrics.text(50))
                    .accessibilityLabel("Winner")
            }
        }
    }

    @ViewBuilder
    private var serverChip: some View {
        if team.isServing, namedServer != nil || (!showsServiceBoxes && court != nil) {
            HStack(spacing: 16 * unit) {
                if let namedServer {
                    Text(namedServer)
                        .font(metrics.text(38))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                if !showsServiceBoxes, let court {
                    ServeSideBadge(court: court, playerName: server, fromAcrossTheNet: fromAcrossTheNet, height: 34 * unit)
                }
            }
            .foregroundStyle(.white)
            .modifier(TVChip(unit: unit))
        } else {
            Color.clear
        }
    }

    /// Games per set, the current one on a chip; on a winner court, rounds won instead.
    private var tally: some View {
        HStack(spacing: 22 * unit) {
            ForEach(Array(team.sets.enumerated()), id: \.offset) { _, games in
                Text("\(games)")
                    .foregroundStyle(palette.ink(side).opacity(0.65))
            }
            if let games = team.games {
                Text("\(games)")
                    .modifier(TVChip(unit: unit))
            }
            if let won = team.roundsWon {
                Text(won == 1 ? "1 round won" : "\(won) rounds won")
                    .font(metrics.text(40))
                    .modifier(TVChip(unit: unit))
            }
        }
        .font(metrics.figures(56))
    }

    private func scoreSize(in size: CGSize) -> CGFloat {
        max(40 * unit, min(size.width * 0.5, size.height * 0.55))
    }
}

/// `darkTintChip()` at the TV's scale: what sits on a team colour sits on this.
struct TVChip: ViewModifier {
    let unit: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 24 * unit)
            .padding(.vertical, 8 * unit)
            .background(GlassTheme.chip, in: .capsule)
            .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: max(1, 2 * unit)))
    }
}
