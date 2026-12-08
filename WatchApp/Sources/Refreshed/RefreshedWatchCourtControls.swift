import RekkertCore
import RekkertSync
import SwiftUI
import WatchKit

/// The page under the score: what this court alone needs between points. Each tap goes back to
/// the score, apart from fixing the score, which takes several.
struct RefreshedWatchCourtControls: View {
    @Environment(AppModel.self) private var model
    @Environment(\.refreshedPalette) private var palette
    let board: WatchBoard
    let snapshot: ScoreboardSnapshot
    var returnToScore: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                RefreshedWatchPhonesMatchBanner()
                if let label = snapshot.courtLabel {
                    HStack(spacing: 4) {
                        WatchCourtSwatch(index: snapshot.courtIndex)
                        Text(label)
                            .watchFont(12, weight: .semibold, relativeTo: .caption2)
                            .foregroundStyle(GlassTheme.secondary)
                    }
                }
                if model.store.canScore {
                    WatchGlassRow("Swap serve", systemImage: "arrow.left.arrow.right") {
                        WKInterfaceDevice.current().play(.click)
                        model.store.swapServingTeam(round: board.round, court: board.court)
                        returnToScore()
                    }
                }
                if model.store.canScore, snapshot.canSwapServingPlayer {
                    WatchGlassRow("Swap player", systemImage: Self.swapPlayerSymbol) {
                        WKInterfaceDevice.current().play(.click)
                        model.store.swapServingPlayer(round: board.round, court: board.court)
                        returnToScore()
                    }
                }
                if model.store.canScore {
                    WatchGlassRow("Undo", systemImage: "arrow.uturn.backward") {
                        board.undo()
                        returnToScore()
                    }
                    .disabled(!board.canUndo)
                }
                WatchGlassRow("Swap colours", systemImage: "circle.lefthalf.filled") {
                    WKInterfaceDevice.current().play(.click)
                    model.store.toggleCourtColors(board.court)
                    returnToScore()
                }
                .accessibilityHint(snapshot.courtLabel.map { "\($0) only" } ?? "")
                correction
            }
            .padding(.top, 6)
            .padding(.horizontal, 2)
        }
        .containerBackground(GlassTheme.background, for: .tabView)
    }

    /// SF Symbols 6 drew the swap; a watch on watchOS 10 gets the pair instead of a blank.
    static var swapPlayerSymbol: String {
        if #available(watchOS 11, *) {
            "person.2.arrow.trianglehead.counterclockwise"
        } else {
            "person.2.fill"
        }
    }

    @ViewBuilder
    private var correction: some View {
        if board.canCorrect(snapshot) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Fix score")
                    .watchFont(12, weight: .semibold, relativeTo: .caption2)
                    .foregroundStyle(GlassTheme.secondary)
                ForEach(board.layout(snapshot).order, id: \.self) { side in
                    Stepper(value: board.pointsBinding(side, snapshot: snapshot), in: 0 ... 99) {
                        HStack(spacing: 6) {
                            Circle().fill(palette.color(side)).frame(width: 8, height: 8)
                            Text("\(board.points(snapshot)[side])")
                                .watchFont(15, weight: .semibold, design: .rounded, relativeTo: .body)
                                .monospacedDigit()
                        }
                    }
                }
            }
            .watchCard(padding: 8)
            .padding(.top, 4)
        }
    }
}
