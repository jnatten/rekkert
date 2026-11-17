import RekkertCore
import SwiftUI

struct RefreshedPointCountMatchView: View {
    @Environment(AppModel.self) private var model
    @State private var showingEnd = false
    @State private var fullscreen = false

    private var snapshot: ScoreboardSnapshot? {
        model.store.state.flatMap { ScoreboardSnapshot.make(from: $0) }
    }

    private var session: PointCountSession? {
        guard case .pointCount(let value)? = model.store.state else { return nil }
        return value
    }

    var body: some View {
        BoardChrome(title: "Points", onFullscreen: { fullscreen = true }, onEnd: { showingEnd = true }) {
            if let session, let snapshot {
                VStack(spacing: 10) {
                    RefreshedScoreboard(
                        snapshot: snapshot,
                        takesTaps: model.store.canScore,
                        onTap: { model.store.tap(team: $0) },
                        onUndo: { model.store.undoLast() }
                    )
                    PointCountRemainingText(session: session)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GlassTheme.secondary)
                        .multilineTextAlignment(.center)
                        .refreshedCard()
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
