import RekkertCore
import SwiftUI

/// A two-team board in the new look: side by side in landscape, stacked with the scorecard
/// between them in portrait, the far team on top.
struct RefreshedScoreboard: View {
    @Environment(AppModel.self) private var model
    let snapshot: ScoreboardSnapshot
    var takesTaps = true
    let onTap: (TeamSide) -> Void
    let onUndo: () -> Void

    private var layout: ScoreboardLayout { .phone(snapshot, model.store.display) }
    private var showsServiceBoxes: Bool { model.fullscreen.showsServiceBoxes }

    var body: some View {
        GeometryReader { geometry in
            let order = layout.order
            if geometry.size.width > geometry.size.height {
                VStack(spacing: 10) {
                    HStack(spacing: GlassTheme.panelGap) {
                        panel(order[0], .left)
                        panel(order[1], .right)
                    }
                    ContextCapsule(snapshot: snapshot, layout: layout)
                }
            } else {
                VStack(spacing: GlassTheme.panelGap) {
                    panel(order[1], .top)
                    ScorecardStrip(snapshot: snapshot, top: order[1], bottom: order[0])
                    panel(order[0], .bottom)
                }
            }
        }
        .animation(.snappy, value: layout.isMirrored)
    }

    private func panel(_ side: TeamSide, _ placement: ServiceBoxes.Placement) -> some View {
        TeamPanel(
            side: side,
            snapshot: snapshot,
            placement: placement,
            showsServiceBoxes: showsServiceBoxes,
            takesTaps: takesTaps,
            onTap: { onTap(side) },
            onUndo: onUndo
        )
    }
}
