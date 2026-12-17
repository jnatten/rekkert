import Foundation
import Observation
import RekkertCore
import RekkertSync
#if os(watchOS)
import WatchKit
#else
import UIKit
import UserNotifications
import WatchConnectivity
#endif

@Observable
final class AppModel {
    let store: MatchStore
    /// Hosting and joining. On the watch only joining, and only while its phone cannot.
    let sharing: SharedSession
    #if !os(watchOS)
    /// The phone does the talking. The watch is on a wrist, not propped at the side of
    /// the court, so it has no announcer at all.
    let announcer = ScoreAnnouncer()
    /// The full-screen board is the phone's too.
    let fullscreen = FullscreenPreferences()
    let liveScore = LiveScoreActivity()
    var isBoardOnTV = false
    var showingBoard = false
    var showingTVGuide = false
    var showingHelp = false
    /// Home's navigation, held here so either look's Home opens where the other left off.
    var homePath: [HomeRoute] = []
    /// Settings or History opened over a match. Presented from the root, so it stays open when
    /// the look changes under it.
    var routeOverBoard: HomeRoute?
    /// Joined with the watch out of reach and notifications not allowed: the phone says the watch
    /// shows the match once Rekkert is opened on it (FR-027).
    var watchFollowsWhenOpened = false
    #endif
    #if os(watchOS)
    /// Which way this wrist reads the court. Device-local, like the phone's full-screen
    /// preferences — two people on one match read their own the way they are facing.
    let sides = WatchSidePreferences()
    /// The wrist itself. Only the watch has one, so only the watch buzzes — but what it does
    /// is set from either device and travels with the match.
    let haptics = WatchHaptics()
    let standIn: WatchStandIn
    #endif
    /// The workout, which only the watch can actually hold — the phone's counterpart is a
    /// remote control with the same shape, so the scoreboards can be written once.
    let workout: WorkoutController
    let follower: WorkoutFollower
    let roundAlarm = RoundAlarmFollower()
    /// What happened to this device's links, kept a week (FR-012).
    let recorder: LinkRecorder
    /// Driven from the match menu and presented at the root, so every scoreboard has it.
    var showingShareCode = false
    /// Joining is reachable from the start screen and from a match already in progress —
    /// somebody inviting you does not wait for you to have nothing on.
    var showingJoin = false

    var look: Look {
        #if DEBUG
        #if os(watchOS)
        if let look = WatchDemoLaunch.look { return look }
        #else
        if let look = DemoLaunch.look { return look }
        #endif
        #endif
        return store.appearance.effectiveLook
    }

    /// The pair's link as the badge and the status lines show it, which a demo switch can put up.
    /// Anything that acts on the link reads `store.isPairReachable`.
    var showsPairReachable: Bool {
        #if DEBUG
        #if os(watchOS)
        if WatchDemoLaunch.paired { return true }
        #else
        if DemoLaunch.paired { return true }
        #endif
        #endif
        return store.isPairReachable
    }
    private let sessionStore: SessionStore?
    private var runTask: Task<Void, Never>?

    init() {
        let persistence = try? SessionStore.applicationSupport()
        sessionStore = persistence
        let recorder = LinkRecorder(
            directory: LinkRecorder.standardDirectory ?? FileManager.default.temporaryDirectory,
            device: AppModel.recordsAs
        )
        self.recorder = recorder

        // One peer as far as the store is concerned; a watch and some other people's phones
        // as far as anybody else is.
        let links = FanOutTransport()
        links.attach(AppModel.makePairedTransport(recorder: recorder), as: .pairedDevice)
        let localNetwork = LocalNetworkTransport()
        links.attach(localNetwork, as: .sharedSession)
        // The same phones again, over the radio that goes on working with the screen off. A
        // peer on both hears everything twice, which the log does not mind: merging is a union
        // by event id, so a duplicate costs bytes and nothing else.
        let bluetooth = BluetoothTransport()
        links.attach(bluetooth, as: .sharedSession)
        bluetooth.onRestored = { [recorder] in Task { @MainActor in recorder.note(.launched(.restored)) } }

        let store = MatchStore(
            device: DeviceIdentity.current(),
            transport: links,
            store: persistence,
            session: try? persistence?.loadActive(),
            keepsHistory: AppModel.keepsHistory
        )
        store.recorder = recorder
        #if os(watchOS)
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true
        store.batteryLevel = { Double(WKInterfaceDevice.current().batteryLevel) }
        #else
        UIDevice.current.isBatteryMonitoringEnabled = true
        store.batteryLevel = { Double(UIDevice.current.batteryLevel) }
        #endif
        store.deviceNote = { AppModel.deviceNote }
        self.store = store
        let workout = WorkoutController()
        self.workout = workout
        follower = WorkoutFollower(workout: workout, cues: { [store] in store.haptics })
        let sharing = SharedSession(store: store, link: localNetwork, bluetooth: bluetooth, keeper: KeychainCodeKeeper())
        self.sharing = sharing
        #if os(watchOS)
        standIn = WatchStandIn(store: store, sharing: sharing)
        #endif
        roster = persistence?.loadRoster() ?? PlayerRoster()
        if AppModel.keepsHistory, let persistence {
            playerLinks = persistence.loadLinks()
        }
    }

    /// Whether a finished session is filed away on this device, which is what the result
    /// screen tells the user.
    var keepsFinishedSessions: Bool { AppModel.keepsHistory }

    /// Only the phone keeps a history; the watch has nowhere to show it and less room to
    /// store it.
    private static var keepsHistory: Bool {
        #if os(watchOS)
        false
        #else
        true
        #endif
    }

    private static var recordsAs: LinkRecordEntry.Device {
        #if os(watchOS)
        .watch
        #else
        .phone
        #endif
    }

    /// The watch's sharing record goes to its phone this way, and nowhere else.
    private static func makePairedTransport(recorder: LinkRecorder) -> any PeerTransport {
        #if canImport(WatchConnectivity)
        let transport = WatchConnectivityTransport()
        #if os(watchOS)
        recorder.send = { [transport] day, contents in transport.sendRecord(day: day, contents: contents) }
        #else
        transport.onRecord = { [weak recorder] day, contents in
            Task { @MainActor in recorder?.receive(watchDay: day, contents: contents) }
        }
        #endif
        return transport
        #else
        return LoopbackTransport(reachable: false)
        #endif
    }

