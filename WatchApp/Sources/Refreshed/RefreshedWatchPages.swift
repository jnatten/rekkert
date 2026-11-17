import RekkertCore
import RekkertSync
import SwiftUI
import WatchKit

/// The phone is on a shared match and the wrist is not: one tap where that can be put right.
struct RefreshedWatchPhonesMatchBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let elsewhere {
            VStack(spacing: 6) {
                Text(WatchCourt.phonesMatch(host: model.standIn.phonesHostName))
                    .font(.footnote.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                switch elsewhere {
                case .canFollow:
                    Button("Get on it", systemImage: "arrow.right.circle") {
                        WKInterfaceDevice.current().play(.click)
                        model.standIn.followThePhone()
                    }
                    .watchPrimaryButton()
                    .font(.footnote.weight(.semibold))
                case .phoneOutOfReach:
                    note(WatchStandIn.Status.phoneOutOfReach.line)
                case .phoneCannotReachHost:
                    note("Your iPhone can't reach the host")
                }
            }
            .watchCard(padding: 8)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .watchFont(11, relativeTo: .caption2)
            .foregroundStyle(GlassTheme.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    private var elsewhere: WatchStandIn.PhonesMatch? {
        #if DEBUG
        if let demo = WatchDemoLaunch.phonesMatchElsewhere { return demo }
        #endif
        return model.standIn.phonesMatchElsewhere
    }
}

/// The start screen's sharing: share, the code and stop for a host; whose sharing it is and the
/// way off for a guest waiting for the next match.
struct RefreshedWatchSharingCard: View {
    @Environment(AppModel.self) private var model
    @State private var showingCode = false
    @State private var confirmingStop = false
    @State private var confirmingLeave = false

    var body: some View {
        VStack(spacing: 6) {
            if model.store.side == .guest {
                guest
            } else if let hosting = model.standIn.hosting, hosting.isSharing {
                Text("Sharing · \(hosting.countLine)")
                    .watchFont(13, weight: .semibold, relativeTo: .caption2)
                WatchGlassRow("Code", systemImage: "qrcode", alignment: .center) { showingCode = true }
                WatchGlassRow("Stop sharing", systemImage: "xmark.circle", tint: GlassTheme.destructive, role: .destructive, alignment: .center) {
                    confirmingStop = true
                }
            } else {
                WatchGlassRow("Share", systemImage: "person.2.wave.2", alignment: .center) {
                    model.standIn.startHosting()
                    showingCode = true
                }
            }
            if model.standIn.hostingTrouble == .cannotReachPhone, model.store.side != .guest {
                Text("Can't reach your iPhone")
                    .watchFont(11, relativeTo: .caption2)
                    .foregroundStyle(.orange)
            }
        }
        .sheet(isPresented: $showingCode) { WatchCodeView() }
        .confirmationDialog(
            WatchMenu.stopSharingQuestion,
            isPresented: $confirmingStop,
            titleVisibility: .visible
        ) {
            Button("Stop sharing", role: .destructive) { model.standIn.stopHosting() }
        }
        .confirmationDialog(
            WatchMenu.leaveQuestion(host: hostName),
            isPresented: $confirmingLeave,
            titleVisibility: .visible
        ) {
            Button("Leave", role: .destructive) { model.sharing.leave() }
        }
    }

    private var hostName: String? { model.store.hostName ?? model.standIn.phonesHostName }

    private var guest: some View {
        VStack(spacing: 6) {
            VStack(spacing: 2) {
                Text(hostName.map { "On \($0)'s sharing" } ?? "On a shared match")
                    .watchFont(13, weight: .semibold, relativeTo: .caption2)
                    .multilineTextAlignment(.center)
                Text("Waiting for the next match")
                    .watchFont(11, relativeTo: .caption2)
                    .foregroundStyle(GlassTheme.secondary)
            }
            .frame(maxWidth: .infinity)
            .watchCard(padding: 8)
            WatchGlassRow("Leave", systemImage: "rectangle.portrait.and.arrow.right", tint: GlassTheme.destructive, role: .destructive, alignment: .center) {
                confirmingLeave = true
            }
        }
        .accessibilityElement(children: .contain)
    }
}

struct RefreshedWatchIdlePage: View {
    @Environment(AppModel.self) private var model
    @State private var joining = false
    @State private var pendingStart: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                RefreshedWatchWorkoutFollowCard()
                RefreshedWatchPhonesMatchBanner()
                RefreshedWatchSharingCard()

                if let turnedAway = model.standIn.phoneTurnedAway {
                    VStack(spacing: 6) {
                        Text(SharingFailure.noRoom.title(code: ""))
                            .font(.footnote.weight(.semibold))
                        Text(SharingFailure.noRoom.watchAdvice(limit: turnedAway.limit))
                            .watchFont(11, relativeTo: .caption2)
                            .foregroundStyle(GlassTheme.secondary)
                            .multilineTextAlignment(.center)
                        WatchGlassRow("OK", alignment: .center) { model.standIn.dismissPhoneTurnedAway() }
                    }
                    .frame(maxWidth: .infinity)
                    .watchCard(padding: 8)
                }

                Label(
                    model.store.isPairReachable ? "iPhone connected" : "iPhone not reachable",
                    systemImage: model.store.isPairReachable ? "iphone.radiowaves.left.and.right" : "iphone.slash"
                )
                .watchFont(11, weight: .medium, relativeTo: .caption2)
                .foregroundStyle(model.store.isPairReachable ? GlassTheme.settled : GlassTheme.secondary)

                WatchGlassRow("Quick match", systemImage: "bolt", alignment: .center) {
                    let start = { [store = model.store] in
                        store.configure(.traditional(rules: TraditionalRules(), teams: BySide(a: .home, b: .away)))
                    }
                    if model.store.startingOwnMatchTakesPhoneOff { pendingStart = start } else { start() }
                }

                WatchGlassRow("Join a match", systemImage: "person.2", alignment: .center) { joining = true }

                if model.standIn.canJoinAgain {
                    WatchGlassRow("Join again", systemImage: "arrow.right.circle", alignment: .center) {
                        WKInterfaceDevice.current().play(.click)
                        model.standIn.joinAgain()
                        joining = true
                    }
                }

                RefreshedWatchWorkoutRows(alignment: .center)

                CommitLabel()
                    .padding(.top, 4)
            }
            .padding(.horizontal, 2)
        }
        .containerBackground(GlassTheme.background, for: .tabView)
        .sheet(isPresented: $joining) { WatchJoinView() }
        .asksBeforeTakingThePhoneOff($pendingStart)
        .confirmationDialog(
            model.store.betweenMatches.ask?.watchTitle ?? "",
            isPresented: Binding(
                get: { model.store.lastResult == nil && model.store.betweenMatches.ask != nil },
                set: { _ in }
            ),
            titleVisibility: .visible,
            presenting: model.store.betweenMatches.ask
        ) { ask in
            switch ask.side {
            case .host:
                Button("Keep sharing", role: .cancel) { model.standIn.answer(.keepSharing) }
                Button("Stop sharing", role: .destructive) { model.standIn.answer(.stopSharing) }
            case .guest:
                Button("Stay", role: .cancel) { model.standIn.answer(.stay) }
                Button("Leave", role: .destructive) { model.standIn.answer(.leave) }
            }
        } message: { ask in
            if let line = ask.watchLine(limit: model.standIn.hosting?.limit) { Text(line) }
        }
        .task {
            #if DEBUG
            if WatchDemoLaunch.joinCode != nil { joining = true }
            #endif
        }
    }
}

