import RekkertCore
import SwiftUI

struct RefreshedBoardCourtsView: View {
    @Environment(AppModel.self) private var model
    let board: TVBoard
    let courts: [TVBoard.Court]
    let metrics: BoardMetrics

    private var unit: CGFloat { metrics.unit }
    private var spacing: CGFloat { 22 * unit }

    var body: some View {
        let isLandscape = metrics.isLandscape
        let layout = isLandscape
            ? AnyLayout(HStackLayout(spacing: 24 * unit))
            : AnyLayout(VStackLayout(spacing: 24 * unit))

        VStack(spacing: 24 * unit) {
            layout {
                GeometryReader { geometry in
                    grid(in: geometry.size)
                }
                if !board.standings.isEmpty, !isLandscape || metrics.size.width >= 900 {
                    RefreshedBoardStandings(standings: board.standings, metrics: metrics)
                        .frame(
                            width: isLandscape ? metrics.size.width * 0.26 : nil,
                            height: isLandscape ? nil : metrics.size.height * 0.3
                        )
                }
            }
            if !board.sittingOut.isEmpty {
                SittingOutBand(names: board.sittingOut, metrics: metrics)
            }
        }
    }

    /// Each court's share of its points, from the same summary the phone's courts list draws.
    private var bars: [Int: CourtSummary.Bar] {
        guard case .tournament(let tournament)? = model.store.state, let round = tournament.currentRound else { return [:] }
        return Dictionary(
            round.matches.map { ($0.courtIndex, CourtSummary(tournament: tournament, round: round, match: $0).bar) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private func grid(in size: CGSize) -> some View {
        let columns = Self.columns(for: courts.count, in: size, spacing: spacing)
        let rows = max(1, (courts.count + columns - 1) / columns)
        let card = CGSize(
            width: max(0, (size.width - spacing * CGFloat(columns - 1)) / CGFloat(columns)),
            height: max(0, (size.height - spacing * CGFloat(rows - 1)) / CGFloat(rows))
        )
        let bars = bars

        return VStack(spacing: spacing) {
            ForEach(0 ..< rows, id: \.self) { row in
                HStack(spacing: spacing) {
                    ForEach(courts[row * columns ..< min((row + 1) * columns, courts.count)]) { court in
                        TVCourtCard(court: court, leftSide: board.leftSide, bar: bars[court.id], size: card, unit: unit)
                            .frame(width: card.width, height: card.height)
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    /// The column count that leaves each card the most room at the shape a card reads best.
    static func columns(for count: Int, in size: CGSize, spacing: CGFloat) -> Int {
        guard count > 1 else { return 1 }
        let aspect: CGFloat = 1.6
        func fit(_ columns: Int) -> CGFloat {
            let rows = (count + columns - 1) / columns
            let width = (size.width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
            let height = (size.height - spacing * CGFloat(rows - 1)) / CGFloat(rows)
            return min(width / aspect, height)
        }
        return (1 ... count).max { fit($0) < fit($1) } ?? 1
    }
}

/// A court as the phone's courts list draws it, at the TV's scale: its two teams in rows,
/// each with its colour, names and score, and a bar of how far it has got.
private struct TVCourtCard: View {
    @Environment(\.refreshedPalette) private var base
    let court: TVBoard.Court
    let leftSide: TeamSide
    let bar: CourtSummary.Bar?
    let size: CGSize
    let unit: CGFloat

    private var palette: RefreshedPalette { base.court(court.id) }
    private var order: [TeamSide] { [leftSide, leftSide.other] }

    private var padding: CGFloat { max(10, min(size.width * 0.05, size.height * 0.08)) }
    private var headerHeight: CGFloat { min(size.height * 0.13, 54 * unit) }
    private var barHeight: CGFloat { max(4, size.height * 0.024) }
    private var gap: CGFloat { max(4, size.height * 0.03) }
    private var rowHeight: CGFloat {
        max(0, (size.height - padding * 2 - headerHeight - barHeight - gap * 3) / 2)
    }
    private var nameSize: CGFloat { max(10, min(rowHeight * 0.38, size.width * 0.065)) }
    private var scoreSize: CGFloat { max(16, min(rowHeight * 0.86, size.width * 0.25)) }

    var body: some View {
        VStack(spacing: gap) {
            header
                .frame(height: headerHeight)
            row(order[0], placement: .top)
            row(order[1], placement: .bottom)
            progress
                .frame(height: barHeight)
        }
        .padding(padding)
        .frame(width: size.width, height: size.height)
        .background(GlassTheme.card, in: .rect(cornerRadius: min(40 * unit, size.height * 0.12), style: .continuous))
        .accessibilityElement(children: .combine)
        .animation(.snappy, value: court)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12 * unit) {
            Text(court.label ?? "")
                .font(.system(size: headerHeight * 0.62, weight: .bold))
            Spacer(minLength: 8)
            if let status = court.status {
                Text(status)
                    .foregroundStyle(GlassTheme.secondary)
                    .monospacedDigit()
            } else if court.isDone {
                Label("Settled", systemImage: "checkmark")
                    .labelStyle(SettledLabelStyle(spacing: headerHeight * 0.14))
                    .fontWeight(.semibold)
                    .foregroundStyle(GlassTheme.settled)
            }
        }
        .font(.system(size: headerHeight * 0.5, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private func row(_ side: TeamSide, placement: ServiceBoxes.Placement) -> some View {
        let team = court.sides[side]

        return HStack(spacing: nameSize * 0.5) {
            Circle()
                .fill(palette.color(side))
                .frame(width: nameSize * 0.62, height: nameSize * 0.62)
            names(team)
            if team.isServing, let serving = court.servingCourt {
                ServeSideBadge(
                    court: serving,
                    playerName: team.players.first(where: \.isServing)?.name,
                    fromAcrossTheNet: placement == .top,
                    height: nameSize * 0.8
                )
                .padding(.horizontal, nameSize * 0.35)
                .padding(.vertical, nameSize * 0.2)
                .background(GlassTheme.raised, in: .capsule)
            }
            Spacer(minLength: nameSize * 0.4)
            if let games = team.games {
                Text((team.sets + [games]).map(String.init).joined(separator: "  "))
                    .font(GlassTheme.scoreFont(size: scoreSize * 0.4, weight: .semibold))
                    .foregroundStyle(GlassTheme.secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
            if team.isWinner {
                Image(systemName: "checkmark")
                    .font(.system(size: scoreSize * 0.36, weight: .heavy))
                    .foregroundStyle(GlassTheme.settled)
                    .accessibilityLabel("Won")
            }
            Text(team.points)
                .font(GlassTheme.scoreFont(size: scoreSize))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .contentTransition(.numericText())
        }
        .frame(height: rowHeight)
        .animation(.snappy, value: team)
    }

    /// One line while the pair fits on it, else a name a line; the server in bold.
    private func names(_ team: TVBoard.Side) -> some View {
        let parts = team.players.map { player in
            Text(player.name).fontWeight(player.isServing ? .bold : .medium)
        }
        return ViewThatFits(in: .horizontal) {
            parts.dropFirst().reduce(parts.first ?? Text(team.name ?? "")) { Text("\($0) & \($1)") }
                .lineLimit(1)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    part.lineLimit(1).minimumScaleFactor(0.5)
                }
            }
        }
        .font(.system(size: nameSize))
    }

    @ViewBuilder
    private var progress: some View {
        if let bar {
            GeometryReader { geometry in
                let segments = order.map { (palette.color($0), bar.parts[$0]) } + [(GlassTheme.track, bar.left)]
                let shown = segments.filter { $0.1 > 0 }
                let total = CGFloat(max(1, shown.map(\.1).reduce(0, +)))
                let joint = 3 * unit
                let room = max(0, geometry.size.width - joint * CGFloat(max(0, shown.count - 1)))
                HStack(spacing: joint) {
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, segment in
                        Rectangle()
                            .fill(segment.0)
                            .frame(width: room * CGFloat(segment.1) / total)
                    }
                }
            }
            .clipShape(.capsule)
            .accessibilityHidden(true)
        } else {
            Color.clear
        }
    }
}

private struct SettledLabelStyle: LabelStyle {
    let spacing: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: spacing) {
            configuration.title
            configuration.icon
        }
    }
}