    private static var launchedAs: LinkEvent.Launch {
        #if os(watchOS)
        WKApplication.shared().applicationState == .background ? .background : .user
        #else
        UIApplication.shared.applicationState == .background ? .background : .user
        #endif
    }

    /// What this device is running and how it is set, for the sharing record.
    private static var deviceNote: DeviceNote {
        #if os(watchOS)
        let device = WKInterfaceDevice.current()
        let reduceMotion = WKAccessibilityIsReduceMotionEnabled()
        #else
        let device = UIDevice.current
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        #endif
        return DeviceNote(
            app: CommitLabel.build,
            system: "\(device.systemName) \(device.systemVersion)",
            model: hardwareModel,
            lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
            reduceMotion: reduceMotion
        )
    }

    /// `Watch7,5`, or the one a simulator is standing in for.
    private static let hardwareModel: String = {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }()

    func start() {
        guard runTask == nil else { return }
        recorder.note(.launched(AppModel.launchedAs))
        recorder.offer(device: AppModel.deviceNote)
        runTask = Task { [store] in await store.run() }
        // A workout is between this device and the one in the same pocket. `MatchStore`
        // carries the messages and holds no opinion about them; the controller has the
        // opinions and cannot reach a transport.
        workout.publish = { [store, follower] signal in
            store.send(signal)
            follower.heard(signal)
        }
        store.onWorkout = { [weak self] signal in
            self?.workout.heard(signal)
            self?.follower.heard(signal)
            // What the phone has filed changed, and the lists showing it read through this.
            switch signal {
            case .finished, .series, .rated: self?.revision += 1
            case .stop, .pause, .resume, .running, .paused, .idle, .skipped: break
            }
        }
        // Joining, which the phone does whenever it can. The wrist asks and is told how it
        // went; the same two ends as the workout, the other way round.
        #if os(watchOS)
        store.onSharing = { [standIn] signal in standIn.heard(signal) }
        store.participantCount = { [standIn] in standIn.hosting?.participants.count ?? 0 }
        standIn.mayUseTheRadio = { [workout] in
            workout.isTracking || WKApplication.shared().applicationState == .active
        }
        Task { [standIn] in await standIn.run() }
        #else
        sharing.publish = { [store] state in Task { await store.send(.state(state)) } }
        sharing.onHostingStatus = { [weak self] status, isNews in self?.tellTheWatch(status, isNews: isNews) }
        sharing.onStandby = { [store] standby in Task { await store.send(.standby(standby)) } }
        sharing.onJoined = { [weak self] in self?.beckonTheWatch() }
        sharing.onStoppedByHost = { [store] host, reason in Task { await store.sendDurably(.hostStoppedSharing(host: host, reason: reason)) } }
        store.onSharing = { [weak self] signal in self?.joinFromWatch(signal) }
        liveScore.follow(store, look: { [unowned self] in self.look })
        #endif
        #if os(watchOS)
        // The store carries the points and holds no opinion about them; the wrist has the
        // opinions and cannot reach a transport. Exactly the shape the workout uses.
        haptics.sides = sides
        haptics.preferences = { [store] in store.haptics }
        haptics.display = { [store] in store.display }
        haptics.state = { [store] in store.state }
        haptics.me = { [store] in store.meChoice }
        haptics.isOurs = { [store] author in store.isOurs(author) }
        haptics.isInReach = { [standIn] in standIn.isInReachOfTheMatch }
        Task { [haptics] in await haptics.watchReach() }
        store.onPoint = { [haptics] point in haptics.heard(point) }
        standIn.onJoined = { [follower] session in follower.heard(.began(session)) }
        #endif
        store.onMatch = { [weak self, follower] moment in
            follower.heard(moment)
            #if os(iOS)
            if case .nextFromHost(let session) = moment { self?.announceTheNextMatch(session) }
            #endif
        }
        #if !os(watchOS)
        roundAlarm.onRing = { [announcer] in announcer.callTime() }
        #endif
        roundAlarm.follow(store)
        #if os(watchOS)
        // A session outlives the process that started it, so coming back to a stopped-looking
        // button while Health is still recording would be a lie.
        workout.recover()
        #endif
        // However this launch came about — opened, woken by the watch, or by the radio — a match
        // this device was sharing or on when the app was ended goes back to being shared.
        sharing.restore()
        #if DEBUG
        seedDemoIfRequested()
        #endif
    }

    #if DEBUG
    /// A heart that warms up, works through the rallies and is held for a coffee near the end.
    private static func demoSeries(of workoutID: UUID, from start: Date, lasting span: TimeInterval) -> WorkoutSeries {
        let interval = WorkoutSeries.interval(forSpan: span)
        let steps = Int(span / interval)
        let held = DateInterval(start: start.addingTimeInterval(4_200), duration: 300)
        var rates: [Int?] = []
        var energy: [Double] = []
        for step in 0 ..< steps {
            let at = start.addingTimeInterval(Double(step) * interval)
            if held.contains(at) {
                rates.append(nil)
                energy.append(0)
                continue
            }
            let minutes = Double(step) * interval / 60
            let warmth = min(1, minutes / 8)
            let rally = sin(minutes * 1.7) * 9 + sin(minutes * 0.31) * 6
            rates.append(Int(98 + warmth * 42 + rally))
            energy.append(0.6 + warmth * 1.0 + max(0, rally) / 15)
        }
        return WorkoutSeries(
            workoutID: workoutID, start: start, interval: interval,
            heartRate: rates, heartRateMax: rates.map { $0.map { $0 + 6 } }, activeEnergy: energy,
            pauses: [held]
        )
    }

    /// Two sets on golden point, the Blues just the stronger, a point every twenty-odd seconds.
    private static func demoMatch(from start: Date) -> (HistoryRecord, MatchTimeline)? {
        let device = DeviceID()
        var log = MatchLog(createdAt: start)
        var clock = start
        log.append(.configure(.traditional(
            rules: TraditionalRules(deuceRule: .goldenPoint),
            teams: BySide(a: TeamInfo(name: "Blues", players: ["Jonas", "Ada"]), b: TeamInfo(name: "Oranges", players: ["Kim", "Sam"]))
        ), at: start), from: device, at: start)
        var generator = DemoGenerator(seed: 7)
        while !(SessionReducer.state(of: log)?.isFinished ?? true) {
            clock = clock.addingTimeInterval(Double.random(in: 14 ... 34, using: &generator))
            let side: TeamSide = Double.random(in: 0 ..< 1, using: &generator) < 0.56 ? .a : .b
            log.append(.point(round: 0, court: 0, team: side), from: device, at: clock)
        }
        guard let state = SessionReducer.state(of: log) else { return nil }
        let record = HistoryRecord(
            id: log.sessionID, finishedAt: clock, title: state.title, state: state,
            startedAt: start, playedUntil: clock
        )
        return (record, MatchTimeline.make(from: log))
    }

