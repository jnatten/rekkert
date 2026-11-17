import RekkertCore
import SwiftUI

/// One court of the round: its two pairs, their scores, and a bar of how far it has got. The
/// whole card opens the court.
struct CourtCard: View {
    @Environment(\.refreshedPalette) private var base
    @ScaledMetric(relativeTo: .title) private var dot: CGFloat = 12
    let court: CourtSummary
    var isCancelled = false
    var canScore = true
    let action: () -> Void

    private var palette: RefreshedPalette { base.court(court.court) }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 28, style: .continuous) }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text("Court \(court.court + 1)")
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    status
                }
                .padding(.bottom, 8)
                ForEach(TeamSide.allCases, id: \.self) { side in
                    row(side)
                }
                CourtBar(bar: court.bar, palette: palette)
                    .padding(.top, 12)
            }
            .foregroundStyle(GlassTheme.text)
            .padding(.vertical, 16)
            .padding(.horizontal, 18)
            .background(GlassTheme.card, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(isCancelled)
        .opacity(isCancelled ? 0.5 : 1)
        .accessibilityLabel(spoken)
        .accessibilityHint(canScore ? "Opens the court to keep its score" : "Opens the court to follow its score")
    }

    @ViewBuilder
    private var status: some View {
        switch court.progress {
        case .toPlay, .inPlay:
            if let text = court.progressText {
                Text(text)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(GlassTheme.secondary)
            }
        case .decidingPoint:
            Text("Deciding point")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)
        case .settled:
            HStack(spacing: 4) {
                Text("Settled")
                Image(systemName: court.isConfirmed ? "lock.fill" : "checkmark")
                    .font(.footnote.weight(.bold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(GlassTheme.settled)
        }
    }

    private func row(_ side: TeamSide) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(palette.color(side))
                .frame(width: dot, height: dot)
            names(side)
                .font(.body)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            score(side)
        }
        .frame(minHeight: 36)
    }

    @ViewBuilder
    private func score(_ side: TeamSide) -> some View {
        if let sets = court.sets {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                ForEach(Array(sets.enumerated()), id: \.offset) { index, games in
                    if index == sets.count - 1 {
                        Text("\(games[side])").font(.title.weight(.bold))
                    } else {
                        Text("\(games[side])").font(.title3.weight(.semibold)).foregroundStyle(GlassTheme.secondary)
                    }
                }
                if let winner = court.status.winner {
                    Image(systemName: winner == side ? "arrow.up" : "arrow.down")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(winner == side ? GlassTheme.settled : GlassTheme.secondary)
                } else if let point = court.pointInPlay {
                    Text(point[side])
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(GlassTheme.secondary)
                }
            }
            .fontDesign(.rounded)
            .monospacedDigit()
        } else {
            Text("\(court.status.line[side])")
                .font(.title.weight(.bold))
                .fontDesign(.rounded)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
    }

    /// The pair, with the server in bold.
    private func names(_ side: TeamSide) -> Text {
        let names = court.teams[side].map { player in
            player.id == court.server ? Text(player.name).fontWeight(.semibold) : Text(player.name)
        }
        return names.dropFirst().reduce(names.first ?? Text("")) { line, name in
            Text("\(line) & \(name)")
        }
    }

    private var spoken: String {
        var parts = ["Court \(court.court + 1)"]
        switch court.progress {
        case .toPlay: parts.append("not started")
        case .inPlay: parts.append("in play")
        case .decidingPoint: parts.append("deciding point")
        case .settled: parts.append(court.isConfirmed ? "finished" : "settled")
        }
        if let text = court.progressText { parts[parts.count - 1] += ", \(text) points" }
        let teams = TeamSide.allCases.map { side in
            var line = "\(court.spokenNames(side)) \(court.status.line[side])"
            if let winner = court.status.winner, court.sets != nil { line += winner == side ? ", moves up" : ", moves down" }
            return line
        }
        return parts.joined(separator: ", ") + ". " + teams.joined(separator: ". ")
    }
}

/// How far a court has got, in its two team colours over the track.
private struct CourtBar: View {
    let bar: CourtSummary.Bar
    let palette: RefreshedPalette

    var body: some View {
        GeometryReader { geometry in
            let parts: [(Int, Color)] = [
                (bar.parts.a, palette.color(.a)),
                (bar.parts.b, palette.color(.b)),
                (bar.left, GlassTheme.track),
            ].filter { $0.0 > 0 }
            let total = CGFloat(max(1, parts.reduce(0) { $0 + $1.0 }))
            let width = geometry.size.width - CGFloat(max(0, parts.count - 1)) * 2
            HStack(spacing: 2) {
                if parts.isEmpty {
                    Rectangle().fill(GlassTheme.track)
                }
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    Rectangle()
                        .fill(part.1)
                        .frame(width: width * CGFloat(part.0) / total)
                }
            }
        }
        .frame(height: 4)
        .clipShape(Capsule())
        .animation(.snappy(duration: 0.2), value: bar)
        .accessibilityHidden(true)
    }
}
