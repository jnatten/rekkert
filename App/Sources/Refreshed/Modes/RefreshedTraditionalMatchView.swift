import RekkertCore
import SwiftUI

struct RefreshedTraditionalMatchView: View {
    @Environment(AppModel.self) private var model
    @State private var showingEnd = false
    @State private var fullscreen = false

    private var snapshot: ScoreboardSnapshot? {
        model.store.state.flatMap { ScoreboardSnapshot.make(from: $0) }
    }

    var body: some View {
        BoardChrome(title: "Match", onFullscreen: { fullscreen = true }, onEnd: { showingEnd = true }) {
            if let snapshot {
                VStack(spacing: 10) {
                    RefreshedScoreboard(
                        snapshot: snapshot,
                        takesTaps: model.store.canScore,
                        onTap: { model.store.tap(team: $0) },
                        onUndo: { model.store.undoLast() }
                    )
                    if snapshot.isSuddenDeath {
                        DecidingPointPicker(snapshot: snapshot) { model.store.chooseServeSide($0) }
                            .refreshedCard()
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $fullscreen) { RefreshedFullscreen() }
        .task {
            #if DEBUG
            if DemoLaunch.fullscreen { fullscreen = true }
            #endif
        }
        .announcesScore(snapshot)
        .endMatchDialog(isPresented: $showingEnd)
    }
}
