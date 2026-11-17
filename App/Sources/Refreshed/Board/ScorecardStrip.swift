import RekkertCore
import SwiftUI

/// The games of every set, between the two halves of a portrait board.
struct ScorecardStrip: View {
    @Environment(\.refreshedPalette) private var palette
    let snapshot: ScoreboardSnapshot
    let top: TeamSide
    let bottom: TeamSide

    var body: some View {
        Group {
            if let games = snapshot.games {
                table(games)
            } else {
                summary
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(GlassTheme.card, in: .rect(cornerRadius: 22, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// A mode without sets keeps only the games in play.
    private var playsSets: Bool { snapshot.setsInMatch != nil }
    private var setCount: Int { playsSets ? max(snapshot.setsInMatch ?? 0, snapshot.completedSets.count + 1) : 1 }
    private var currentSet: Int { playsSets ? snapshot.completedSets.count : 0 }

    private func table(_ games: BySide<Int>) -> some View {
        HStack(spacing: 14) {
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow {
                    Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    ForEach(0 ..< setCount, id: \.self) { index in
                        Text(playsSets ? "Set \(index + 1)" : "Games")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(index == currentSet ? GlassTheme.selectedText : GlassTheme.secondary)
                            .lineLimit(1)
                    }
                }
                row(top, games)
                row(bottom, games)
            }
            .fixedSize()

            Rectangle().fill(GlassTheme.hairline).frame(width: 1).frame(maxHeight: 48)

            VStack(alignment: .leading, spacing: 3) {
                Text(snapshot.detail)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(snapshot.isSuddenDeath ? GlassTheme.tint(.friendly) : GlassTheme.text)
                if let line = rulesLine {
                    Text(line).font(.caption).foregroundStyle(GlassTheme.secondary)
                }
                if let countdown = snapshot.countdown {
                    RoundCountdownText(clock: countdown).font(.caption.monospacedDigit())
                } else if let start = snapshot.clockStart {
                    ElapsedClockText(start: start).font(.caption)
                }
            }
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var rulesLine: String? {
        let parts = [snapshot.setsInMatch.map { "Best of \($0)" }, snapshot.deuceRule?.displayName].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func row(_ side: TeamSide, _ games: BySide<Int>) -> some View {
        GridRow {
            Circle().fill(palette.color(side)).frame(width: 9, height: 9)
                .accessibilityLabel(snapshot.teamNames[side])
            ForEach(0 ..< setCount, id: \.self) { index in
                let value: String = if index < currentSet {
                    "\(snapshot.completedSets[index].games[side])"
                } else if index == currentSet {
                    "\(games[side])"
                } else {
                    "–"
                }
                Text(value)
                    .font(GlassTheme.scoreFont(size: 17, weight: .semibold))
                    .foregroundStyle(index > currentSet ? GlassTheme.secondary : GlassTheme.text)
                    .frame(minWidth: 34, minHeight: 26)
                    .background(index == currentSet ? GlassTheme.raised : .clear, in: .rect(cornerRadius: 7))
            }
        }
    }

    private var summary: some View {
        HStack(spacing: 8) {
            Text(snapshot.detail).font(.subheadline.weight(.semibold))
            if let countdown = snapshot.countdown {
                Text(verbatim: "·").foregroundStyle(GlassTheme.secondary)
                RoundCountdownText(clock: countdown).font(.subheadline.monospacedDigit())
            } else if let start = snapshot.clockStart {
                Text(verbatim: "·").foregroundStyle(GlassTheme.secondary)
                ElapsedClockText(start: start).font(.subheadline)
            }
        }
        .lineLimit(2)
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.7)
    }
}
