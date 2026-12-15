import RekkertCore
import RekkertSync
import SwiftUI
import WatchKit

/// The page to the right of the scoreboard: everything that ends something, kept off the
/// scoring screen so a stray tap cannot finish a round.
struct WatchMenuView: View {
    @Environment(AppModel.self) private var model
    var returnToScore: () -> Void = {}
    @State private var confirming: WatchMenu.Confirmation?
    @State private var choosingMe = false
    @State private var joiningAgain = false
    @State private var showingCode = false
    @State private var showingGuests = false
    @State private var confirmingStopSharing = false
    @State private var confirmingLeave = false
    @State private var joiningAnother = false
    @State private var pickingTeams = false

    private var state: WatchMenuState { WatchMenuState(model: model) }
    private var menu: WatchMenu { state.menu }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text(model.store.state?.title ?? "Rekkert")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)

                if case .tournament(let tournament)? = model.store.state, let plan = tournament.plan {
                    Text(plan.progress)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }

                status

                sharing

                WatchWorkoutButton()

                ForEach(menu.roundActions) { row in
                    action(row.title, systemImage: row.symbol, tint: tint(row)) {
                        if row == .pickTeams {
                            pickingTeams = true
                        } else {
                            confirming = state.tap(row)
                        }
                    }
                    .disabled(!row.isEnabled)
                }
                if case .tournament(let tournament)? = model.store.state {
                    action(WatchMenu.me(model.store.me, in: tournament), systemImage: "person.crop.circle") {
                        choosingMe = true
                    }
                    .accessibilityHint(WatchMenu.meHint)
                    .sheet(isPresented: $choosingMe) {
                        List {
                            Button("Nobody") { choose(nil) }
                            ForEach(tournament.players) { player in
                                Button(player.name) { choose(player.id) }
                            }
                        }
                    }
                }

                // This wrist. Cycles rather than opening a picker: the page is a column of
                // buttons rather than a form, and there are only three of them to walk past.
                action("Sides: \(model.sides.mode.title)", systemImage: model.sides.mode.symbol) {
                    WKInterfaceDevice.current().play(.click)
                    model.sides.mode = model.sides.mode.next
                }
                .accessibilityHint(state.sidesHint)

                // Whatever the mode, this means this watch: it takes it to manual and turns
                // the board from wherever it is now.
                action("Swap sides", systemImage: "rectangle.2.swap") {
                    WKInterfaceDevice.current().play(.click)
                    model.sides.flip(
                        from: state.layout,
                        display: model.store.display,
                        session: model.store.log.sessionID
                    )
                }

                // This wrist again, though it is set on the phone too. Mode only here: how
                // hard and whose points are set once and belong on the bigger screen.
                action("Buzz: \(model.store.haptics.mode.displayName)", systemImage: "hand.tap") {
                    WKInterfaceDevice.current().play(.click)
                    model.store.setHaptics(mode: model.store.haptics.mode.next)
                }
                .accessibilityHint(model.store.haptics.mode.explanation)

                // Flips the phone, not this watch: it is the phone that is propped up
                // somewhere with a side of the court in front of it.
                action("Swap phone sides", systemImage: "rectangle.2.swap") {
                    WKInterfaceDevice.current().play(.click)
                    model.store.toggleScoreboardMirrored()
                }

                if menu.offersUndo {
                    action("Undo", systemImage: "arrow.uturn.backward") {
                        WKInterfaceDevice.current().play(.retry)
                        model.store.undoLast()
                    }
                    .disabled(!model.store.canUndo)
                }

                ForEach(menu.endings) { ending in
                    action(ending.title, systemImage: ending.symbol, tint: ending.confirmation?.endsSession == true ? .red : nil) {
                        if let confirmation = ending.confirmation { confirming = confirmation } else { confirmingLeave = true }
                    }
                }

                // Back on the match whose code is kept, without typing it (FR-024).
                if model.standIn.canJoinAgain {
                    action("Join again", systemImage: "arrow.right.circle") {
                        WKInterfaceDevice.current().play(.click)
                        model.standIn.joinAgain()
                        joiningAgain = true
                    }
                }

                // Joining replaces a match of the wrist's own, which goes to History (FR-021).
                action("Join a match", systemImage: "person.2") {
                    joiningAnother = true
                }

                CommitLabel()
                    .padding(.top, 4)
            }
            .padding(.horizontal, 2)
        }
        .sheet(isPresented: $joiningAgain) { WatchJoinView() }
        .sheet(isPresented: $joiningAnother) { WatchJoinView() }
        .confirmationDialog(
            state.leaveQuestion,
            isPresented: $confirmingLeave,
            titleVisibility: .visible
        ) {
            Button("Leave", role: .destructive) {
                WKInterfaceDevice.current().play(.click)
                model.sharing.leave()
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $showingCode) { NavigationStack { WatchCodeView() } }
        .sheet(isPresented: $pickingTeams) { NavigationStack { WatchPickTeamsList(picked: returnToScore) } }
        .task {
            #if DEBUG
            if WatchDemoLaunch.page == "code" { showingCode = true }
            #endif
        }
        .sheet(isPresented: $showingGuests) { NavigationStack { WatchGuestsView() } }
        .confirmationDialog(WatchMenu.stopSharingQuestion, isPresented: $confirmingStopSharing, titleVisibility: .visible) {
            Button("Stop sharing", role: .destructive) {
                WKInterfaceDevice.current().play(.click)
                model.standIn.stopHosting()
            }
            Button("Cancel", role: .cancel) {}
        }
        // `presenting:` hands the pending action to the builder, so the button closure
        // captures it. Reading `confirming` inside the action instead would race the
        // dialog's own dismissal, which clears it — and the button would do nothing.
        .confirmationDialog(
            confirming.map(state.question) ?? "",
            isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } }),
            titleVisibility: .visible,
            presenting: confirming
        ) { pending in
            Button(
                pending.confirmLabel,
                role: pending.endsSession ? .destructive : nil
            ) {
                perform(pending)
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    /// The host's: a match of the wrist's own, which the phone shares or can. None of it shows on
    /// a guest's watch (FR-020).
    @ViewBuilder
    private var sharing: some View {
        if menu.offersSharing {
            if model.standIn.hosting?.isSharing == true {
                action("Code", systemImage: "qrcode") { showingCode = true }
                action("Who's on", systemImage: "person.2") { showingGuests = true }
                action("Stop sharing", systemImage: "xmark.circle", tint: .red) { confirmingStopSharing = true }
            } else {
                action("Share", systemImage: "square.and.arrow.up") {
                    WKInterfaceDevice.current().play(.click)
                    model.standIn.startHosting()
                    showingCode = true
                }
            }
        }
    }

    private var status: some View {
        VStack(spacing: 2) {
            // The two links apart (FR-011): its own phone, then the match.
            Label(
                model.store.isPairReachable ? "iPhone connected" : WatchStandIn.Status.phoneOutOfReach.line,
                systemImage: model.store.isPairReachable ? "iphone.radiowaves.left.and.right" : "iphone.slash"
            )
            .foregroundStyle(model.store.isPairReachable ? .green : .secondary)

            ForEach(state.matchStatuses, id: \.line) { status in
                Label(status.line, systemImage: "applewatch.radiowaves.left.and.right")
                    .foregroundStyle(status == .onTheHostsPhone ? .green : .orange)
                    .multilineTextAlignment(.center)
            }
        }
        .scaledFont(size: 11)
        .padding(.bottom, 2)
    }

    /// A tint paints the label as well as the pill, which on grey reads as a disabled
    /// button — so the plain ones go untinted, the watchOS default the scoreboard uses.
    /// The colours keep theirs: on those the tinted label is the point.
    private func action(
        _ title: String,
        systemImage: String,
        tint: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.bordered)
        .tint(tint)
        .font(.footnote)
    }

    private func choose(_ player: PlayerID?) {
        WKInterfaceDevice.current().play(.click)
        model.store.setMe(player)
        choosingMe = false
    }

    private func perform(_ action: WatchMenu.Confirmation) {
        state.perform(action)
        confirming = nil
    }

    private func tint(_ row: WatchMenu.RoundAction) -> Color? {
        switch row {
        case .endRound: .orange
        case .finish: .red
        case .nextRound: .blue
        case .pause, .resume, .addTime, .pickTeams: nil
        }
    }
}