    private static func demoPlayerHistory() -> [HistoryRecord] {
        func id(_ number: Int) -> UUID { UUID(uuidString: String(format: "00000000-0000-0000-0000-00000000D%03X", number))! }
        func set(_ winner: TeamSide, _ loser: Int) -> TraditionalState {
            var score = TraditionalState()
            score.completedSets = [SetResult(games: winner == .a ? BySide(a: 6, b: loser) : BySide(a: loser, b: 6), winner: winner)]
            score.winner = winner
            return score
        }
        var generator = DemoGenerator(seed: 11)
        let now = Date()
        var records: [HistoryRecord] = []

        let group = ["Jonas", "Ada", "Kim", "Sam", "Ola", "Siri", "Tor", "Bjørn"]
        for week in 0 ..< 3 {
            var tournament = Tournament(
                id: TournamentID(id(0x100 + week)), name: "Thursday", format: .americano,
                players: group.enumerated().map { Player(id: PlayerID(id(0x200 + week * 16 + $0.offset)), name: $0.element) },
                config: TournamentConfig(pointRules: PointCountRules(target: 16), courtCount: 2)
            )
            for round in 0 ..< 4 {
                guard let next = try? TournamentEngine.appendingRound(to: tournament) else { break }
                tournament = next
                for court in tournament.rounds[round].matches.indices {
                    let a = Int.random(in: 4 ... 12, using: &generator)
                    tournament.rounds[round].matches[court].state.points = BySide(a: a, b: 16 - a)
                }
            }
            tournament.isFinished = true
            let finished = now.addingTimeInterval(Double(week - 3) * 7 * 86_400)
            records.append(HistoryRecord(id: id(week), finishedAt: finished, title: tournament.name, state: .tournament(tournament)))
        }

        var friendly = FriendlySession(
            id: FriendlyID(id(0x300)), name: "Fredagsmiks",
            players: ["Jonas", "Ola", "Kari", "Ola", "Siri"].enumerated().map { Player(id: PlayerID(id(0x310 + $0.offset)), name: $0.element) }
        )
        for round in 0 ..< 4 {
            guard let next = try? FriendlyScheduler.appendingRound(to: friendly) else { break }
            friendly = next
            friendly.rounds[round].score = set(round.isMultiple(of: 3) ? .b : .a, Int.random(in: 1 ... 4, using: &generator))
        }
        friendly.isFinished = true
        records.append(HistoryRecord(id: id(0x10), finishedAt: now.addingTimeInterval(-4 * 86_400), title: friendly.name, state: .friendly(friendly)))

        let matches: [([String], [String], TeamSide)] = [
            (["Jonas", "Ada"], ["Kim", "Sam"], .a),
            (["Jon", "Ada"], ["Kim", "Sam"], .a),
            (["Jonas", "Kim"], ["Ada", "Sam"], .b),
            (["Jonas", "Ada"], ["Ola", "Siri"], .a),
        ]
        for (index, match) in matches.enumerated() {
            let state = SessionState.traditional(TraditionalSession(
                rules: TraditionalRules(setsToWin: 1),
                teams: BySide(a: TeamInfo(name: "Us", players: match.0), b: TeamInfo(name: "Them", players: match.1)),
                score: set(match.2, 3),
                name: index == 0 ? "Club final" : ""
            ))
            records.append(HistoryRecord(
                id: id(0x20 + index), finishedAt: now.addingTimeInterval(Double(-index - 1) * 86_400),
                title: state.title, state: state,
                note: index == 0 ? "Court 3, and windy. Ada served the last three games out." : nil
            ))
        }
        return records
    }
    #endif

    #if os(watchOS)
    var joining: SharingState { standIn.joining }

    func join(_ code: SessionCode) { standIn.join(code) }

    func stopJoining() { standIn.cancel() }

    func joinScreenClosed() { standIn.joinScreenClosed() }
    #else
    /// The wrist has typed a code, or given up on one. Doing the thing is this end's job.
    private func joinFromWatch(_ signal: SharingSignal) {
        switch signal {
        case .join(let code): sharing.join(code, forTheWatch: true)
        case .cancel: sharing.cancelJoiningFromTheWatch()
        // Said by this end, not heard by it.
        case .state, .standby, .hostingStatus, .hostStoppedSharing: break
        // "Get on it": the wrist asked for the match this phone is on.
        case .followPhone: store.offerToThePair()
        // The host's wrist, with this phone in a bag. Answered with what is being shared.
        case .startHosting: sharing.startHostingFromTheWatch()
        case .stopHosting: sharing.stopHostingFromTheWatch()
        case .answered, .newMatch: break
        }
    }
    #endif

