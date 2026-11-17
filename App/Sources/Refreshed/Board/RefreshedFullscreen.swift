import RekkertCore
import SwiftUI

/// The phone propped at the side of the court, in the new look: the point score and nothing
/// else, as large as the halves allow.
struct RefreshedFullscreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var round: Int?
    var court = 0

    @State private var display = DisplayOverride()
    @State private var showingControls = true
    @State private var hideControlsAt = Date()
    private let controlsLinger: TimeInterval = 4

    private var snapshot: ScoreboardSnapshot? {
        model.store.state.flatMap { ScoreboardSnapshot.make(from: $0, round: round, court: court) }
    }

    private var layout: ScoreboardLayout { .phone(snapshot, model.store.display) }
    private var isBlackout: Bool { model.fullscreen.isBlackout }

    private var friendly: FriendlySession? {
        guard case .friendly(let value)? = model.store.state else { return nil }
        return value
    }

    private var tappedRound: Int { round ?? friendly?.currentIndex ?? 0 }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.ignoresSafeArea()
                if let snapshot {
                    halves(snapshot, landscape: geometry.size.width > geometry.size.height)
                        .padding(.horizontal, 6)
                        .padding(.bottom, 58)
                        .padding(.top, 6)
                } else {
                    ContentUnavailableView("Nothing to show", systemImage: "sportscourt")
                        .contentShape(.rect)
                        .onTapGesture { revealControls() }
                }
                overlay(snapshot)
            }
        }
        .environment(\.colorScheme, .dark)
        .announcesScore(snapshot)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear { display.engage() }
        .onDisappear { display.restore() }
        .onChange(of: scenePhase) { _, phase in
            phase == .active ? display.engage() : display.restore()
        }
    }

    @ViewBuilder
    private func halves(_ snapshot: ScoreboardSnapshot, landscape: Bool) -> some View {
        let order = layout.order
        let stack = landscape ? AnyLayout(HStackLayout(spacing: 6)) : AnyLayout(VStackLayout(spacing: 6))
        stack {
            panel(snapshot, order[landscape ? 0 : 1], landscape ? .left : .top)
            panel(snapshot, order[landscape ? 1 : 0], landscape ? .right : .bottom)
        }
        .animation(.snappy, value: layout.isMirrored)
        .contentShape(.rect)
        .onTapGesture { revealControls() }
    }

    private func panel(_ snapshot: ScoreboardSnapshot, _ side: TeamSide, _ placement: ServiceBoxes.Placement) -> some View {
        TeamPanel(
            side: side,
            snapshot: snapshot,
            placement: placement,
            showsServiceBoxes: model.fullscreen.showsServiceBoxes,
            isBlackout: isBlackout,
            takesTaps: model.store.canScore,
            undoesOnHold: false,
            scoreHeight: 0.78,
            onTap: {
                revealControls()
                guard !snapshot.isLocked else { return }
                model.store.tap(round: tappedRound, court: court, team: side)
            },
            onUndo: undo
        )
    }

    private func overlay(_ snapshot: ScoreboardSnapshot?) -> some View {
        VStack(spacing: 12) {
            Spacer()
            if let friendly, let round = friendly.currentRound, round.isFinished {
                FriendlyUpNextPanel(
                    session: friendly,
                    after: round,
                    panel: Color(hex: 0x1C1C1E).opacity(0.88),
                    onStart: revealControls
                )
                .padding(.horizontal, 14)
            }
            HStack(spacing: 10) {
                GlassCircleButton("Leave full screen", systemImage: "xmark") { dismiss() }
                GlassCircleButton(
                    isBlackout ? "Bring the colours back" : "Black out the colours",
                    systemImage: isBlackout ? "moon.fill" : "moon"
                ) {
                    model.fullscreen.isBlackout.toggle()
                    revealControls()
                }
                .accessibilityAddTraits(isBlackout ? .isSelected : [])
                Spacer(minLength: 0)
                if let snapshot {
                    ContextCapsule(snapshot: snapshot, layout: layout, style: isBlackout ? .blackout : .dark)
                    Spacer(minLength: 0)
                    GlassCircleButton("Undo", systemImage: "arrow.uturn.backward") {
                        undo()
                        revealControls()
                    }
                    .disabled(!canUndo)
                }
            }
            .opacity(showingControls ? 1 : 0.4)
            .padding(.horizontal, 14)
            .padding(.bottom, 4)
        }
        .animation(.easeInOut(duration: 0.35), value: showingControls)
        .onAppear { revealControls() }
    }

    private var canUndo: Bool {
        round.map { model.store.canUndo(round: $0, court: court) } ?? model.store.canUndo
    }

    private func undo() {
        if let round { model.store.undoLast(round: round, court: court) } else { model.store.undoLast() }
    }

    private func revealControls() {
        showingControls = true
        let deadline = Date().addingTimeInterval(controlsLinger)
        hideControlsAt = deadline
        Task {
            try? await Task.sleep(for: .seconds(controlsLinger))
            if hideControlsAt <= deadline { showingControls = false }
        }
    }
}
