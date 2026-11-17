import RekkertCore
import SwiftUI

/// The curtain call in the new look: who won and by how much, on a card of the winner's
/// colour, then the table or the rounds.
struct RefreshedMatchResultView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.refreshedPalette) private var palette
    @ScaledMetric(relativeTo: .largeTitle) private var scoreSize: CGFloat = 72
    @ScaledMetric(relativeTo: .body) private var dot: CGFloat = 10
    let state: SessionState

    private var result: SessionResult { SessionResult.make(from: state) }

    private var symbol: String {
        switch result.outcome {
        case .won: "trophy.fill"
        case .drawn: "equal.circle.fill"
        case .stopped: "flag.checkered"
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: GlassTheme.cardSpacing) {
                hero
                if !result.placings.isEmpty { placings }
                if !result.rounds.isEmpty { rounds }
            }
            .padding(.horizontal, GlassTheme.margin)
            .padding(.top, 24)
            .padding(.bottom, 16)
        }
        .background(GlassTheme.background.ignoresSafeArea())
        .safeAreaBar(edge: .bottom) { actions }
    }

    private var hero: some View {
        let winner = result.winningSide
        let ink = winner.map(palette.ink) ?? GlassTheme.text
        let figure = winner == nil ? GlassTheme.accentText : ink
        return VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.largeTitle)
                .foregroundStyle(figure)
                .accessibilityHidden(true)
            Text(result.headline)
                .font(.title.bold())
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
            if !result.score.isEmpty {
                Text(result.score)
                    .font(GlassTheme.scoreFont(size: scoreSize))
                    .foregroundStyle(figure)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
            }
            if let detail = result.detail {
                Text(detail)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(winner == nil ? GlassTheme.secondary : ink)
                    .multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(ink)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .background(
            winner.map(palette.color) ?? GlassTheme.card,
            in: .rect(cornerRadius: GlassTheme.panelRadius, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }

    private var placings: some View {
        RankedCard {
            ForEach(Array(result.placings.enumerated()), id: \.element.id) { index, placing in
                if index > 0 { RankedDivider() }
                RankedRow(
                    rank: placing.rank,
                    name: placing.name,
                    figure: placing.value,
                    unit: placing.detail,
                    isLeader: placing.rank == 1
                )
            }
        }
    }

    /// Round by round, for the modes that play several with the teams redrawn between them.
    private var rounds: some View {
        RankedCard {
            ForEach(Array(result.rounds.enumerated()), id: \.element.id) { index, round in
                if index > 0 {
                    Rectangle().fill(GlassTheme.hairline).frame(height: 1).padding(.leading, 16)
                }
                roundRow(round)
            }
        }
    }

    private func roundRow(_ round: SessionResult.RoundLine) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(round.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GlassTheme.secondary)
                Spacer(minLength: 8)
                Text(round.score)
                    .font(.title3.weight(.bold).monospacedDigit())
                    .fontDesign(.rounded)
                    .foregroundStyle(GlassTheme.text)
            }
            ForEach(TeamSide.allCases, id: \.self) { side in
                HStack(spacing: 10) {
                    Circle().fill(palette.color(side)).frame(width: dot, height: dot)
                    Text(round.teams[side])
                        .font(.body.weight(round.winner == side ? .semibold : .regular))
                        .foregroundStyle(GlassTheme.text)
                        .lineLimit(1)
                }
            }
            if round.isStopped {
                Text("Stopped part-way")
                    .font(.caption)
                    .foregroundStyle(GlassTheme.secondary)
            }
            if let sitOuts = round.sitOuts {
                Text("Sitting out: \(sitOuts)")
                    .font(.caption)
                    .foregroundStyle(GlassTheme.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    private var actions: some View {
        VStack(spacing: 12) {
            Button {
                model.store.acknowledgeResult()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(GlassTheme.accentFill, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)

            if let rewind = model.store.resultRewind, model.store.canScore {
                Button(
                    rewind.undoesAPoint ? "Undo last point" : "Back to the match",
                    systemImage: "arrow.uturn.backward"
                ) {
                    model.store.undoResult()
                }
                .font(.body.weight(.medium))
                .foregroundStyle(GlassTheme.accentText)
                .frame(minHeight: GlassTheme.control)
            }

            if model.workout.isTracking {
                Button("Stop workout", systemImage: "stop.circle") {
                    model.workout.stop()
                }
                .font(.body.weight(.medium))
                .foregroundStyle(.pink)
                .frame(minHeight: GlassTheme.control)
            }

            if model.keepsFinishedSessions {
                Text(model.store.resultRewind == nil
                     ? "Saved to History."
                     : "Saved to History — undoing takes it back out.")
                    .font(.footnote)
                    .foregroundStyle(GlassTheme.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, GlassTheme.margin)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }
}
