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

/// The start screen: Share, Start workout and Join a match, and nothing to scroll. What each
/// says comes from `WatchStart`; a notice that wants an answer comes up over it.
struct RefreshedWatchIdlePage: View {
    @Environment(AppModel.self) private var model
    @State private var joining = false
    @State private var showingCode = false
    @State private var showingSharing = false
    @State private var confirmingLeave = false

    private var start: WatchStart {
        WatchStart(
            isGuest: isGuest,
            hostName: hostName,
            sharingCountLine: sharingCountLine,
            canFollowPhone: model.standIn.phonesMatchElsewhere == .canFollow,
            phonesHostName: model.standIn.phonesHostName,
            canJoinAgain: model.standIn.canJoinAgain,
            isPhoneReachable: model.store.isPairReachable,
            cannotReachPhoneForHosting: model.standIn.hostingTrouble == .cannotReachPhone,
            workoutAvailable: model.workout.isAvailable,
            workoutTracking: model.workout.isTracking
        )
    }

    private var isGuest: Bool {
        #if DEBUG
        if WatchDemoLaunch.guestOf != nil { return true }
        #endif
        return model.store.side == .guest
    }

    private var hostName: String? {
        #if DEBUG
        if let demo = WatchDemoLaunch.guestOf { return demo }
        #endif
        return model.store.hostName ?? model.standIn.phonesHostName
    }

    private var sharingCountLine: String? {
        #if DEBUG
        if let demo = WatchDemoLaunch.hosting { return "\(demo.count) of \(demo.limit)" }
        #endif
        guard let hosting = model.standIn.hosting, hosting.isSharing else { return nil }
        return hosting.countLine
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            buttons
            ScrollView { buttons }
        }
        .containerBackground(GlassTheme.background, for: .tabView)
        .sheet(isPresented: $joining) { WatchJoinView() }
        .sheet(isPresented: $showingCode) { WatchCodeView() }
        .sheet(isPresented: $showingSharing) { RefreshedWatchSharingSheet() }
        .sheet(isPresented: following) {
            RefreshedWatchWorkoutFollowCard()
                .padding(.horizontal, 2)
                .interactiveDismissDisabled()
        }
        .sheet(isPresented: turnedAway) { turnedAwayNotice.interactiveDismissDisabled() }
        .confirmationDialog(WatchMenu.leaveQuestion(host: hostName), isPresented: $confirmingLeave, titleVisibility: .visible) {
            Button("Leave", role: .destructive) { model.sharing.leave() }
        }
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

