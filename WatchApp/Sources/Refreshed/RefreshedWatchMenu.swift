import RekkertCore
import RekkertSync
import SwiftUI
import WatchKit

/// The page right of the score in the new look: everything that ends something, and how this
/// wrist reads the court.
struct RefreshedWatchMenu: View {
    @Environment(AppModel.self) private var model
    @Environment(\.refreshedPalette) private var palette
    @State private var confirming: WatchMenu.Confirmation?
    @State private var choosingMe = false
    @State private var joiningAgain = false
    @State private var showingCode = false
    @State private var showingGuests = false
    @State private var confirmingStopSharing = false
    @State private var confirmingLeave = false
    @State private var joiningAnother = false

    private static let sidesRow = 1

    private var state: WatchMenuState { WatchMenuState(model: model) }
    private var menu: WatchMenu { state.menu }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 6) {
                    Text(model.store.state?.title ?? "Rekkert")
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)

                    if case .tournament(let tournament)? = model.store.state, let plan = tournament.plan {
                        Text(plan.progress)
                            .font(.footnote)
                            .foregroundStyle(GlassTheme.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }

                    status

                    RefreshedWatchPhonesMatchBanner()

                    sharing

                    RefreshedWatchWorkoutRows()

                    rounds

                    WatchGlassRow("Sides: \(model.sides.mode.title)", systemImage: model.sides.mode.symbol) {
                        WKInterfaceDevice.current().play(.click)
                        model.sides.mode = model.sides.mode.next
                    }
                    .accessibilityHint(state.sidesHint)
                    .id(Self.sidesRow)

                    WatchGlassRow("Layout: \(model.sides.boardLayout.title)", systemImage: model.sides.boardLayout.symbol) {
                        WKInterfaceDevice.current().play(.click)
                        model.sides.boardLayout = model.sides.boardLayout.next
                    }
                    .accessibilityHint(model.sides.boardLayout == .stacked ? "Your team at the bottom, theirs on top" : "The two teams next to each other")

                    WatchGlassRow("Serve: \(model.sides.serveStyle.title)", systemImage: "tennisball") {
                        WKInterfaceDevice.current().play(.click)
                        model.sides.serveStyle = model.sides.serveStyle.next
                    }
                    .accessibilityHint(model.sides.serveStyle == .serviceBoxes ? "The box the server stands in is framed" : "A two-cell badge by the server's name")

                    WatchGlassRow("Swap sides", systemImage: "rectangle.2.swap") {
                        WKInterfaceDevice.current().play(.click)
                        model.sides.flip(from: state.layout, display: model.store.display, session: model.store.log.sessionID)
                    }

                    WatchGlassRow("Buzz: \(model.store.haptics.mode.displayName)", systemImage: "hand.tap") {
                        WKInterfaceDevice.current().play(.click)
                        model.store.setHaptics(mode: model.store.haptics.mode.next)
                    }
                    .accessibilityHint(model.store.haptics.mode.explanation)

                    WatchGlassRow("Swap phone sides", systemImage: "rectangle.2.swap") {
                        WKInterfaceDevice.current().play(.click)
                        model.store.toggleScoreboardMirrored()
                    }

                    if menu.offersUndo {
                        WatchGlassRow("Undo", systemImage: "arrow.uturn.backward") {
                            WKInterfaceDevice.current().play(.retry)
                            model.store.undoLast()
                        }
                        .disabled(!model.store.canUndo)
                    }

                    ending

                    if model.standIn.canJoinAgain {
                        WatchGlassRow("Join again", systemImage: "arrow.right.circle") {
                            WKInterfaceDevice.current().play(.click)
                            model.standIn.joinAgain()
                            joiningAgain = true
                        }
                    }

                    WatchGlassRow("Join a match", systemImage: "person.2") {
                        joiningAnother = true
                    }

                    CommitLabel()
                        .padding(.top, 4)
                }
                .padding(.horizontal, 2)
            }
            .task {
                #if DEBUG
                if WatchDemoLaunch.page == "menu-sides" { reader.scrollTo(Self.sidesRow, anchor: .top) }
                #endif
            }
        }
        .containerBackground(GlassTheme.background, for: .tabView)
        .sheet(isPresented: $joiningAgain) { WatchJoinView() }
        .sheet(isPresented: $joiningAnother) { WatchJoinView() }
        .sheet(isPresented: $showingCode) { NavigationStack { WatchCodeView() } }
        .sheet(isPresented: $showingGuests) { NavigationStack { WatchGuestsView() } }
        .sheet(isPresented: $choosingMe) { meList }
        .task {
            #if DEBUG
            if WatchDemoLaunch.page == "code" { showingCode = true }
            #endif
        }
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
        .confirmationDialog(WatchMenu.stopSharingQuestion, isPresented: $confirmingStopSharing, titleVisibility: .visible) {
            Button("Stop sharing", role: .destructive) {
                WKInterfaceDevice.current().play(.click)
                model.standIn.stopHosting()
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(
            confirming.map(state.question) ?? "",
            isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } }),
            titleVisibility: .visible,
            presenting: confirming
        ) { pending in
            Button(pending.confirmLabel, role: pending.endsSession ? .destructive : nil) {
                state.perform(pending)
                confirming = nil
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    /// How the sharing stands, first of all: the scoreboard keeps its top line for the court.
    private var status: some View {
        VStack(spacing: 2) {
            if let sharingLine {
                Label(sharingLine, systemImage: "person.2.wave.2")
                    .foregroundStyle(GlassTheme.settled)
            }
            Label(
                model.store.isPairReachable ? "iPhone connected" : WatchStandIn.Status.phoneOutOfReach.line,
                systemImage: model.store.isPairReachable ? "iphone.radiowaves.left.and.right" : "iphone.slash"
            )
            .foregroundStyle(model.store.isPairReachable ? GlassTheme.settled : GlassTheme.secondary)

            ForEach(state.matchStatuses, id: \.line) { status in
                Label(status.line, systemImage: "applewatch.radiowaves.left.and.right")
                    .foregroundStyle(status == .onTheHostsPhone ? GlassTheme.settled : .orange)
                    .multilineTextAlignment(.center)
            }
        }
        .watchFont(12, weight: .medium, relativeTo: .caption2)
        .padding(.bottom, 2)
    }

    private var sharingLine: String? {
        #if DEBUG
        if let demo = WatchDemoLaunch.hosting { return "Sharing · \(demo.count) of \(demo.limit)" }
        #endif
        guard menu.offersSharing, let hosting = model.standIn.hosting, hosting.isSharing else { return nil }
        return "Sharing · \(hosting.countLine)"
    }

    @ViewBuilder
    private var sharing: some View {
        if menu.offersSharing {
            if model.standIn.hosting?.isSharing == true {
                WatchGlassRow("Code", systemImage: "qrcode") { showingCode = true }
                WatchGlassRow("Who's on", systemImage: "person.2") { showingGuests = true }
                WatchGlassRow("Stop sharing", systemImage: "xmark.circle", tint: GlassTheme.destructive) {
                    confirmingStopSharing = true
                }
            } else {
                WatchGlassRow("Share", systemImage: "square.and.arrow.up") {
                    WKInterfaceDevice.current().play(.click)
                    model.standIn.startHosting()
                    showingCode = true
                }
            }
        }
    }

    @ViewBuilder
    private var rounds: some View {
        ForEach(menu.roundActions) { row in
            WatchGlassRow(row.title, systemImage: row.symbol, tint: tint(row)) {
                confirming = state.tap(row)
            }
            .disabled(!row.isEnabled)
        }
        meRow
    }

    @ViewBuilder
    private var meRow: some View {
        if let state = model.store.state {
            WatchGlassRow(MeRoster.title(model.store.meChoice, in: state), systemImage: "person.crop.circle") {
                choosingMe = true
            }
            .accessibilityHint(state.isTournament
                ? "Your end of the court, and your points when the watch buzzes. Only your court buzzes."
                : "Your end of the court, and your points when the watch buzzes")
        }
    }

    @ViewBuilder
    private var meList: some View {
        if let state = model.store.state {
            List {
                ForEach(MeRoster.options(in: state)) { option in
                    Button { choose(option.choice) } label: {
                        HStack(spacing: 6) {
                            if let side = option.side {
                                Circle().fill(palette.court(0).color(side)).frame(width: 10, height: 10)
                                    .accessibilityHidden(true)
                            }
                            Text(option.title)
                            Spacer(minLength: 0)
                            if option.choice == model.store.meChoice {
                                Image(systemName: "checkmark").accessibilityLabel("Chosen")
                            }
                        }
                    }
                }
            }
        }
    }

    private var ending: some View {
        ForEach(menu.endings) { ending in
            WatchGlassRow(ending.title, systemImage: ending.symbol, tint: ending.confirmation?.endsSession == true ? GlassTheme.destructive : nil) {
                if let confirmation = ending.confirmation { confirming = confirmation } else { confirmingLeave = true }
            }
        }
    }

    private func tint(_ row: WatchMenu.RoundAction) -> Color? {
        switch row {
        case .endRound: .orange
        case .finish: GlassTheme.destructive
        case .nextRound: GlassTheme.accentText
        case .pause, .resume, .addTime: nil
        }
    }

    private func choose(_ choice: MeChoice?) {
        WKInterfaceDevice.current().play(.click)
        model.store.setMe(choice)
        choosingMe = false
    }
}

extension WatchSidePreferences.BoardLayout {
    var symbol: String {
        switch self {
        case .sideBySide: "rectangle.split.2x1"
        case .stacked: "rectangle.split.1x2"
        }
    }

    var next: Self { self == .sideBySide ? .stacked : .sideBySide }
}

extension WatchSidePreferences.ServeStyle {
    var next: Self { self == .badge ? .serviceBoxes : .badge }
}
