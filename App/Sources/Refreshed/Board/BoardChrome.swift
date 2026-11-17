import RekkertCore
import SwiftUI

/// A board's controls in the new look, kept off the two halves so a stray tap scores nothing
/// it should not.
struct BoardChrome<Board: View>: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    let title: String
    var round: Int?
    var court = 0
    var onShowRounds: (() -> Void)?
    /// Off where `round` names the round on the board but Undo should reach the session's last
    /// action, as a friendly's draws and early ends are.
    var scopesUndo = true
    var endTitle = "End"
    var endSymbol = "flag.checkered"
    let onFullscreen: () -> Void
    let onEnd: () -> Void
    @ViewBuilder let board: () -> Board

    @State private var confirmingLeave = false

    var body: some View {
        GeometryReader { geometry in
            let landscape = geometry.size.width > geometry.size.height
            VStack(spacing: 10) {
                topBar(landscape: landscape)
                board()
                if !landscape {
                    HStack {
                        undo
                        Spacer()
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                }
            }
            .padding(.horizontal, landscape ? 8 : 12)
            .padding(.bottom, 4)
        }
        .background(GlassTheme.background.ignoresSafeArea())
        .confirmationDialog("Leave this match?", isPresented: $confirmingLeave, titleVisibility: .visible) {
            Button("Leave", role: .destructive) { model.sharing.stop() }
            Button("Stay", role: .cancel) {}
        } message: {
            Text("The match goes on for everybody else. This phone stops following it.")
        }
    }

    private func topBar(landscape: Bool) -> some View {
        HStack(spacing: 10) {
            badges
            if landscape { undo }
            Spacer(minLength: 4)
            VStack(spacing: 1) {
                Text(title).font(.headline).lineLimit(1)
                if model.sharing.isSharing {
                    Text("Shared · \(model.sharing.reachablePeers)")
                        .font(.caption)
                        .foregroundStyle(GlassTheme.secondary)
                }
            }
            Spacer(minLength: 4)
            controls
        }
        .frame(minHeight: GlassTheme.control)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var badges: some View {
        HStack(spacing: 2) {
            ConnectionBadge()
            SharingBadge()
            WorkoutBadge()
        }
        .labelStyle(.iconOnly)
        .frame(minWidth: GlassTheme.control, minHeight: GlassTheme.control)
        .padding(.horizontal, 4)
        .glassSurface(in: Capsule())
    }

    private var undo: some View {
        GlassCircleButton("Undo", systemImage: "arrow.uturn.backward") {
            if scopesUndo, let round { model.store.undoLast(round: round, court: court) } else { model.store.undoLast() }
        }
        .disabled(!canUndo)
    }

    private var canUndo: Bool {
        guard scopesUndo, let round else { return model.store.canUndo }
        return model.store.canUndo(round: round, court: court)
    }

    private var controls: some View {
        GlassCapsuleGroup {
            Button("Full screen", systemImage: "arrow.up.left.and.arrow.down.right", action: onFullscreen)
            if sizeClass == .regular { BoardButton() }
            TVButton()
            MatchOptionsMenu(round: round ?? 0, court: court, onShowRounds: onShowRounds, trailing: AnyView(menuExtras))
            if model.store.canEndSession {
                Button(endTitle, systemImage: endSymbol, action: onEnd)
            } else {
                Button("Leave", systemImage: "rectangle.portrait.and.arrow.right") { confirmingLeave = true }
            }
        }
    }

    @ViewBuilder
    private var menuExtras: some View {
        ServiceBoxesToggle()
        SettingsAndHistoryItems()
    }
}

struct ServiceBoxesToggle: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Toggle(isOn: Bindable(model.fullscreen).showsServiceBoxes) {
            Label("Service boxes", systemImage: "square.split.2x1")
        }
    }
}

/// Settings and History over whatever is in play, presented from the root so they stay open
/// when the look changes.
struct SettingsAndHistoryItems: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Button("Settings…", systemImage: "gearshape") { model.routeOverBoard = .settings }
        Button("History…", systemImage: "clock.arrow.circlepath") { model.routeOverBoard = .list }
    }
}