    private var buttons: some View {
        let start = start
        return VStack(spacing: 4) {
            if let status = start.status {
                Text(status)
                    .watchFont(11, weight: .medium, relativeTo: .caption2)
                    .foregroundStyle(.orange)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            shareSlot(start.share)
            if let workout = start.workout { workoutSlot(workout) }
            joinSlot(start.join)
        }
        .padding(.horizontal, 2)
        .frame(maxHeight: .infinity)
    }

    @ViewBuilder
    private func shareSlot(_ share: WatchStart.Share) -> some View {
        switch share {
        case .share:
            WatchGlassRow(share.title, systemImage: "person.2.wave.2", alignment: .center) {
                WKInterfaceDevice.current().play(.click)
                model.standIn.startHosting()
                showingCode = true
            }
        case .sharing:
            WatchGlassRow(share.title, systemImage: "qrcode", alignment: .center) { showingSharing = true }
        case .guest:
            Button { confirmingLeave = true } label: {
                RefreshedWatchStartSlot(title: share.title, systemImage: "rectangle.portrait.and.arrow.right", line: "Waiting for the next match")
            }
            .buttonStyle(WatchGlassRowStyle(alignment: .center))
            .accessibilityHint("Leaves the sharing")
        }
    }

    private func workoutSlot(_ workout: WatchStart.Workout) -> some View {
        Button { RefreshedWatchWorkoutToggle.toggle(model.workout) } label: {
            RefreshedWatchStartSlot(
                title: workout.title,
                systemImage: workout == .start ? "figure.tennis" : "stop.circle",
                line: RefreshedWatchWorkoutToggle.line(model.workout)
            )
        }
        .buttonStyle(WatchGlassRowStyle(tint: workout == .stop ? .pink : nil, alignment: .center))
    }

    private func joinSlot(_ join: WatchStart.Join) -> some View {
        WatchGlassRow(join.title, systemImage: join == .joinAgain ? "arrow.right.circle" : "person.2", alignment: .center) {
            switch join {
            case .join:
                joining = true
            case .getOnPhonesMatch:
                WKInterfaceDevice.current().play(.click)
                model.standIn.followThePhone()
            case .joinAgain:
                WKInterfaceDevice.current().play(.click)
                model.standIn.joinAgain()
                joining = true
            }
        }
    }

    private var following: Binding<Bool> {
        Binding(
            get: { model.follower.stopsAt != nil || model.follower.isAskingToStop },
            set: { _ in }
        )
    }

    private var turnedAway: Binding<Bool> {
        Binding(
            get: { model.standIn.phoneTurnedAway != nil },
            set: { if !$0 { model.standIn.dismissPhoneTurnedAway() } }
        )
    }

    @ViewBuilder
    private var turnedAwayNotice: some View {
        if let turnedAway = model.standIn.phoneTurnedAway {
            ScrollView {
                VStack(spacing: 6) {
                    Text(SharingFailure.noRoom.title(code: ""))
                        .font(.footnote.weight(.semibold))
                    Text(SharingFailure.noRoom.watchAdvice(limit: turnedAway.limit))
                        .watchFont(11, relativeTo: .caption2)
                        .foregroundStyle(GlassTheme.secondary)
                        .multilineTextAlignment(.center)
                    WatchGlassRow("OK", alignment: .center) { model.standIn.dismissPhoneTurnedAway() }
                }
                .padding(.horizontal, 2)
            }
        }
    }
}

/// A start-screen button with the line that belongs to it inside, rather than under it, so three
/// of them fit a 40 mm case without scrolling.
private struct RefreshedWatchStartSlot: View {
    let title: String
    let systemImage: String
    let line: String?

    var body: some View {
        VStack(spacing: 1) {
            Label(title, systemImage: systemImage)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let line {
                Text(line)
                    .watchFont(10, relativeTo: .caption2)
                    .foregroundStyle(GlassTheme.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }
}

/// A host's sharing from the start screen: the code, who is on, and the way to stop.
private struct RefreshedWatchSharingSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var showingCode = false
    @State private var showingGuests = false
    @State private var confirmingStop = false

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if let hosting = model.standIn.hosting, hosting.isSharing {
                    Text("Sharing · \(hosting.countLine)")
                        .watchFont(13, weight: .semibold, relativeTo: .caption2)
                }
                WatchGlassRow("Code", systemImage: "qrcode") { showingCode = true }
                WatchGlassRow("Who's on", systemImage: "person.2") { showingGuests = true }
                WatchGlassRow("Stop sharing", systemImage: "xmark.circle", tint: GlassTheme.destructive, role: .destructive) {
                    confirmingStop = true
                }
            }
            .padding(.horizontal, 2)
        }
        .sheet(isPresented: $showingCode) { WatchCodeView() }
        .sheet(isPresented: $showingGuests) { NavigationStack { WatchGuestsView() } }
        .confirmationDialog(WatchMenu.stopSharingQuestion, isPresented: $confirmingStop, titleVisibility: .visible) {
            Button("Stop sharing", role: .destructive) {
                WKInterfaceDevice.current().play(.click)
                model.standIn.stopHosting()
                dismiss()
            }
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
                WatchGlassRow("Quick match", systemImage: "bolt") {
                    let start = { [store = model.store] in
                        store.configure(.traditional(rules: TraditionalRules(), teams: BySide(a: .home, b: .away)))
                    }
                    if model.store.startingOwnMatchTakesPhoneOff { pendingStart = start } else { start() }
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
                if let plan = tournament.plan {
                    Text(plan.progress)
                        .font(.footnote)
                        .foregroundStyle(GlassTheme.secondary)
                        .lineLimit(2)
                }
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
