import RekkertCore
import RekkertSync
import SwiftUI
import WatchKit

/// The page above every court: what a match or a night needs again and again, the same from
/// whichever court it is opened. The rows never change places; a row that cannot be used
/// right now is left out.
struct RefreshedWatchMatchActions: View {
    @Environment(AppModel.self) private var model
    var returnToScore: () -> Void = {}
    @State private var confirming: WatchMenu.Confirmation?
    @State private var confirmingLeave = false
    @State private var pickingTeams = false

    private var state: WatchMenuState { WatchMenuState(model: model) }

    var body: some View {
        let actions = state.menu.actions
        ScrollView {
            VStack(spacing: 6) {
                if actions.isEmpty {
                    Text("Nothing to do from here")
                        .font(.footnote)
                        .foregroundStyle(GlassTheme.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 20)
                }
                ForEach(actions) { action in
                    WatchGlassRow(action.title, systemImage: action.symbol, tint: tint(action)) {
                        tap(action)
                    }
                }
            }
            .padding(.top, 6)
            .padding(.horizontal, 2)
        }
        .containerBackground(GlassTheme.background, for: .tabView)
        .confirmationDialog(
            confirming.map(state.question) ?? "",
            isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } }),
            titleVisibility: .visible,
            presenting: confirming
        ) { pending in
            Button(pending.confirmLabel, role: pending.endsSession ? .destructive : nil) {
                state.perform(pending)
                confirming = nil
                returnToScore()
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $pickingTeams) {
            RefreshedWatchPickTeams { returnToScore() }
        }
        .confirmationDialog(state.leaveQuestion, isPresented: $confirmingLeave, titleVisibility: .visible) {
            Button("Leave", role: .destructive) {
                WKInterfaceDevice.current().play(.click)
                model.sharing.leave()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func tap(_ action: WatchMenu.Action) {
        if action == .leave {
            confirmingLeave = true
        } else if action == .pickTeams {
            pickingTeams = true
        } else if let confirmation = state.tap(action) {
            confirming = confirmation
        } else {
            returnToScore()
        }
    }

    private func tint(_ action: WatchMenu.Action) -> Color? {
        switch action {
        case .endRound: .orange
        case .nextRound: GlassTheme.accentText
        case .finish, .discard, .callOff: GlassTheme.destructive
        case .pickTeams, .pause, .resume, .addTime, .leave: nil
        }
    }
}

/// A page that stands where a court would, with the match actions above it: the warm-up and a
/// tournament with no round yet. It goes back to the page itself on the same cues a court does.
struct RefreshedWatchActionsAbove<Content: View>: View {
    var isShown = true
    @ViewBuilder let content: Content
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @State private var page = RefreshedWatchActionsAbove.startPage

    var body: some View {
        TabView(selection: $page) {
            RefreshedWatchMatchActions { page = 0 }.tag(-1)
            content.tag(0)
        }
        .tabViewStyle(.verticalPage)
        .onChange(of: scenePhase) { if scenePhase != .active { page = 0 } }
        .onChange(of: isLuminanceReduced) { if isLuminanceReduced { page = 0 } }
        .onChange(of: isShown) { if !isShown { page = 0 } }
    }

    private static var startPage: Int {
        #if DEBUG
        WatchDemoLaunch.page == "actions" ? -1 : 0
        #else
        0
        #endif
    }
}
