import RekkertCore
import RekkertSync
import SwiftUI
import WatchKit

/// The page under the score: what you reach for between points rather than during them.
struct RefreshedWatchCourtControls: View {
    @Environment(AppModel.self) private var model
    @Environment(\.refreshedPalette) private var palette
    let board: WatchBoard
    let snapshot: ScoreboardSnapshot
    var returnToScore: () -> Void = {}

    private var near: TeamSide { board.nearTeam }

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
                    }
                }
                if model.store.canScore, snapshot.canSwapServingPlayer {
                    WatchGlassRow("Swap player", systemImage: Self.swapPlayerSymbol) {
                        WKInterfaceDevice.current().play(.click)
                        model.store.swapServingPlayer(round: board.round, court: board.court)
                    }
                }
                WatchGlassRow("Swap colours", systemImage: "circle.lefthalf.filled") {
                    WKInterfaceDevice.current().play(.click)
                    model.store.toggleTeamColors()
                }
                if board.playingAs == nil {
                    WatchGlassRow("I'm the \(palette.name(near.other)) team", systemImage: "person.fill") {
                        WKInterfaceDevice.current().play(.click)
                        model.sides.chooseOtherSide(display: model.store.display, board: board.board)
                    }
                    .accessibilityHint("You are the \(palette.name(near)) team")
                }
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