    #if DEBUG
    /// `-rekkert-demo traditional|americano|mexicano|ladder` seeds a session at launch. simctl
    /// cannot tap, so this is how the watch/phone sync path gets verified headlessly.
    private func seedDemoIfRequested() {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-rekkert-demo-presets") {
            store.savePreset(Preset(name: "Vinnerbane", configuration: .winnerCourt(
                rules: WinnerCourtRules(deuceRule: .goldenPoint),
                teams: BySide(a: TeamInfo(name: "Us"), b: TeamInfo(name: "Them"))
            )))
            store.savePreset(Preset(name: "Thursday americano", configuration: .tournament(
                format: .americano, name: "Thursday",
                players: ["Jonas", "Ada", "Kim", "Sam", "Ola", "Siri", "Tor", "Bjørn"].map { Player(name: $0) },
                config: TournamentConfig(pointRules: PointCountRules(target: 16), courtCount: 2)
            )))
            store.savePreset(Preset(name: "Fredagsmiks", configuration: .friendly(
                name: "Fredagsmiks",
                players: ["Jonas", "Ola", "Kari", "Trond", "Siri"].map { Player(name: $0) },
                rules: TraditionalRules(setsToWin: 1, deuceRule: .goldenPoint)
            )))
            store.savePreset(Preset(name: "Best of 3", configuration: .traditional(
                rules: TraditionalRules(deuceRule: .starPoint),
                teams: BySide(a: TeamInfo(name: "Us"), b: TeamInfo(name: "Them"))
            )))
        }
        if arguments.contains("-rekkert-demo-players") {
            for record in Self.demoPlayerHistory() { try? sessionStore?.archive(record) }
        }
        // `-rekkert-demo-period last:30:day`, `previous:year`, `current:month`, `year:2025` or `all`.
        if let index = arguments.firstIndex(of: "-rekkert-demo-period"), index + 1 < arguments.count {
            let parts = arguments[index + 1].split(separator: ":").map(String.init)
            let unit = parts.last.flatMap(PeriodUnit.init(rawValue:)) ?? .day
            switch parts.first {
            case "last": statsPeriod = .last(parts.count > 1 ? Int(parts[1]) ?? 30 : 30, unit)
            case "current": statsPeriod = .current(unit)
            case "previous": statsPeriod = .previous(unit)
            case "year": statsPeriod = .year(parts.count > 1 ? Int(parts[1]) ?? 2026 : 2026)
            default: statsPeriod = .allTime
            }
        }
        if arguments.contains("-rekkert-demo-workouts") {
            let start = Date().addingTimeInterval(-7_200)
            let workoutID = UUID()
            try? sessionStore?.archive(Self.demoSeries(of: workoutID, from: start, lasting: 5_400))
            if let (record, timeline) = Self.demoMatch(from: start.addingTimeInterval(600)) {
                try? sessionStore?.archive(record)
                try? sessionStore?.archive(timeline, for: record.id)
            }
            try? sessionStore?.archive(WorkoutRecord(
                id: workoutID, startedAt: start, endedAt: start.addingTimeInterval(5_400),
                duration: 5_400, activeEnergyKilocalories: 612, basalEnergyKilocalories: 118,
                heartRateAverage: 131, heartRateMaximum: 174,
                heartRateZoneTimes: [
                    HeartRateZoneTime(zone: 1, lowerBound: nil, upperBound: 133, duration: 1_284),
                    HeartRateZoneTime(zone: 2, lowerBound: 134, upperBound: 145, duration: 1_902),
                    HeartRateZoneTime(zone: 3, lowerBound: 146, upperBound: 157, duration: 1_734),
                    HeartRateZoneTime(zone: 4, lowerBound: 158, upperBound: 169, duration: 438),
                    HeartRateZoneTime(zone: 5, lowerBound: 170, upperBound: nil, duration: 42),
                ]
            ))
            let earlier = start.addingTimeInterval(-259_200)
            try? sessionStore?.archive(WorkoutRecord(
                id: UUID(), startedAt: earlier, endedAt: earlier.addingTimeInterval(3_900),
                duration: 3_900, activeEnergyKilocalories: 428, basalEnergyKilocalories: 85,
                heartRateAverage: 126, heartRateMaximum: 166
            ))
        }
        if arguments.contains("-rekkert-demo-timeline"),
           let (record, timeline) = Self.demoMatch(from: Date().addingTimeInterval(-6_600)) {
            try? sessionStore?.archive(record)
            try? sessionStore?.archive(timeline, for: record.id)
        }
        // Not behind `#if os(watchOS)`: the phone is only ever told about a workout by a real
        // watch, so without this its badge and its rows cannot be put in front of `simctl`.
        if arguments.contains("-rekkert-demo-workout") { workout.pretendRunning() }
        if arguments.contains("-rekkert-demo-workout-paused") { workout.pretendRunning(paused: true) }
        if arguments.contains("-rekkert-demo-effort") {
            let newest = workouts.first
            workout.pretendFinished(EffortQuestion(
                id: newest?.id ?? UUID(),
                startedAt: newest?.startedAt ?? Date().addingTimeInterval(-5_400),
                effort: newest?.effort
            ))
        }
        // `-rekkert-demo-buzz [everyPoint|byTeam]` turns the wrist on, which is the only way
        // to photograph the rows that come with it — simctl cannot work a picker. Out here
        // with the other standalone flags, since the settings screen needs no match behind it.
        if let index = arguments.firstIndex(of: "-rekkert-demo-buzz") {
            let named = index + 1 < arguments.count ? HapticMode(rawValue: arguments[index + 1]) : nil
            store.setHaptics(mode: named ?? .byTeam)
        }
        // `-rekkert-demo-workout-follow ask|automatic|start:ask,end:automatic`
        if let index = arguments.firstIndex(of: "-rekkert-demo-workout-follow"), index + 1 < arguments.count {
            var start = WorkoutCue(rawValue: arguments[index + 1])
            var end = start
            for part in arguments[index + 1].split(separator: ",") {
                let named = part.split(separator: ":").map(String.init)
                guard named.count == 2, let cue = WorkoutCue(rawValue: named[1]) else { continue }
                if named[0] == "start" { start = cue }
                if named[0] == "end" { end = cue }
            }
            #if os(iOS)
            workout.pretendsAvailable = true
            #endif
            store.setHaptics(workoutOnMatchStart: start ?? .off, workoutOnMatchEnd: end ?? .off)
        }
        if arguments.contains("-rekkert-demo-roster") {
            remember(players: ["Jonas", "Ada", "Kim", "Sam", "Bjørn", "Ola", "Siri", "Tor", "Håkon"])
            remember(players: ["Jonas", "Ada", "Kim"])
        }
        // `-rekkert-demo-late-tap 8` scores a point after eight seconds, which is how a live
        // update gets verified between two simulators that nothing can tap.
        if let index = arguments.firstIndex(of: "-rekkert-demo-late-tap"),
           index + 1 < arguments.count,
           let delay = Int(arguments[index + 1]) {
            Task { [store] in
                try? await Task.sleep(for: .seconds(delay))
                store.tap(team: .b)
            }
        }
        // `-rekkert-demo-late-finish 20`, `-rekkert-demo-late-next 40` and
        // `-rekkert-demo-late-answer stay 30` finish the match, start the next one and answer the
        // question on time, so the questions between matches can be looked at on simulators.
        if let index = arguments.firstIndex(of: "-rekkert-demo-late-finish"),
           index + 1 < arguments.count, let delay = Int(arguments[index + 1]) {
            Task { [store] in
                try? await Task.sleep(for: .seconds(delay))
                store.finish()
            }
        }
        if let index = arguments.firstIndex(of: "-rekkert-demo-late-next"),
           index + 1 < arguments.count, let delay = Int(arguments[index + 1]) {
            Task { [store] in
                try? await Task.sleep(for: .seconds(delay))
                store.configure(.traditional(rules: TraditionalRules(), teams: BySide(a: .home, b: .away)))
            }
        }
        #if os(iOS)
        // `-rekkert-demo-share-empty 482915` shares on a pinned code with nothing on, which the
        // match-seeding `-rekkert-share-host` below cannot.
        if let index = arguments.firstIndex(of: "-rekkert-demo-share-empty"), index + 1 < arguments.count,
           let code = SessionCode(arguments[index + 1]) {
            sharing.host(code: code)
        }
        #endif
        if let index = arguments.firstIndex(of: "-rekkert-demo-late-answer"), index + 2 < arguments.count,
           let choice = BetweenMatchesAnswer.Choice(rawValue: arguments[index + 1]),
           let delay = Int(arguments[index + 2]) {
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                #if os(watchOS)
                self?.standIn.answer(choice)
                #else
                self?.sharing.answer(choice)
                #endif
            }
        }

        guard let flag = arguments.firstIndex(of: "-rekkert-demo"), flag + 1 < arguments.count else { return }
        store.startNewSession()
        let warmup = arguments.contains("-rekkert-demo-warmup")

        switch arguments[flag + 1] {
        case "winnercourt":
            store.configure(.winnerCourt(
                rules: WinnerCourtRules(deuceRule: .goldenPoint),
                teams: BySide(
                    a: TeamInfo(name: "Us", players: ["Jonas", "Ada"]),
                    b: TeamInfo(name: "Them", players: ["Kim", "Sam"])
                )
            ), warmup: warmup)
            // Two finished rounds and a third under way.
            for _ in 0 ..< 2 { store.tap(team: .a) ; store.tap(team: .a); store.tap(team: .a); store.tap(team: .a) }
            store.tap(team: .b); store.tap(team: .b); store.tap(team: .b); store.tap(team: .b)
            store.endRound()
            for _ in 0 ..< 3 { store.tap(team: .b); store.tap(team: .b); store.tap(team: .b); store.tap(team: .b) }
            store.endRound()
            store.tap(team: .a); store.tap(team: .a); store.tap(team: .a); store.tap(team: .a)
            store.tap(team: .a); store.tap(team: .b)

        case "points":
            store.configure(.pointCount(
                rules: PointCountRules(target: 16),
                teams: BySide(
                    a: TeamInfo(name: "Blues", players: ["Jonas", "Ada"]),
                    b: TeamInfo(name: "Oranges", players: ["Kim", "Sam"])
                )
            ), warmup: warmup)

        case "traditional":
            store.configure(.traditional(
                rules: TraditionalRules(deuceRule: .starPoint, changeEnds: demoChangeEnds(arguments)),
                teams: BySide(
                    a: TeamInfo(name: "Blues", players: ["Jonas", "Ada"]),
                    b: TeamInfo(name: "Oranges", players: ["Kim", "Sam"])
                )
            ), warmup: warmup)
        case "friendly":
            // `-rekkert-demo-friendly-players 3` cuts the group down, which is how the
            // singles and the bench get onto a screenshot.
            let players = Array(
                ["Jonas", "Ola", "Kari", "Trond", "Siri"].map { Player(name: $0) }
                    .prefix(friendlyPlayerCount(arguments))
            )
            store.configure(.friendly(FriendlySession(
                // Pinned, so a screenshot draws the same partnerships every time.
                id: FriendlyID(UUID(uuidString: "00000000-0000-0000-0000-0000000000C0")!),
                name: "Thursday",
                rules: TraditionalRules(
                    setsToWin: 1,
                    deuceRule: .goldenPoint,
                    changeEnds: demoChangeEnds(arguments)
                ),
                players: players,
                pairingRules: friendlyApart(arguments, of: players)
            )), warmup: warmup)
            store.nextRound()
            // `-rekkert-demo-friendly-rounds 3` plays three of them out, which is the only
            // way to photograph the summary and the history screens.
            if let index = arguments.firstIndex(of: "-rekkert-demo-friendly-rounds"),
               index + 1 < arguments.count, let rounds = Int(arguments[index + 1]) {
                for round in 0 ..< rounds {
                    // Drawn between rounds rather than after the last, so it finishes on the
                    // screen offering the next partnership rather than on a blank board.
                    if round > 0 { store.nextRound() }
                    // Alternating every third game, so a round has a shape to it rather
                    // than being a whitewash.
                    for game in 0 ..< 9 {
                        let winner: TeamSide = game.isMultiple(of: 3) ? .b : .a
                        for _ in 0 ..< 4 { store.tap(round: round, court: 0, team: winner) }
                    }
                }
            }

        case "ladder":
            // `-rekkert-demo-minutes 1` makes a round short enough to watch run out, and
            // `-rekkert-demo-split` splits the pairs after every round.
            let courts = max(2, demoCourtCount(arguments))
            store.configure(.tournament(Tournament(
                id: TournamentID(UUID(uuidString: "00000000-0000-0000-0000-0000000000D0")!),
                name: "Thursday",
                format: .winnerCourt,
                players: Self.demoNames.prefix(courts * 4).map { Player(name: $0) },
                config: TournamentConfig(courtCount: courts, ladder: LadderRules(
                    roundMinutes: demoMinutes(arguments),
                    partners: arguments.contains("-rekkert-demo-split") ? .split : .fixed,
                    start: .asListed
                ))
            )), warmup: warmup)
            store.nextRound()
            // One round played and whistled, so the second has people moved up and down.
            for court in 0 ..< courts {
                let winner: TeamSide = court.isMultiple(of: 2) ? .b : .a
                for game in 0 ..< 5 {
                    for _ in 0 ..< 4 { store.tap(round: 0, court: court, team: game < 3 ? winner : winner.other) }
                }
            }
            store.endRound()
            store.nextRound()
            for _ in 0 ..< 6 { store.tap(round: 1, court: 0, team: .a) }

        case let format:
            // `-rekkert-demo-courts 8` fills eight courts, which is how the TV's grid gets
            // photographed at its fullest.
            let courts = demoCourtCount(arguments)
            store.configure(.tournament(Tournament(
                name: "Thursday",
                format: format == "mexicano" ? .mexicano : .americano,
                // `-rekkert-demo-sit-outs` brings one more, so somebody has to sit out.
                players: (Array(Self.demoNames.prefix(courts * 4))
                    + (arguments.contains("-rekkert-demo-sit-outs") ? ["Per"] : []))
                    .map { Player(name: $0) },
                config: TournamentConfig(
                    pointRules: PointCountRules(target: 16),
                    courtCount: courts,
                    length: demoLength(arguments)
                )
            )), warmup: warmup)
            store.nextRound()
        }

        if let points = arguments.firstIndex(of: "-rekkert-demo-points"),
           points + 1 < arguments.count, let count = Int(arguments[points + 1]) {
            for index in 0 ..< count {
                store.tap(court: 0, team: index.isMultiple(of: 3) ? .b : .a)
            }
        }
        if arguments.contains("-rekkert-demo-rounds") {
            for round in 0 ..< 2 {
                store.setScore(round: round, court: 0, points: BySide(a: 9, b: 7))
                store.setScore(round: round, court: 1, points: BySide(a: 11, b: 5))
                store.setRoundConfirmed(round, true)
                store.nextRound()
            }
        }
        // Plays the round in play out without drawing the next, which is where a planned
        // last round asks whether to finish.
        if arguments.contains("-rekkert-demo-score-round"),
           case .tournament(let tournament)? = store.state, let round = tournament.currentRound {
            for match in round.matches {
                store.setScore(round: round.index, court: match.courtIndex, points: BySide(a: 9, b: 7))
            }
        }
        if arguments.contains("-rekkert-demo-swap-colours") {
            store.toggleTeamColors()
        }
        #if os(watchOS)
        if let me = WatchDemoLaunch.me, let state = store.state {
            switch me {
            case "a": store.setMe(.side(.a, name: nil))
            case "b": store.setMe(.side(.b, name: nil))
            default: store.setMe(MeRoster.choice(named: me, in: state))
            }
        }
        #endif
        if arguments.contains("-rekkert-demo-swap-player") {
            store.swapServingPlayer()
        }
        #if os(iOS)
        // `-rekkert-share-host 482915` starts sharing on a pinned code, so two simulators can
        // be pointed at each other from a script.
        if let index = arguments.firstIndex(of: "-rekkert-share-access"),
           index + 1 < arguments.count,
           let access = ShareAccess(rawValue: arguments[index + 1]) {
            store.setDefaultAccess(access)
        }
        if let index = arguments.firstIndex(of: "-rekkert-share-host"),
           index + 1 < arguments.count,
           let code = SessionCode(arguments[index + 1]) {
            sharing.host(code: code)
            if arguments.contains("-rekkert-demo-share-sheet") { showingShareCode = true }
        }
        if arguments.contains("-rekkert-demo-blackout") {
            fullscreen.isBlackout = true
        }
        #endif
        if arguments.contains("-rekkert-demo-finished") {
            store.finish()
        }
        if arguments.contains("-rekkert-demo-undo-draw") {
            store.undoLast()
        }
        if arguments.contains("-rekkert-demo-deuce") {
            // Five exchanges reaches the third 40-40, which is where star point decides.
            for _ in 0 ..< 5 {
                store.tap(court: 0, team: .a)
                store.tap(court: 0, team: .b)
            }
        }
        // `-rekkert-demo-live 80` plays the tournament out by itself, a point every 80 ms and the
        // next round drawn once one is played out, so `scripts/board-at-rest.sh` can catch the
        // board in the middle of a change.
        if let index = arguments.firstIndex(of: "-rekkert-demo-live"),
           index + 1 < arguments.count, let pace = Int(arguments[index + 1]) {
            Task { [store] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(max(pace, 20)))
                    guard case .tournament(let tournament)? = store.state,
                          let round = tournament.currentRound else { continue }
                    let open = round.matches.filter { !tournament.status(of: $0, in: round).isFinished }
                    if let match = open.randomElement() {
                        store.tap(round: round.index, court: match.courtIndex, team: Bool.random() ? .a : .b)
                    } else {
                        store.setRoundConfirmed(round.index, true)
                        store.nextRound()
                    }
                }
            }
        }
    }
    #endif

    #if DEBUG
    /// `-rekkert-demo-swap-sides [oddGames|everySet]` starts the match with a changeover rule
    /// on, so the board turning over can be photographed by a script that cannot tap anything.
    private func demoChangeEnds(_ arguments: [String]) -> ChangeEndsRule {
        guard let index = arguments.firstIndex(of: "-rekkert-demo-swap-sides") else { return .off }
        guard index + 1 < arguments.count else { return .oddGames }
        return ChangeEndsRule(rawValue: arguments[index + 1]) ?? .oddGames
    }

    private static let demoNames = [
        "Jonas", "Ada", "Kim", "Sam", "No", "Ola", "Siri", "Tor",
        "Kari", "Trond", "Bjørn", "Håkon", "Ingrid", "Marius", "Silje", "Eirik",
        "Nora", "Emil", "Thea", "Henrik", "Maja", "Sander", "Ida", "Magnus",
        "Emma", "Jakob", "Sofie", "Lars", "Hedda", "Aksel", "Tuva", "Filip",
    ]

    private func demoCourtCount(_ arguments: [String]) -> Int {
        guard let index = arguments.firstIndex(of: "-rekkert-demo-courts"),
              index + 1 < arguments.count,
              let count = Int(arguments[index + 1]) else { return 2 }
        return min(max(count, 1), 8)
    }

    /// `-rekkert-demo-length 3` plans three rounds, `-rekkert-demo-length full` a full rotation.
    private func demoLength(_ arguments: [String]) -> TournamentLength? {
        guard let index = arguments.firstIndex(of: "-rekkert-demo-length"),
              index + 1 < arguments.count else { return nil }
        let value = arguments[index + 1]
        if value == "full" { return .fullRotation }
        return Int(value).map { .rounds(max(1, $0)) }
    }

    private func demoMinutes(_ arguments: [String]) -> Int {
        guard let index = arguments.firstIndex(of: "-rekkert-demo-minutes"),
              index + 1 < arguments.count,
              let minutes = Int(arguments[index + 1]) else { return LadderRules.defaultRoundMinutes }
        return max(1, minutes)
    }

    /// `-rekkert-demo-friendly-apart` keeps the first two apart, and `-rekkert-demo-friendly-apart 3`
    /// the first three, which four players cannot keep: the way the notice gets onto a screenshot.
    private func friendlyApart(_ arguments: [String], of players: [Player]) -> [PairingRule] {
        guard let index = arguments.firstIndex(of: "-rekkert-demo-friendly-apart") else { return [] }
        let count = index + 1 < arguments.count ? Int(arguments[index + 1]) ?? 2 : 2
        guard count >= 2, count <= players.count else { return [] }
        return [PairingRule(kind: .apart, players: players.prefix(count).map(\.id))]
    }

    private func friendlyPlayerCount(_ arguments: [String]) -> Int {
        guard let index = arguments.firstIndex(of: "-rekkert-demo-friendly-players"),
              index + 1 < arguments.count,
              let count = Int(arguments[index + 1]) else { return 5 }
        return min(max(count, 2), 5)
    }
    #endif

    func becameActive() {
        // Sharing does not survive being put down: the system takes the listener away with
        // the app, so coming back to the front is when it has to be stood up again.
        sharing.resume()
        Task { [store] in await store.synchronise() }
        #if os(watchOS)
        workout.recover()
        // A start sent from the phone reaches the watch in the background, where Health
        // cannot prompt, so the question is put while the app is in front.
        if store.haptics.workoutOnMatchStart != .off { workout.prepare() }
        workout.writeWaitingRatings()
        #endif
        follower.tick()
        #if !os(watchOS)
        // Coming back to the front is when somebody has just been off downloading a voice.
        announcer.refreshVoices()
        liveScore.reconcile()
        #endif
    }

    /// Everyone who has played before, for name suggestions.
    private(set) var roster = PlayerRoster()

    func remember(players names: [String]) {
        var updated = roster
        updated.remember(names)
        roster = updated
        try? sessionStore?.save(updated)
    }

    func forgetPlayer(_ name: String) {
        var updated = roster
        updated.forget(name)
        roster = updated
        try? sessionStore?.save(updated)
    }

    /// The shelves live on disk, where `@Observable` has nothing to watch. Reading this in
    /// the getters and bumping it on every change is what redraws a list once a record has
    /// been edited or deleted.
    private(set) var revision = 0

    var history: [HistoryRecord] {
        _ = revision
        return (try? sessionStore?.history()) ?? []
    }

    var workouts: [WorkoutRecord] {
        _ = revision
        return (try? sessionStore?.workouts()) ?? []
    }

    /// One record, read on its own rather than off the back of the whole shelf — a screen
    /// showing a single match asks on every redraw.
    func record(_ id: UUID) -> HistoryRecord? {
        _ = revision
        return sessionStore?.historyRecord(id)
    }

    func workoutRecord(_ id: UUID) -> WorkoutRecord? {
        _ = revision
        return sessionStore?.workout(id)
    }

    func timeline(_ id: UUID) -> MatchTimeline? {
        _ = revision
        return sessionStore?.timeline(id)
    }

    func series(_ workoutID: UUID) -> WorkoutSeries? {
        _ = revision
        return sessionStore?.series(workoutID)
    }

    /// How the heart went while a match was played, from whichever workout was running then,
    /// and the zones that workout was scored against.
    func series(covering record: HistoryRecord) -> (series: WorkoutSeries, zones: HeartRateZones?)? {
        workouts.lazy.filter { $0.covers(record) }.compactMap { workout in
            self.series(workout.id).map { ($0, workout.heartRateZones) }
        }.first
    }

    /// Asked on every redraw of the start screen purely to decide whether a row is there, so
    /// it lists the directory rather than decoding everything in it.
    var hasWorkouts: Bool {
        _ = revision
        return sessionStore?.hasWorkouts() ?? false
    }

    #if !os(watchOS)
    /// Filed here as well as sent, because the store only files what reaches it from the
    /// watch. The watch is the one that puts it in Health.
    func rateWorkout(_ id: UUID, effort: Int) {
        if var record = sessionStore?.workout(id) {
            record.effort = effort
            try? sessionStore?.archive(record)
            revision += 1
        }
        workout.rate(effort, for: id)
    }
    #endif

    func deleteWorkout(_ id: UUID) {
        try? sessionStore?.deleteWorkout(id)
        revision += 1
    }

    /// The matches scored while a workout was running, worked out from the clock. A match
    /// that spanned two workouts appears under both, which is the answer rather than a bug.
    func matches(during workout: WorkoutRecord) -> [HistoryRecord] {
        history.filter(workout.covers)
    }

    /// Ends the session everywhere. The store archives it if it is worth keeping and
    /// clears both devices, so there is a single path rather than one per device.
    func finishSession() {
        store.finish()
    }

    /// Calls the session off without keeping a record of how far it got.
    func discard() {
        store.discardSession()
    }

    func deleteHistory(_ id: UUID) {
        try? sessionStore?.deleteHistory(id)
        revision += 1
    }

    /// Files an edited record back over the original. Archiving is keyed on the record's id,
    /// so this replaces rather than adds.
    func update(_ record: HistoryRecord) {
        try? sessionStore?.archive(record)
        revision += 1
    }

    /// Picks a filed session back up, and remembers which record it came from so its rounds
    /// count once and anybody told apart in it stays told apart.
    func resume(_ record: HistoryRecord) {
        guard record.state.canResume else { return }
        store.resume(record.state, from: record.id)
        let resumed = store.log.sessionID
        changeLinks { $0.resume(resumed, from: record.id) }
    }

    // MARK: - Players

    private(set) var playerLinks = PlayerLinks()
    private(set) var playerStats: PlayerStats?
    /// Whatever the period: merging and separating are about who somebody is, not about when.
    private(set) var allPlayerStats: PlayerStats?
    @ObservationIgnored private var playerStatsKey: StatsKey?

    var statsPeriod: StatsPeriod = AppModel.savedStatsPeriod {
        didSet {
            guard statsPeriod != oldValue else { return }
            UserDefaults.standard.set(try? JSONCoding.encoder.encode(statsPeriod), forKey: Self.statsPeriodKey)
            Task { await refreshPlayerStats() }
        }
    }

    private static let statsPeriodKey = "playerStatsPeriod"

    private static var savedStatsPeriod: StatsPeriod {
        guard let data = UserDefaults.standard.data(forKey: statsPeriodKey),
              let period = try? JSONCoding.decoder.decode(StatsPeriod.self, from: data)
        else { return .allTime }
        return period
    }

    /// The day is in it so that "Last 7 days" moves on overnight.
    private struct StatsKey: Equatable {
        var revision: Int
        var period: StatsPeriod
        var day: Date
    }

    private var statsKey: StatsKey {
        StatsKey(revision: revision, period: statsPeriod, day: Calendar.current.startOfDay(for: Date()))
    }

    func refreshPlayerStats(onlyIfStale: Bool = false) async {
        guard let sessionStore else { return }
        let key = statsKey
        if onlyIfStale, playerStats != nil, playerStatsKey == key { return }
        let stats = await Self.playerStats(from: sessionStore, links: playerLinks, during: key.period.interval())
        guard key == statsKey else { return }
        allPlayerStats = stats.all
        playerStats = stats.within
        playerStatsKey = key
    }

    @concurrent
    private nonisolated static func playerStats(
        from store: SessionStore, links: PlayerLinks, during period: DateInterval?
    ) async -> (all: PlayerStats, within: PlayerStats) {
        let history = (try? store.history()) ?? []
        let all = PlayerStats.make(from: history, links: links)
        return (all, period == nil ? all : PlayerStats.make(from: history, links: links, during: period))
    }

    @discardableResult
    func merge(_ person: PersonID, into target: PersonID) -> PersonID {
        var kept = target
        changeLinks { kept = $0.merge(person, into: target) }
        return kept
    }

    func unmerge(_ person: PersonID) {
        changeLinks { $0.unmerge(person) }
    }

    @discardableResult
    func separate(_ appearances: [Appearance], note: String) -> PersonID {
        var person = PersonID.separate(UUID())
        changeLinks { person = $0.separate(appearances, note: note) }
        return person
    }

    func move(_ appearances: [Appearance], to person: PersonID) {
        changeLinks { $0.move(appearances, to: person) }
    }

    func setNote(_ note: String, for person: PersonID) {
        changeLinks { $0.setNote(note, for: person) }
    }

    private func changeLinks(_ change: (inout PlayerLinks) -> Void) {
        var updated = playerLinks
        change(&updated)
        guard updated != playerLinks else { return }
        playerLinks = updated
        try? sessionStore?.save(updated)
        revision += 1
        Task { await refreshPlayerStats() }
    }
}

