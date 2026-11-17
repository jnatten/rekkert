import RekkertCore
import RekkertSync
import SwiftUI
import WatchKit

/// How it finished, and a way to clear it.
struct RefreshedWatchResult: View {
    @Environment(AppModel.self) private var model
    @Environment(\.refreshedPalette) private var palette
    let state: SessionState

    private var result: SessionResult { SessionResult.make(from: state) }
    private var tint: Color { result.winningSide.map(palette.color) ?? GlassTheme.secondary }

    private var symbol: String {
        switch result.outcome {
        case .won: "trophy.fill"
        case .drawn: "equal.circle.fill"
        case .stopped: "flag.checkered"
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(tint)

                Text(result.headline)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)

                if !result.score.isEmpty {
                    Text(result.score)
                        .watchFont(28, weight: .heavy, design: .rounded, relativeTo: .title2)
                        .monospacedDigit()
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }

                if let detail = result.detail {
                    Text(detail)
                        .watchFont(12, relativeTo: .caption2)
                        .foregroundStyle(GlassTheme.secondary)
                        .multilineTextAlignment(.center)
                }

                RefreshedWatchWorkoutFollowCard()

                if let ask = model.store.betweenMatches.ask {
                    RefreshedWatchEndOfMatchQuestion(ask: ask)
                } else {
                    Button("Done") { model.store.acknowledgeResult() }
                        .watchPrimaryButton()
                        .padding(.top, 4)
                }

                if let rewind = model.store.resultRewind, model.store.canScore {
                    WatchGlassRow(rewind.undoesAPoint ? "Undo last point" : "Back to it", alignment: .center) {
                        WKInterfaceDevice.current().play(.retry)
                        model.store.undoResult()
                    }
                }

                if model.workout.isTracking, !model.follower.isAskingToStop {
                    RefreshedWatchWorkoutRows(alignment: .center)
                }

                if !result.placings.isEmpty { placings }
                if !result.rounds.isEmpty { rounds }
            }
            .padding(.horizontal, 2)
        }
    }

    private var placings: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Standings")
                .watchFont(12, weight: .semibold, relativeTo: .caption2)
                .foregroundStyle(GlassTheme.secondary)
            ForEach(result.placings) { placing in
                HStack(spacing: 5) {
                    Text("\(placing.rank)")
                        .foregroundStyle(GlassTheme.secondary)
                        .frame(minWidth: 12, alignment: .trailing)
                    Text(placing.name).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(placing.value).fontWeight(.semibold)
                }
                .watchFont(13, design: .rounded, relativeTo: .caption2)
                .monospacedDigit()
                .accessibilityElement(children: .combine)
            }
        }
        .watchCard(padding: 8)
        .padding(.top, 6)
    }

    private var rounds: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Rounds")
                .watchFont(12, weight: .semibold, relativeTo: .caption2)
                .foregroundStyle(GlassTheme.secondary)
            ForEach(result.rounds) { round in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(round.title).foregroundStyle(GlassTheme.secondary)
                        Spacer()
                        Text(round.score).fontWeight(.semibold)
                    }
                    .watchFont(12, design: .rounded, relativeTo: .caption2)
                    .monospacedDigit()
                    ForEach(TeamSide.allCases, id: \.self) { side in
                        HStack(spacing: 4) {
                            Circle().fill(palette.color(side)).frame(width: 6, height: 6)
                            Text(round.teams[side]).lineLimit(1)
                            Spacer()
                        }
                        .watchFont(12, relativeTo: .caption2)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .watchCard(padding: 8)
        .padding(.top, 6)
    }
}

struct RefreshedWatchEndOfMatchQuestion: View {
    @Environment(AppModel.self) private var model
    let ask: EndOfMatchAsk

    var body: some View {
        VStack(spacing: 6) {
            Text(ask.watchTitle)
                .font(.footnote.weight(.semibold))
                .multilineTextAlignment(.center)
            if let line = ask.watchLine(limit: model.standIn.hosting?.limit) {
                Text(line)
                    .watchFont(11, relativeTo: .caption2)
                    .foregroundStyle(GlassTheme.secondary)
                    .multilineTextAlignment(.center)
            }
            switch ask.side {
            case .host:
                Button("Keep sharing") { model.standIn.answer(.keepSharing) }
                    .watchPrimaryButton()
                WatchGlassRow("Stop sharing", tint: GlassTheme.destructive, role: .destructive, alignment: .center) {
                    model.standIn.answer(.stopSharing)
                }
                if model.standIn.hostingTrouble == .cannotReachPhone {
                    Text("Can't reach your iPhone")
                        .watchFont(11, relativeTo: .caption2)
                        .foregroundStyle(.orange)
                }
            case .guest:
                Button("Stay") { model.standIn.answer(.stay) }
                    .watchPrimaryButton()
                WatchGlassRow("Leave", tint: GlassTheme.destructive, role: .destructive, alignment: .center) {
                    model.standIn.answer(.leave)
                }
            }
        }
        .padding(.top, 4)
        .accessibilityElement(children: .contain)
    }
}
