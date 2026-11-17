import RekkertCore
import SwiftUI

/// The phone's root in the new look. A screen not yet drawn in it falls back to classic.
struct RefreshedRoot: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let since = model.store.state?.warmingUpSince {
            RefreshedWarmupView(since: since)
        } else {
            switch model.store.state {
            case .none:
                if let result = model.store.lastResult {
                    RefreshedMatchResultView(state: result)
                } else {
                    RefreshedHomeView()
                }
            case .traditional:
                RefreshedTraditionalMatchView()
            case .tournament:
                RefreshedTournamentView()
            case .winnerCourt:
                RefreshedWinnerCourtView()
            case .pointCount:
                RefreshedPointCountMatchView()
            case .friendly:
                RefreshedFriendlyMatchView()
            }
        }
    }
}