extension AppModel {
    /// The notification that brings a guest's watch round, posted by the phone and acted on by the watch.
    static let followMatchCategory = "rekkert.followMatch"
}

/// The demo's scores, seeded so a screenshot comes out the same every time. Only this device
/// ever sees them, so the stdlib's draws are fine here.
private struct DemoGenerator: RandomNumberGenerator {
    private var seeded: SeededGenerator

    init(seed: UInt64) {
        seeded = SeededGenerator(seed: seed)
    }

    mutating func next() -> UInt64 {
        seeded.next()
    }
}

#if os(iOS)
extension AppModel {
    /// What the host's watch shows (D-14), always with the picture of the code: a few hundred
    /// bytes, and a watch whose app was ended has lost the last one. News is queued too, for a
    /// watch whose app is not running to find when it is.
    func tellTheWatch(_ status: HostingStatus, isNews: Bool) {
        var status = status
        status.qr = status.joinLink.flatMap(JoinQRImage.png)
        guard isNews else {
            Task { await store.send(.hostingStatus(status)) }
            return
        }
        Task { await store.sendDurably(.hostingStatus(status)) }
    }

    /// A phone cannot wake its watch, and a watch app that is not running hears of the match only
    /// when somebody opens it. A notification is what reaches the wrist with the phone in a bag
    /// (FR-027, D-13); a watch already in reach needs none.
    func beckonTheWatch() {
        guard WCSession.isSupported(), WCSession.default.isPaired, WCSession.default.isWatchAppInstalled,
              !store.isPairReachable else { return }
        let session = store.log.sessionID
        Task {
            guard await RoundAlarmFollower.askToNotify() else {
                watchFollowsWhenOpened = true
                return
            }
            let content = UNMutableNotificationContent()
            content.title = store.hostName.map { "You're on \($0)'s match" } ?? "You're on a shared match"
            content.body = "Tap to follow on your watch."
            content.categoryIdentifier = Self.followMatchCategory
            let id = "follow-\(session.uuidString)"
            try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
            recorder.note(.notificationPosted, in: session)
            await withdraw(id, onceTheWatchIsOn: session)
        }
    }

