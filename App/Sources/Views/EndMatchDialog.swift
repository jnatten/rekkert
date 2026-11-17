import SwiftUI

extension View {
    /// Ending a match: kept or thrown away, or called off when nothing was played.
    func endMatchDialog(isPresented: Binding<Bool>) -> some View {
        modifier(EndMatchDialog(isPresented: isPresented))
    }
}

private struct EndMatchDialog: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var isPresented: Bool

    /// Nothing played yet, so there is nothing worth filing.
    private var hasResults: Bool { model.store.state?.hasResults ?? false }

    private var endPrompt: String {
        guard hasResults else { return "Call this off?" }
        return switch model.store.state {
        case .pointCount?: "End this round?"
        case .winnerCourt?: "Finish this session?"
        case .friendly?: "Finish this friendly?"
        default: "End this match?"
        }
    }

    func body(content: Content) -> some View {
        content.confirmationDialog(endPrompt, isPresented: $isPresented, titleVisibility: .visible) {
            if hasResults {
                Button("Save to history", role: .destructive) { model.finishSession() }
                Button("Discard", role: .destructive) { model.discard() }
            } else {
                Button("Discard", role: .destructive) { model.discard() }
            }
            Button("Keep playing", role: .cancel) {}
        }
    }
}