/// One swipe from the start page, so a long list never pushes the start buttons out of sight.
struct RefreshedWatchPresetsPage: View {
    @Environment(AppModel.self) private var model
    @State private var pendingStart: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if let hosting = model.standIn.hosting, hosting.isSharing {
                    Text("Sharing · \(hosting.countLine)")
                        .watchFont(11, relativeTo: .caption2)
                        .foregroundStyle(GlassTheme.secondary)
                }
                if model.store.presets.isEmpty {
                    empty
                } else {
                    Text("Presets")
                        .font(.headline)
                    ForEach(model.store.presets.presets) { preset in
                        Button {
                            let start = { [store = model.store] in store.start(preset) }
                            if model.store.startingOwnMatchTakesPhoneOff { pendingStart = start } else { start() }
                        } label: {
                            let mode = GameMode(preset.configuration)
                            HStack(spacing: 8) {
                                Image(systemName: preset.configuration.symbol)
                                    .watchFont(13, weight: .semibold, relativeTo: .caption2)
                                    .foregroundStyle(GlassTheme.tint(mode))
                                    .frame(width: 26, height: 26)
                                    .background(GlassTheme.tint(mode).opacity(0.2), in: .rect(cornerRadius: 7, style: .continuous))
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(preset.name)
                                        .font(.footnote.weight(.semibold))
                                        .lineLimit(1)
                                    Text(preset.configuration.summary)
                                        .watchFont(11, relativeTo: .caption2)
                                        .foregroundStyle(GlassTheme.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .watchCard(padding: 8)
                            .contentShape(.rect(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 2)
        }
        .containerBackground(GlassTheme.background, for: .tabView)
        .asksBeforeTakingThePhoneOff($pendingStart)
    }

    private var empty: some View {
        VStack(spacing: 6) {
            Image(systemName: "list.bullet")
                .font(.title3)
                .foregroundStyle(GlassTheme.secondary)
            Text("No presets yet")
                .font(.headline)
            Text("Save a preset on your iPhone and it shows up here, ready to start.")
                .watchFont(11, relativeTo: .caption2)
                .multilineTextAlignment(.center)
                .foregroundStyle(GlassTheme.secondary)
        }
    }
}

/// A tournament with no round drawn yet. It sits in the deck like a court, so the menu and the
/// workout stay one swipe away.
struct RefreshedWatchNoRoundPage: View {
    @Environment(AppModel.self) private var model
    let tournament: Tournament

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "sportscourt")
                    .font(.title3)
                    .foregroundStyle(GlassTheme.secondary)
                Text(tournament.name.isEmpty ? tournament.format.displayName : tournament.name)
                    .font(.headline)
                    .multilineTextAlignment(.center)

                if tournament.playableCourts < 1 {
                    Text("Needs four players — add them on your iPhone.")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(GlassTheme.secondary)
                } else {
                    Text("No round drawn yet.")
                        .font(.footnote)
                        .foregroundStyle(GlassTheme.secondary)
                    if model.store.canRunRounds {
                        Button("Draw round") { model.store.nextRound() }
                            .watchPrimaryButton()
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .containerBackground(GlassTheme.background, for: .tabView)
    }
}

struct RefreshedWatchStandingsPage: View {
    let tournament: Tournament

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("Standings")
                    .font(.headline)
                VStack(spacing: 0) {
                    let standings = Leaderboard.standings(for: tournament)
                    ForEach(Array(standings.enumerated()), id: \.element.id) { index, standing in
                        HStack(spacing: 6) {
                            Text("\(index + 1)")
                                .watchFont(11, weight: .semibold, design: .rounded, relativeTo: .caption2)
                                .monospacedDigit()
                                .foregroundStyle(GlassTheme.secondary)
                                .frame(minWidth: 16, alignment: .trailing)
                            Text(standing.player.name)
                                .font(.footnote)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            if tournament.isLadder {
                                Text(standing.court.map { "C\($0 + 1)" } ?? "–")
                                    .watchFont(11, relativeTo: .caption2)
                                    .foregroundStyle(GlassTheme.secondary)
                                Text("\(standing.roundsWon)")
                                    .watchFont(14, weight: .semibold, design: .rounded, relativeTo: .footnote)
                                    .monospacedDigit()
                            } else {
                                Text("\(standing.total)")
                                    .watchFont(14, weight: .semibold, design: .rounded, relativeTo: .footnote)
                                    .monospacedDigit()
                            }
                        }
                        .padding(.vertical, 5)
                        .accessibilityElement(children: .combine)
                        if index < standings.count - 1 {
                            GlassTheme.hairline.frame(height: 1)
                        }
                    }
                }
                .watchCard(padding: 8)
            }
            .padding(.horizontal, 2)
        }
        .containerBackground(GlassTheme.background, for: .tabView)
    }
}

struct RefreshedWatchWarmupPage: View {
    @Environment(AppModel.self) private var model
    let since: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label("Warm-up", systemImage: "figure.run")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GlassTheme.secondary)
            Text(timerInterval: min(since, Date()) ... .distantFuture, countsDown: false)
                .watchFont(30, weight: .semibold, design: .rounded, relativeTo: .title2)
                .monospacedDigit()
                .foregroundStyle(.yellow)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel("Warm-up time")
            if model.workout.isTracking {
                RefreshedWatchHeartRate()
            }
            Spacer(minLength: 0)
            if model.store.canRunRounds {
                Button {
                    WKInterfaceDevice.current().play(.start)
                    model.store.endWarmup()
                } label: {
                    Label("Start game", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .watchPrimaryButton()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 4)
        .containerBackground(GlassTheme.background, for: .tabView)
    }
}