    /// Only for somebody looking at neither device (FR-027): one in front shows the alert itself.
    func announceTheNextMatch(_ session: UUID) {
        guard BetweenMatches.wantsNotification(
            appIsActive: UIApplication.shared.applicationState == .active,
            watchReachable: store.isPairReachable
        ) else { return }
        let host = store.betweenMatches.newMatch?.hostName
        Task {
            guard await RoundAlarmFollower.askToNotify() else { return }
            let content = UNMutableNotificationContent()
            content.title = host.map { "\($0) started a new match" } ?? "The host started a new match"
            content.body = "Tap to open it."
            content.categoryIdentifier = Self.followMatchCategory
            let id = "next-\(session.uuidString)"
            try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
            recorder.note(.notificationPosted, in: session)
            while store.betweenMatches.newMatch?.session == session {
                try? await Task.sleep(for: .seconds(2))
            }
            let center = UNUserNotificationCenter.current()
            center.removeDeliveredNotifications(withIdentifiers: [id])
            center.removePendingNotificationRequests(withIdentifiers: [id])
        }
    }

    /// Gone once the watch can be reached, which is the watch on the match: it is handed it as
    /// soon as it is.
    private func withdraw(_ id: String, onceTheWatchIsOn session: UUID) async {
        while !store.isPairReachable, store.log.sessionID == session {
            try? await Task.sleep(for: .seconds(2))
        }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [id])
    }
}
#endif
