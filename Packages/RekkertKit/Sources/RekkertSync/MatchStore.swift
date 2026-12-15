import CryptoKit
import Foundation
import Observation
import RekkertCore

@Observable
public final class MatchStore {
    public private(set) var log: MatchLog
    public private(set) var state: SessionState?
    public private(set) var isReachable = false
    public private(set) var isPairReachable = false
    /// Set when a peer's session replaced ours and the discarded one had real scores in
    /// it. It was archived to history first; this just lets the UI say so.
    public private(set) var replacedSessionTitle: String?
    /// The session that just ended, so the app can show how it went instead of dropping
    /// straight back to the start. Local to this device and deliberately not persisted — it
    /// is a curtain call, not state worth resuming.
    public private(set) var lastResult: SessionState?
    /// The session as it stood one event before it ended, when that event can be taken
    /// back. The escape hatch for a misclick that happened to win the match: by the time
    /// the result is on screen the log has been filed away, so the way back has to be
    /// worked out while it is still in hand.
    public private(set) var resultRewind: RewindableResult?
    /// Which end of a shared session this device is on.
    public private(set) var role: SessionRole
    /// Saved configurations. Edited on the phone, readable on both.
    public private(set) var presets = PresetLibrary()
    /// How the phone draws its scoreboard. Shared so the watch can flip it from the wrist;
    /// only the phone acts on it.
    public private(set) var display = DisplayPreferences()
    /// When the watch buzzes for a point. Shared so either device can set it; only the watch
    /// acts on it, having the only wrist between them.
    public private(set) var haptics = HapticPreferences()
    /// Which look the phone draws, followed by its own watch. Only the phone chooses it.
    public private(set) var appearance = AppearancePreference()
    public private(set) var accessTable: ShareAccessTable?
    public private(set) var guests: [GuestCard]
    public private(set) var identity: String?
    public private(set) var defaultAccess: ShareAccess
    public private(set) var betweenMatches: BetweenMatches
    @ObservationIgnored public var participantCount: (() -> Int)?
    /// One point, just played, on a board that just moved. Everything that is not that is
    /// filtered out here rather than left to the listener — see `announce(_:before:after:)`.
    @ObservationIgnored public var onPoint: ((ScoredPoint) -> Void)?
    /// What a phone and its own watch say to each other about a workout. `MatchStore` only
    /// carries these — the workout is none of its business — but this is the channel that
    /// already exists between exactly those two devices, and no other.
    @ObservationIgnored public var onWorkout: ((WorkoutSignal) -> Void)?
    /// Joining somebody's match, asked for from the wrist. Same two devices as the workout,
    /// and the same shape: the watch hands the code to the phone and is told how it went — and
    /// is told the code of a match the phone is on, to reach the host itself when the phone
    /// cannot.
    @ObservationIgnored public var onSharing: ((SharingSignal) -> Void)?
    /// This device is off a match that belongs to somebody else — its watch stepped off and
    /// took it along, or something of its own was started on top. Whatever is holding a link to
    /// the host open has to let go of it. Fired as the session is dropped: after, when something
    /// of this device's own is started, and before, when its watch stepped off, so nothing said
    /// on the way off reaches the host.
    @ObservationIgnored public var onLeft: (() -> Void)?
    @ObservationIgnored public var onMatch: ((MatchMoment) -> Void)?
    /// So a farewell landing on an empty board ends nothing.
    @ObservationIgnored private var sessionInPlay: UUID?
    /// The last thing this device said about its own workout, so a reconnect can say it
    /// again. The whole signal rather than the moment it started: a held clock carries the
    /// reading it stopped at, and repeating that later is still the truth. Live state,
    /// deliberately not persisted: a "running" restored from disk would be a lie the moment
    /// either app is relaunched.
    @ObservationIgnored private var announcedWorkout: WorkoutSignal?
    @ObservationIgnored private var announcedStandby: SharingSignal?
    @ObservationIgnored private var announcedHosting: SharingSignal?

    private var outbox: Outbox
    /// This install's own id. Public because an event carries its author's, and telling the
    /// two apart is the whole of "did somebody else score that".
    public let device: DeviceID
    /// The other half of this pair — a phone's own watch, or a watch's own phone — learnt from
    /// its hello and kept across launches. The first packets after a cold start come off the
    /// pair's persisted channels, before any hello, and "is this the pair's own match" has to be
    /// answered on them. A stale id matches events nobody is making, and the next hello replaces it.
    @ObservationIgnored private var pairedDevice: DeviceID?
    /// This device's own watch or phone, as its hellos named it.
    public var pairDevice: DeviceID? { pairedDevice }

    /// Whether that point was put in by one of these two devices rather than by somebody else.
    /// A phone propped at the net post is still you, so a point tapped on it is not news to
    /// the wrist in the way a partner's tap is.
    public func isOurs(_ author: DeviceID) -> Bool {
        author == device || author == pairedDevice
    }
    private let transport: any PeerTransport
    private let store: SessionStore?
    private var lastSnapshotPublished = Date.distantPast
    private var isFlushing = false
    private var isSynchronising = false
    private var synchroniseAgain = false
    private var retryPatience = 1
    private static let maximumRetryPatience = 8
    private var snapshotPending = false
    /// With the session: event ids start again at one in every match, so the first events of the
    /// next one would otherwise read as the batch already queued.
    private var queued = QueueLedger()
    private var retired: [UUID]
    /// The retired sessions that were called off rather than kept. The retirement notice
    /// carries it, so a counterpart that missed the ending does not file a match nobody wanted.
    private var discarded: [UUID]
    /// What the counterpart on the paired channel says it is. A guest's watch must not offer
    /// to end a match that belongs to whoever started it.
    private var pairedRole: SessionRole
    /// The session this device was last a guest on, kept past the watch dropping its role.
    private var guestOf: UUID?
    /// A step down to solo that the pair may not have heard, since a reconnect otherwise keeps
    /// quiet about solo.
    private var roleIsUnsaid = false
    /// Waiting to be handed somebody else's session. Readable so the screen that asked can
    /// step aside when it has been, which the role alone does not say for a guest walking
    /// back in.
    public private(set) var isJoining = false
    /// A join this end called off while it held nothing. Whatever a link brings from that join
    /// afterwards is left over, not a match being handed on. Forgotten by the next join, a match
    /// of its own, or one its pair hands it.
    private var joinCalledOff = false
    private var joinRefuses: UUID?
    /// Asked for on the wrist and only carried out here, so it began on the watch.
    private var joiningForThePair = false
    /// The logs the last few sessions ended on, by session id. The outbox is cleared with
    /// the session, so this is the only copy of the point that ended a match once it has
    /// been filed — and the thing to hand a counterpart that was out of reach for it.
    private var farewells: [UUID: MatchLog]
    /// Oldest ending first, which is the order they are let go of in.
    private var farewellsInOrder: [UUID]
    /// The session this device stepped off, so a peer still on it — the watch on the same
    /// wrist, or a host whose link has not been cut yet — cannot hand it straight back.
    private var leftSessionID: UUID?
    /// A session the pair is off together: one half stepped off and the other has said it
    /// followed. Refused from everybody, the pair included — a host packet still in flight, or
    /// a snapshot the pair sent before it heard, would otherwise put the match straight back —
    /// until the pair says it is a guest again. Only a phone can walk back in, and that is its
    /// watch's cue to follow.
    private var counterpartLeftSessionID: UUID?
    /// Which session the result on screen came from, so taking it back can drop the record
    /// filed for it.
    private var concludedSessionID: UUID?
    /// The session last looked at for a result taken back, so the look is taken once.
    private var checkedTakeBack: UUID?
    private let keepsHistory: Bool
    private let sendTimeout: Duration
    private let retryInterval: Duration
    private let snapshotInterval: TimeInterval
    /// Who is on this host's match, kept for as long as it is shared.
    public private(set) var participants = Participants()
    @ObservationIgnored private var linkOwners: [LinkID: DeviceID] = [:]
    @ObservationIgnored private var refusedLinks: Set<LinkID> = []
    @ObservationIgnored private var departedLinks: Set<LinkID> = []
    @ObservationIgnored private var isSayingGoodbye = false
    /// What the phone on each link holds of `heldSession`, from its hellos and its answers, so it
    /// is sent what it lacks and nothing more. Forgotten with the link.
    @ObservationIgnored private var heldOnLink: [LinkID: VersionVector] = [:]
    /// What the pair last said it holds of `heldSession`.
    @ObservationIgnored private var heldBesideLinks: VersionVector?
    @ObservationIgnored private var heldSession: UUID?
    /// On their way down each link and not answered yet, so a retry does not send them again.
    @ObservationIgnored private var delivering: [LinkID: Set<EventID>] = [:]
    /// A watch on somebody else's match by a link of its own. It says it is its phone's before
    /// anything else on a link, so the host counts the two as one guest and never turns it away
    /// as one too many.
    @ObservationIgnored public var standsInForThePair = false {
        didSet { if standsInForThePair, !oldValue { Task { await introduceAsThePairs() } } }
    }
    @ObservationIgnored let now: @Sendable () -> Date
    /// The host this was joining turned it away.
    @ObservationIgnored public var onRefused: ((SharingFailure) -> Void)?
    /// The host of the match on screen stopped sharing it, and said so. Called before this end
    /// lets go of it, as `onLeft` is.
    @ObservationIgnored public var onStoppedByHost: ((SharingStopReason?) -> Void)?
    /// The sharing record, told what happens to each link as it happens.
    @ObservationIgnored public var recorder: (any LinkRecording)?
    /// This device's battery level as the app reads it, for the record (spec 005, D-12).
    @ObservationIgnored public var batteryLevel: (() -> Double?)?
    /// What this device is running as the app reads it, for the record.
    @ObservationIgnored public var deviceNote: (() -> DeviceNote?)?
    /// The device on the far end of each link, as its first hello named it.
    @ObservationIgnored private var farEnds: [LinkID: DeviceID] = [:]
    /// This device's own events that came back to it over a link.
    @ObservationIgnored private(set) var echoesHeard = 0
    /// Tests only: how many times this device was asked the time.
    @ObservationIgnored private(set) var clockQuestionsHeard = 0
    @ObservationIgnored private(set) var synchroniseRounds = 0
    /// Tests only: how many times the host asked a guest it had not heard from.
    @ObservationIgnored private(set) var quietGuestsAsked = 0
    @ObservationIgnored private var quietGuestAskedAt: [DeviceID: Date] = [:]
    /// Who first had each point on the shared link, for one tapped on a watch following its phone,
    /// and when this phone had each point it passes on to its watch (spec 005, FR-010, FR-010a).
    @ObservationIgnored private var linkStamps: [EventID: Had] = [:]
    @ObservationIgnored private var hadAt: [EventID: Date] = [:]
    @ObservationIgnored private var stampedSession: UUID?
    /// Bounds on other devices' clocks, for timing points from the tap (spec 005, D-2).
    @ObservationIgnored private var clocks = ClockBook()
    /// After this device's clock jumped, what others still know of it is stale for a while.
    @ObservationIgnored private var clockChangedAt: Date?
    @ObservationIgnored private var linkRadios: [LinkID: LinkRadio] = [:]
    /// Devices whose hellos carry no protocol: 1.1 and older, which send no clock either.
    @ObservationIgnored private var olderDevices: Set<DeviceID> = []
    /// Devices whose hellos carry one, and so can be asked the time.
    @ObservationIgnored private var currentDevices: Set<DeviceID> = []
    /// Tests only: say nothing of clocks or protocol, as 1.1 does.
    @ObservationIgnored var actsAsOlderBuild = false
    /// Tests only: turn every guest away as needing an update, as a later breaking release will.
    @ObservationIgnored var refusesAsNeedingUpdate = false
    /// Tests only: speak an older protocol, as 1.2 does with 2.
    @ObservationIgnored var speaksProtocol: Int?
    @ObservationIgnored private var peerProtocols: [DeviceID: Int] = [:]
    private var ownProtocol: Int? { actsAsOlderBuild ? nil : (speaksProtocol ?? Wire.sharingProtocol) }
    /// Whether any link to the match was up, and the pair, when reachability last changed.
    @ObservationIgnored private var lastPresence: (onLinks: Bool, pair: Bool)?
    /// The host this device last heard from on a link, for a guest's record.
    @ObservationIgnored public private(set) var hostDevice: DeviceID?
    /// How many guests the host that last turned this device away takes, when it said.
    public private(set) var noRoomLimit: Int?
    /// The shared match this device's own phone last said it is a guest on.
    public private(set) var pairsSharedMatch: UUID?
    @ObservationIgnored private var recordedPairReachable: Bool?
    @ObservationIgnored private var recordedOutOfReach: Set<DeviceID> = []
    @ObservationIgnored private var heardStates: [ParticipantSummary] = []
    /// A guest arrived, went out of reach, or came back: what the host's watch shows changed.
    @ObservationIgnored public var onParticipantsChanged: (() -> Void)?
    /// A guest heard who the host says they are.
    @ObservationIgnored public var onHostNameChanged: (() -> Void)?
    @ObservationIgnored private let participantTick: Duration
    @ObservationIgnored private let clockTick: Duration
    @ObservationIgnored public let guestLimit: Int
    @ObservationIgnored private let sleep: @Sendable (Duration) async -> Void

    public init(
        device: DeviceID,
        transport: any PeerTransport,
        store: SessionStore? = nil,
        session: ActiveSession? = nil,
        snapshotInterval: TimeInterval = 1,
        sendTimeout: Duration = .seconds(6),
        retryInterval: Duration = .seconds(4),
        keepsHistory: Bool = true,
        now: @escaping @Sendable () -> Date = { Date() },
        participantTick: Duration = .seconds(1),
        clockTick: Duration = .seconds(30),
        guestLimit: Int = Participants.limit,
        sleep: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.participantTick = participantTick
        self.clockTick = clockTick
        self.guestLimit = guestLimit
        self.sleep = sleep
        self.sendTimeout = sendTimeout
        self.retryInterval = retryInterval
        self.keepsHistory = keepsHistory
        self.now = now
        self.retired = session?.retired ?? []
        self.discarded = session?.discarded ?? []
        self.role = session?.role ?? .solo
        self.pairedRole = session?.pairedRole ?? .solo
        self.guestOf = session?.guestOf
        self.leftSessionID = session?.leftSessionID
        self.counterpartLeftSessionID = session?.counterpartLeftSessionID
        self.pairedDevice = session?.pairedDevice
        if let paired = session?.pairedDevice, let heard = session?.pairedProtocol { peerProtocols[paired] = heard }
        self.accessTable = session?.access
        self.guests = session?.guests ?? []
        self.identity = session?.identity
        self.betweenMatches = session?.betweenMatches ?? BetweenMatches()
        self.defaultAccess = store?.loadShareAccess() ?? .full
        self.device = device
        self.transport = transport
        self.store = store
        self.snapshotInterval = snapshotInterval
        self.log = session?.log ?? MatchLog()
        self.outbox = session?.outbox ?? Outbox()
        let saved = store?.farewells() ?? []
        self.farewells = Dictionary(saved.map { ($0.sessionID, $0) }, uniquingKeysWith: { first, _ in first })
        self.farewellsInOrder = saved.reversed().map(\.sessionID)
        self.presets = store?.loadPresets() ?? PresetLibrary()
        self.display = store?.loadDisplay() ?? DisplayPreferences()
        self.haptics = store?.loadHaptics() ?? HapticPreferences()
        self.appearance = store?.loadAppearance() ?? AppearancePreference()
        self.state = SessionReducer.state(of: self.log)
        self.sessionInPlay = state == nil ? nil : log.sessionID
        updatePairHold()
    }

    // MARK: - Local mutations

    public func configure(_ setup: SessionSetup, warmup: Bool = false) {
        joinCalledOff = false
        // Something of this device's own, started on nothing. A guest between two of the host's
        // matches, or one still waiting on a join, is stepping off — as starting a preset is.
        if log.isEmpty, role == .guest || isJoining { startNewSession() }
        resetDisplayForNewMatch()
        betweenMatches.matchBegan()
        record(.configure(setup, at: Date(), warmup: warmup ? true : nil))
        announceBegan()
    }

    public func endWarmup() {
        guard canRunRounds, state?.warmingUpSince != nil else { return }
        record(.endWarmup(at: Date()))
    }
    public func tap(round: Int = 0, court: Int = 0, team: TeamSide) {
        guard canScore else { return }
        record(.point(round: round, court: court, team: team, lineup: picksSeen(in: round)))
    }

    private func picksSeen(in round: Int) -> Int? {
        guard case .friendly(let session)? = state, let picks = session.round(at: round)?.picks, picks > 0 else { return nil }
        return picks
    }

    public func setScore(round: Int = 0, court: Int, points: BySide<Int>) {
        guard canScore else { return }
        record(.setScore(round: round, court: court, points: points))
    }

    public func chooseServeSide(_ side: ServeCourt, round: Int? = nil, court: Int? = nil) {
        guard canScore else { return }
        record(.chooseServeSide(side, round: round, court: court))
    }

    /// Hands service to the other team, each side keeping its own first server. Sending the
    /// resulting order rather than "swap" means two devices correcting it together agree.
    public func swapServingTeam(round: Int = 0, court: Int = 0) {
        guard canScore, let order = state?.serveOrder(round: round, court: court) else { return }
        record(.setServeOrder(round: round, court: court, order: order.swappingTeams()))
    }

    /// The other partner on the serving side takes the serve — and, since partners never
    /// serve back to back, every later turn of that side's.
    public func swapServingPlayer(round: Int = 0, court: Int = 0) {
        guard canScore, let order = state?.serveOrder(round: round, court: court),
              let serving = state?.serve(round: round, court: court)?.slot.team else { return }
        record(.setServeOrder(round: round, court: court, order: order.swappingPlayers(of: serving)))
    }

    /// Recorded rather than sent through `configure`, which would reset the board's flip.
    public func setChangeEnds(_ rule: ChangeEndsRule) {
        guard canRunRounds, let current = state?.changeEnds, current != rule else { return }
        switch state {
        case .traditional(var session):
            session.rules.changeEnds = rule
            record(.configure(.traditional(rules: session.rules, teams: session.teams)))
        case .friendly(var session):
            session.rules.changeEnds = rule
            record(.configure(.friendly(session.leavingPairingRulesUnstated())))
        case .tournament, .winnerCourt, .pointCount, .none:
            break
        }
    }

    public func setRoundConfirmed(_ round: Int, _ isConfirmed: Bool = true) {
        guard canRunRounds else { return }
        record(.setRoundConfirmed(round: round, isConfirmed: isConfirmed))
    }

    public func setRoundCancelled(_ round: Int, _ isCancelled: Bool = true) {
        guard canRunRounds else { return }
        record(.setRoundCancelled(round: round, isCancelled: isCancelled))
    }
    /// Draws the next round. Addressed to the round on screen now, so two devices tapping
    /// at once still produce one round.
    public func nextRound() {
        guard canRunRounds else { return }
        switch state {
        // -1 when nothing has been drawn yet, so the first round is "the one after none".
        case .tournament(let tournament):
            guard !tournament.isLadder || tournament.canDrawNextRound else { return }
            let sitOuts = TournamentEngine.sitOuts(for: tournament)
            record(.nextRound(
                after: tournament.rounds.count - 1,
                at: Date(),
                sitOuts: sitOuts,
                placed: TournamentEngine.placement(of: tournament, sitOuts: sitOuts)
            ))
        case .friendly(let session):
            record(.nextRound(after: session.rounds.count - 1, at: Date(), placed: session.nextDraw().map(RoundPlacement.init)))
        case .traditional, .winnerCourt, .pointCount, .none:
            break
        }
    }

    /// Draws the tournament round in play again with these players sitting it out. Lands
    /// only while nothing has been played in it.
    public func redrawRound(sittingOut sitOuts: [PlayerID]) {
        guard canRunRounds, case .tournament(let tournament) = state, let last = tournament.rounds.indices.last else { return }
        let bench = TournamentEngine.sitOuts(for: tournament, picked: sitOuts, redrawing: true) ?? sitOuts
        record(.nextRound(
            after: last - 1,
            at: Date(),
            sitOuts: bench,
            placed: TournamentEngine.placement(of: tournament, sitOuts: bench, redrawing: true)
        ))
    }

    /// The whistle in winner court, on every court of a ladder, and calling a friendly round
    /// off where it stands.
    public func endRound() {
        guard canRunRounds else { return }
        switch state {
        case .winnerCourt(let session):
            record(.endRound(round: session.completedRounds.count, at: Date()))
        case .friendly(let session):
            record(.endRound(round: session.currentIndex, at: Date()))
        case .tournament(let tournament) where tournament.isLadder:
            record(.endRound(round: tournament.rounds.count - 1, at: Date()))
        case .traditional, .tournament, .pointCount, .none:
            break
        }
    }

    public func pauseRound() { changeRoundClock { $0.pausing(at: $1) } }

    public func resumeRound() { changeRoundClock { $0.resuming(at: $1) } }

    public func snoozeRound(minutes: Int) {
        changeRoundClock { $0.snoozing(by: TimeInterval(minutes * 60), at: $1) }
    }

    private func changeRoundClock(_ change: (RoundClock, Date) -> RoundClock) {
        guard canRunRounds, case .tournament(let tournament) = state, let round = tournament.currentRound,
              let clock = round.clock, !round.isEnded, !round.isCancelled else { return }
        let next = change(clock, Date())
        guard next != clock else { return }
        record(.setRoundClock(round: round.index, clock: next))
    }
    /// Ends the session and keeps it in history if anything was played.
    public func finish() {
        guard canEndSession else { return }
        record(.finish(archive: true))
    }

    /// Ends the session and throws it away — for calling a match off rather than recording
    /// how far it got.
    public func discardSession() {
        guard canEndSession else { return }
        record(.finish(archive: false))
    }

    /// Whether this device may end the match for everybody. A guest scores, corrects and
    /// undoes like anyone else, but the match belongs to the people who started it — and the
    /// watch has to be told, because it cannot see whose phone it is paired to.
    ///
    /// A convention rather than a boundary: with nobody holding the ring there is nothing to
    /// stop a modified client appending the event itself. These are four people on a court.
    public var canEndSession: Bool {
        role == .host || (
            role != .guest && guestOf != log.sessionID
                && (pairedRole != .guest || isThePairsOwn(log, strictly: true))
        )
    }

    /// Says that this phone's score is the score, for everybody.
    ///
    /// The merge loses nothing, which is the right default: a guest that went on scoring while
    /// the host's phone was in a pocket kept real points, and an overwrite would throw them
    /// away. But a union can still come to a number nobody in front of it recognises — usually
    /// because the same rally was scored on two phones — and then somebody has to be able to
    /// say what it actually is.
    ///
    /// A `.restore` of the state as it stands here, appended to the same session. It carries
    /// the highest Lamport stamp, so it folds last everywhere and the reducer replays straight
    /// to this number. Deliberately not a new session: retiring this one and starting another
    /// would file the match everybody is playing away to History and hand it back as somebody
    /// else's, which is the loud version of the problem it is meant to fix.
    ///
    /// A line in the sand rather than a lock. Anything scored before it is overridden; a tap
    /// made after it on a phone still out of earshot lands on top — which is why it is only
    /// worth offering while the others are there to hear it.
    public func settleScore() {
        guard canSettleScore, let state else { return }
        record(.restore(state))
    }

    /// Whose score it is to settle. The same convention as the whistle: a guest scores and
    /// corrects like anyone else, but the match belongs to whoever started it.
    public var canSettleScore: Bool {
        guard let state, !state.isFinished else { return false }
        return role == .host
    }

    /// Goes by `canEndSession` rather than the role: a watch following its guest phone is solo.
    public var access: ShareAccess {
        guard let accessTable, !canEndSession else { return .full }
        return accessTable.access(for: [device, pairedDevice])
    }

    /// Which side of a shared match this device is on: its own role on a phone, its phone's on a watch.
    public var side: SessionRole? { BetweenMatches.side(role: role, pairedRole: pairedRole, isWatch: !keepsHistory) }

    public var canScore: Bool { access.canScore && !betweenMatches.blocksScoring }
    public var canRunRounds: Bool { access.canRunRounds && !betweenMatches.blocksScoring }

    /// Records the answer and tells the other half of the pair. Stopping and leaving are
    /// `SharedSession.answer(_:)`'s and `WatchStandIn.answer(_:)`'s to carry out, after this.
    public func answer(_ choice: BetweenMatchesAnswer.Choice) {
        let notice = choice == .ok || choice == .leave ? betweenMatches.newMatch : nil
        guard let session = notice?.session ?? betweenMatches.ask?.session else { return }
        let answer = BetweenMatchesAnswer(session: session, choice: choice)
        betweenMatches.answered(answer)
        recorder?.note(notice == nil ? .endOfMatchAnswered(choice) : .newMatchAnswered(choice), in: session)
        if choice == .keepSharing { keepSharing(after: session) }
        persist()
        Task { await sendDurably(.answered(answer)) }
    }

    private func askAtTheEnd(of session: UUID) {
        let side: EndOfMatchAsk.Side
        switch BetweenMatches.side(role: role, pairedRole: pairedRole, isWatch: !keepsHistory) {
        case .host: side = .host(guestsOn: participantCount?() ?? participantStates().count)
        case .guest: side = .guest(hostName: accessTable?.hostName, hostKeepsSharing: accessTable?.keptSharingAfter == session)
        case .solo, nil: return
        }
        if betweenMatches.matchEnded(session: session, side: side, now: now()) {
            recorder?.note(.endOfMatchAsked, in: session)
        }
    }

    /// The host's next match landed on this guest: it plays on at once, so nobody falls out of
    /// step, and waits on this device for an OK.
    private func announceTheHostsNextMatch(_ session: UUID) {
        let notice = NewMatchNotice(session: session, hostName: accessTable?.hostName, arrivedAt: now())
        let open = betweenMatches.ask?.session
        if betweenMatches.hostsNextMatchArrived(notice) { recorder?.note(.endOfMatchUnanswered, in: open) }
        if betweenMatches.newMatch == notice { recorder?.note(.newMatchShown, in: session) }
        persist()
        if keepsHistory { Task { await sendDurably(.newMatch(notice)) } }
        guard let sessionInPlay, sessionInPlay == log.sessionID else { return }
        onMatch?(.nextFromHost(sessionInPlay))
    }

    /// The guest's goodbye, so the host drops it from its list rather than waiting for it to go
    /// quiet. `SharedSession` says it before cutting the links: by the time the store hears of a
    /// Leave they are cut, or about to be.
    public func sayLeaving(within patience: Duration = .seconds(2)) -> Task<Void, Never> {
        let links = transport.links
        guard role != .host, !links.isEmpty else { return Task {} }
        let card = encode(.guestCard(GuestCard(
            device: device, name: identity, pairedTo: standsInForThePair ? pairedDevice : nil, leaving: true
        )))
        isSayingGoodbye = true
        let (transport, sleep) = (transport, sleep)
        return Task { [weak self] in
            await withTaskGroup(of: Void.self) { group in
                for link in links {
                    group.addTask {
                        _ = await Self.answer(within: patience, sleep: sleep) { await transport.sendLive(card, on: link) }
                    }
                }
            }
            self?.isSayingGoodbye = false
        }
    }

    /// A host answered with nothing on, and with its word on who may do what: the code was right,
    /// and this is a guest waiting for its first match rather than a search still looking.
    private func joinedBetweenMatches(access: ShareAccessTable, from packet: InboundPacket) {
        role = .guest
        isJoining = false
        joiningForThePair = false
        joinRefuses = nil
        take(access, from: packet)
        betweenMatches.joinedBetweenMatches(now: now())
        persist()
        shareRole()
        shareAccess()
    }

    private func keepSharing(after session: UUID) {
        guard role == .host, let accessTable else { return }
        let kept = accessTable.keepingSharing(after: session)
        guard kept != accessTable else { return }
        self.accessTable = kept
        persist()
        shareAccess()
    }

    private func hearThePair(_ signal: SharingSignal) {
        switch signal {
        case .answered(let answer):
            betweenMatches.answered(answer)
            if answer.choice == .keepSharing { keepSharing(after: answer.session) }
            persist()
        case .newMatch(let notice):
            guard betweenMatches.newMatch != notice else { return }
            let hadAsk = betweenMatches.ask?.session
            if betweenMatches.hostsNextMatchArrived(notice) { recorder?.note(.endOfMatchUnanswered, in: hadAsk) }
            if betweenMatches.newMatch == notice { recorder?.note(.newMatchShown, in: notice.session) }
            persist()
        case .hostStoppedSharing:
            betweenMatches.sharingEnded()
            persist()
        default:
            break
        }
    }

    public func participantStates() -> [ParticipantSummary] {
        participants.states(now: now(), hostCoverage: log.coverage)
    }

    /// Puts whatever arrived on a link down to whoever is on the far end of it: named by the
    /// first hello on the link, or by the link itself for a build that names nobody. Whether
    /// there is room for them.
    private func noteParticipant(_ wire: Wire, from packet: InboundPacket) -> Bool {
        guard role == .host, !packet.isFromPairedDevice, let link = packet.link else { return true }
        guard !refusedLinks.contains(link) else { return false }
        guard !departedLinks.contains(link) else { return true }
        let admission: Participants.Admission
        switch wire {
        case .guestCard(let card) where card.leaving == true:
            return true
        case .hello(_, let vector, let sender, _, _):
            guard sender != device else { return true }
            let owner = sender ?? linkOwners[link] ?? DeviceID(link.raw)
            linkOwners[link] = owner
            admission = participants.heard(from: owner, vector: vector, isOlderBuild: sender == nil, at: now(), limit: guestLimit)
        case .guestCard(let card):
            linkOwners[link] = card.device
            admission = participants.heard(from: card.device, pairedTo: card.pairedTo, name: card.name, at: now(), limit: guestLimit)
        default:
            guard let owner = linkOwners[link] else { return true }
            admission = participants.heard(from: owner, at: now(), limit: guestLimit)
        }
        guard admission == .full else { return true }
        refusedLinks.insert(link)
        linkOwners[link] = nil
        return false
    }

    /// Opens this session to other phones. Changes nothing about the session itself — only
    /// what this device is willing to be told about it.
    public func startSharing() {
        guard role != .guest else { return }
        // Back from a relaunch, the phones on the old code are still somebody: keep what was said.
        if role != .host || accessTable == nil {
            accessTable = ShareAccessTable(standard: defaultAccess, hostName: identity, hostProtocol: ownProtocol)
            guests = []
            participants = Participants()
            linkOwners = [:]
            refusedLinks = []
            refusedForNeed = [:]
        }
        role = .host
        if log.isEmpty { betweenMatches.sharingStarted(now: now()) }
        identifyAsMe()
        // A search left running underneath would conclude on the first guest to say hello
        // and make this phone a guest on its own match.
        isJoining = false
        persist()
        shareRole()
        shareAccess()
    }

    public func stopSharing() {
        guard role == .host else { return }
        role = .solo
        betweenMatches.sharingEnded()
        forgetSharing()
        persist()
        shareRole()
    }

    public func setDefaultAccess(_ access: ShareAccess) {
        if access != defaultAccess {
            defaultAccess = access
            try? store?.save(access)
        }
        guard role == .host, let accessTable, accessTable.standard != access else { return }
        self.accessTable = accessTable.with(standard: access)
        persist()
        shareAccess()
    }

    public func setAccess(_ access: ShareAccess?, for guest: DeviceID) {
        guard role == .host, let accessTable, accessTable.override(for: guest) != access else { return }
        self.accessTable = accessTable.setting(access, for: guest)
        persist()
        shareAccess()
    }

    public func identify(as name: String?) {
        if let state {
            setMe(name.flatMap { MeRoster.choice(named: $0, in: state) })
        }
        rename(name)
    }

    private func rename(_ name: String?) {
        guard name != identity else { return }
        identity = name
        if role == .host, let accessTable { self.accessTable = accessTable.with(hostName: name) }
        persist()
        shareAccess()
    }

    /// Who the host of the match on screen said they are, when it is somebody else's.
    public var hostName: String? { canEndSession ? nil : accessTable?.hostName }

    private func reidentify() {
        guard let identity, let state, let choice = MeRoster.choice(named: identity, in: state) else { return }
        setMe(choice)
    }

    private func forgetSharing() {
        guard accessTable != nil || identity != nil || !guests.isEmpty else { return }
        accessTable = nil
        guests = []
        identity = nil
        persist()
    }

    private func shareAccess() {
        switch role {
        case .host:
            guard let accessTable else { return }
            let payload = encode(.access(accessTable))
            Task { _ = await sendLive(payload) }
        case .guest:
            // For its own watch: the host ignores it, and over Bluetooth a full match of guests saying it at
            // once as they join held the first point back.
            if let accessTable {
                let payload = encode(.access(accessTable))
                transport.queue(payload)
                Task { _ = await sendLiveBesideLinks(payload) }
            }
            // The host lists phones; a watch's own join is its phone's to speak for.
            guard keepsHistory, !isJoining else { return }
            let card = encode(.guestCard(GuestCard(device: device, name: identity, protocol: ownProtocol)))
            Task {
                guard let reply = await sendLive(card), case .access? = try? Wire.decode(reply) else { return }
                handle(InboundPacket(payload: reply))
            }
        case .solo:
            break
        }
    }

    private func take(_ incoming: ShareAccessTable, from packet: InboundPacket) {
        guard takesAccess(from: packet), incoming.supersedes(accessTable) else { return }
        let hadHostName = hostName
        accessTable = incoming
        if let kept = incoming.keptSharingAfter { betweenMatches.hostKeepsSharing(after: kept) }
        persist()
        if hostName != hadHostName { onHostNameChanged?() }
        if role == .guest, !packet.isFromPairedDevice {
            let payload = encode(.access(incoming))
            transport.queue(payload)
            Task { _ = await sendLiveBesideLinks(payload) }
        }
    }

    /// The pair's phone may send it before saying it is a guest. Keeping it is harmless, since
    /// `access` only reads it on somebody else's match.
    private func takesAccess(from packet: InboundPacket) -> Bool {
        guard role != .host else { return false }
        return packet.isFromPairedDevice || (!isJoining && (role == .guest || pairedRole == .guest))
    }

    /// Waits to be handed somebody else's session. Until one arrives this device goes on
    /// showing whatever it had.
    ///
    /// `steppingOff` when this device is on somebody's match, or hosting one, and was given a
    /// different code: whatever that match still sends is not the answer to this join.
    public func beginJoining(steppingOff: Bool = false, forThePair: Bool = false) {
        isJoining = true
        joinCalledOff = false
        joiningForThePair = forThePair
        joinRefuses = steppingOff && !log.isEmpty ? log.sessionID : nil
        // Say hello straight away rather than waiting to be spoken to. The counterpart
        // answers a session id it does not recognise with its own, which is exactly the
        // offer being waited for.
        Task { await synchronise() }
    }

    public func cancelJoining() {
        if isJoining, log.isEmpty { joinCalledOff = true }
        isJoining = false
        joinRefuses = nil
        joiningForThePair = false
    }

    private func tellThePairItLeft(_ session: UUID) {
        let notice = encode(.left(sessionID: session))
        transport.queue(notice)
        Task { _ = await sendLive(notice) }
    }

    /// A watch on a match through its phone holds no role of its own: the phone's decides.
    /// A watch whose phone is a guest: a match started here takes the phone off the shared one
    /// (FR-030), so the wrist asks first.
    public var startingOwnMatchTakesPhoneOff: Bool { !keepsHistory && pairedRole == .guest }

    /// Starting a match of its own takes this device off the host's sharing (FR-021).
    public var startingOwnMatchLeavesSharing: Bool { keepsHistory ? role == .guest : startingOwnMatchTakesPhoneOff }

    /// "Get on it": whatever said the phone's match was left no longer does, and the phone is
    /// asked to offer it again.
    public func followThePhone() async -> Bool {
        leftSessionID = nil
        counterpartLeftSessionID = nil
        persist()
        return await send(.followPhone)
    }

    /// The watch asked for the match this phone is on: offered again, with the role, to the pair
    /// alone.
    public func offerToThePair() {
        guard !log.isEmpty else { return }
        let offer = snapshot()
        transport.queue(offer)
        Task { _ = await sendLiveBesideLinks(offer) }
        if let notice = betweenMatches.newMatch { Task { await sendDurably(.newMatch(notice)) } }
    }

    public func followPairedDevice() {
        guard role == .guest, !isJoining else { return }
        if !log.isEmpty { guestOf = log.sessionID }
        role = .solo
        roleIsUnsaid = true
        persist()
        shareRole()
    }

    /// Steps off a shared session without ending it for anybody else.
    ///
    /// Deliberately not `startNewSession()`, which retires the session id: retiring is how a
    /// device says a match is over, so a guest that left and came back would refuse the
    /// host's session and announce its retirement — ending the match it was trying to rejoin.
    public func leaveSharedSession() {
        leftSessionID = log.sessionID
        // The watch on the same wrist mirrors this match and would go on showing it — and
        // offering it back — unless told. Queued as well as sent: it may not be running.
        tellThePairItLeft(log.sessionID)
        dropSession()
    }

    /// Clears the match without retiring it. Remembering it as left is the leaver's alone: the
    /// other half of the pair only ever hears of it from the leaver, and has to be free to
    /// follow the same phone back in.
    private func dropSession() {
        let dropped = sessionInPlay
        betweenMatches.sharingEnded()
        if keepsHistory, log.hasProgress, let state = SessionReducer.state(of: log) {
            file(state, from: log)
        }
        log = MatchLog()
        outbox = Outbox()
        role = .solo
        isJoining = false
        lastResult = nil
        resultRewind = nil
        forgetSharing()
        refresh()
        // The application context and the fan-out's cache still hold the match just dropped,
        // and would hand it to a counterpart waking up later — after the queued notice has
        // already landed on an empty log and done nothing. An empty snapshot says "nothing
        // here", which is what a counterpart arriving now should be told.
        transport.publishSnapshot(encode(.snapshot(log)))
        transport.forgetSnapshot()
        shareRole()
        if let dropped { onMatch?(.ended(dropped)) }
    }

    /// The live copy is encoded as it goes out, so one that runs late says the role as it is
    /// then rather than as it was — a guest's landing after the Leave would say otherwise.
    private func shareRole() {
        transport.queue(encode(.role(role)))
        Task { _ = await sendLive(encode(.role(role))) }
    }

    // MARK: - Presets

    public func savePreset(_ preset: Preset) {
        var updated = presets
        updated.save(preset)
        apply(updated, publish: true)
    }

    public func updatePreset(_ id: UUID, _ change: (inout Preset) -> Void) {
        var updated = presets
        updated.update(id, change)
        apply(updated, publish: true)
    }

    public func movePresets(fromOffsets source: IndexSet, toOffset destination: Int) {
        var updated = presets
        updated.move(fromOffsets: source, toOffset: destination)
        apply(updated, publish: true)
    }

    public func removePreset(_ id: UUID) {
        var updated = presets
        updated.remove(id)
        apply(updated, publish: true)
    }

    /// Configures a session from a saved preset, drawing the first round when the mode
    /// needs one, so starting from the watch takes a single tap.
    public func start(_ preset: Preset) {
        var updated = presets
        updated.markUsed(preset.id)
        apply(updated, publish: true)

        startNewSession()
        configure(preset.configuration.makeSetup(), warmup: preset.warmsUp)
        if preset.configuration.drawsRounds { nextRound() }
    }

    /// Picks an archived session back up as a fresh one, carrying its score across. The
    /// copy in history stays where it is; this is a continuation, not a move.
    public func resume(_ archived: SessionState, from recordID: UUID? = nil) {
        guard let resumable = archived.resumed() else { return }
        startNewSession()
        resetDisplayForNewMatch()
        if keepsHistory, let recordID, let timeline = store?.timeline(recordID) {
            try? store?.save(carry: TimelineCarry(sessionID: log.sessionID, reason: .resumed, timeline: timeline))
        }
        record(.restore(resumable.restarted(at: Date())))
        announceBegan()
    }

    /// Flips which way round the phone's scoreboard reads, from either device. Sends the
    /// resulting value rather than a toggle, so a repeated delivery settles on the same
    /// answer instead of undoing itself.
    public func setScoreboardMirrored(_ isMirrored: Bool) {
        guard isMirrored != display.isMirrored else { return }
        apply(display.setting(mirrored: isMirrored), publish: true)
    }

    public func toggleScoreboardMirrored() {
        setScoreboardMirrored(!display.isMirrored)
    }

    /// Swaps which side is drawn blue, on both devices — unlike mirroring, this is about
    /// which team you are rather than where you are standing.
    public func setTeamColorsSwapped(_ swapped: Bool) {
        guard swapped != display.areColorsSwapped else { return }
        apply(display.setting(colorsSwapped: swapped), publish: true)
    }

    public func toggleTeamColors() {
        setTeamColorsSwapped(!display.areColorsSwapped)
    }

    /// Turns one court's colours round on their own, on both devices, leaving the others as
    /// they were. Absolute, like the rest, so a repeated delivery does not undo it.
    public func setCourtColorsSwapped(_ court: Int, _ swapped: Bool) {
        guard swapped != display.swappedCourts.contains(court) else { return }
        apply(display.setting(court: court, swapped: swapped), publish: true)
    }

    public func toggleCourtColors(_ court: Int) {
        setCourtColorsSwapped(court, !display.swappedCourts.contains(court))
    }

    /// Changes how the watch buzzes, from either device. Absolute values rather than steps,
    /// so a repeated delivery settles on the same answer instead of walking past it.
    public func setHaptics(
        mode: HapticMode? = nil,
        onlyWhenSomeoneElseScores: Bool? = nil,
        strength: HapticStrength? = nil,
        tapAnywhere: Bool? = nil,
        workoutOnMatchStart: WorkoutCue? = nil,
        workoutOnMatchEnd: WorkoutCue? = nil
    ) {
        let next = haptics.setting(
            mode: mode,
            onlyWhenSomeoneElseScores: onlyWhenSomeoneElseScores,
            strength: strength,
            tapAnywhere: tapAnywhere,
            workoutOnMatchStart: workoutOnMatchStart,
            workoutOnMatchEnd: workoutOnMatchEnd
        )
        guard next.mode != haptics.mode
            || next.onlyWhenSomeoneElseScores != haptics.onlyWhenSomeoneElseScores
            || next.strength != haptics.strength
            || next.tapAnywhere != haptics.tapAnywhere
            || next.workoutOnMatchStart != haptics.workoutOnMatchStart
            || next.workoutOnMatchEnd != haptics.workoutOnMatchEnd
        else { return }
        apply(next, publish: true)
    }

    /// Who this pair of devices is playing as in the current tournament, if they have said.
    public var me: PlayerID? {
        guard let me = haptics.me, me.session == log.sessionID else { return nil }
        return me.player
    }

    public func setMe(_ player: PlayerID?) {
        setMe(player.map(MeChoice.player))
    }

    /// Who this pair of devices is in the current match, in any kind of match: a player where
    /// the match lists them, a team where the teams are fixed.
    public var meChoice: MeChoice? {
        if let me = haptics.me, me.session == log.sessionID { return .player(me.player) }
        if let mine = haptics.mySide, mine.session == log.sessionID { return .side(mine.side, name: mine.name) }
        return nil
    }

    public func setMe(_ choice: MeChoice?) {
        guard choice != meChoice else { return }
        let next = switch choice {
        case .player(let player)?: haptics.choosing(me: Me(session: log.sessionID, player: player))
        case .side(let side, let name)?: haptics.choosing(side: MySide(session: log.sessionID, side: side, name: name))
        case nil: haptics.choosing(me: nil)
        }
        apply(next, publish: true)
        identifyAsMe()
    }

    /// Whoever Me is goes by their name on a shared match. A team is nobody's name, so it
    /// leaves the one already given; nobody at all clears it in a tournament, as it always
    /// has, and leaves a name typed on joining alone everywhere else.
    private func identifyAsMe() {
        guard role != .solo, let state else { return }
        switch meChoice {
        case .side(_, nil)?:
            return
        case let choice?:
            rename(MeRoster.name(choice, in: state))
        case nil:
            if case .tournament = state { rename(nil) }
        }
    }

    /// A match starts the way everyone reads it — us blue on the left, them orange on the
    /// right — whatever the last one was flipped to. A flip answers where you are standing
    /// and which side of the draw you are on today, and neither survives the match it was
    /// made for. Set here rather than on `startNewSession()`, which taking back a result
    /// also goes through: that reopens the match you were already reading.
    private func resetDisplayForNewMatch() {
        guard !display.isDefault else { return }
        apply(display.reset(), publish: true)
    }

    private func apply(_ preferences: HapticPreferences, publish: Bool) {
        haptics = preferences
        try? store?.save(preferences)
        guard publish else { return }
        let payload = encode(.haptics(preferences))
        transport.queue(payload)
        Task { _ = await sendLive(payload) }
    }

    public func setAppearance(_ look: Look) {
        guard look != appearance.effectiveLook else { return }
        apply(appearance.choosing(look), publish: true)
    }

    private func apply(_ preferences: AppearancePreference, publish: Bool) {
        appearance = preferences
        try? store?.save(preferences)
        guard publish else { return }
        let payload = encode(.appearance(preferences))
        transport.queue(payload)
        Task { _ = await sendLive(payload) }
    }

    private func apply(_ preferences: DisplayPreferences, publish: Bool) {
        display = preferences
        try? store?.save(preferences)
        guard publish else { return }
        let payload = encode(.display(preferences))
        transport.queue(payload)
        Task { _ = await sendLive(payload) }
    }

    private func apply(_ library: PresetLibrary, publish: Bool) {
        presets = library
        try? store?.save(library)
        guard publish else { return }
        let payload = encode(.presets(library))
        transport.queue(payload)
        Task { _ = await sendLive(payload) }
    }

    public var canUndo: Bool { !permittedUndoTargets(UndoScope()).isEmpty }

    public func undoLast() {
        for target in permittedUndoTargets(UndoScope()) { record(.undo(target.id)) }
    }

    /// Undo on one court's own screen: the last thing scored there, not on the court next door.
    public func canUndo(round: Int, court: Int) -> Bool { !permittedUndoTargets(UndoScope(round: round, court: court)).isEmpty }

    public func undoLast(round: Int, court: Int) {
        for target in permittedUndoTargets(UndoScope(round: round, court: court)) { record(.undo(target.id)) }
    }

    private func permittedUndoTargets(_ scope: UndoScope) -> [MatchEvent] {
        let access = access
        let targets = undoTargets(scope)
        return targets.allSatisfy { access.mayUndo($0.kind) } ? targets : []
    }

    private struct UndoScope: Hashable {
        var round: Int?
        var court: Int?
    }

    /// Worked out by replaying the log, and asked on every redraw, so kept until the log grows. A
    /// session's log only ever grows, so its id and length say whether the answer still holds.
    @ObservationIgnored private var knownUndoTargets: [UndoScope: (session: UUID, count: Int, targets: [MatchEvent])] = [:]

    private func undoTargets(_ scope: UndoScope) -> [MatchEvent] {
        if let known = knownUndoTargets[scope], known.session == log.sessionID, known.count == log.events.count {
            return known.targets
        }
        let targets = if let round = scope.round, let court = scope.court {
            log.undoTargets(round: round, court: court)
        } else {
            log.undoTargets()
        }
        knownUndoTargets[scope] = (log.sessionID, log.events.count, targets)
        return targets
    }

    public func startNewSession() {
        // Starting something of your own while on somebody else's match is stepping off it,
        // not ending it. Retiring it would answer the host's next packet with "this ended
        // here", and the host would end the match for everyone still playing it.
        let leaving = !canEndSession && !log.isEmpty
        // A guest whose shared match has already ended is still a guest of that host, and
        // still on the link: the host's next match would land here. Starting its own is
        // stepping off just the same — and so is giving up on a join that never concluded.
        let steppingOff = role == .guest || isJoining
        if leaving {
            leftSessionID = log.sessionID
            tellThePairItLeft(log.sessionID)
        } else if !log.isEmpty {
            // Only over a match this end ends. Started on nothing, a Leave the pair has not
            // heard yet still stands: its republish of that match would land on top of this one.
            retire(log.sessionID)
            leftSessionID = nil
            counterpartLeftSessionID = nil
        }
        clearSession()
        betweenMatches.matchBegan()
        if role == .guest {
            role = .solo
            forgetSharing()
            // The watch on this wrist read this phone as a guest, and would go on offering to
            // leave a match that is now this phone's own rather than to end it.
            shareRole()
        }
        refresh()
        if leaving || steppingOff { onLeft?() }
    }

    /// A fresh log, and nothing left over from the one before. The role is untouched.
    private func clearSession() {
        log = MatchLog()
        outbox = Outbox()
        replacedSessionTitle = nil
        lastResult = nil
        resultRewind = nil
        isJoining = false
        joiningForThePair = false
    }

    /// A session is retired where it ends, and stays retired, so a counterpart that has not
    /// caught up cannot hand it back. `archive` is how it ended, for the notice that tells it.
    private func retire(_ id: UUID, archive: Bool = true) {
        guard !log.isEmpty, !retired.contains(id) else { return }
        retired.append(id)
        if !archive { discarded.append(id) }
        if retired.count > 20 { retired.removeFirst(retired.count - 20) }
        discarded.removeAll { !retired.contains($0) }
    }

    /// Finishing is one path on both devices: the `.finish` event travels, and wherever it
    /// lands the session is archived if it is worth keeping and then cleared. Clearing
    /// locally without that would leave the counterpart holding a live copy to resurrect.
    /// A session played out to its end carries no `.finish`, and is worth keeping; one
    /// that was stopped says on the event whether it should be.
    private var wasAskedToArchive: Bool {
        for event in log.effectiveEvents.reversed() {
            if case .finish(let archive) = event.kind { return archive }
        }
        return true
    }

    private func concludeIfFinished() -> Bool {
        guard let finished = state, finished.isFinished else { return false }
        let keeping = finished.hasResults && wasAskedToArchive
        if keepsHistory, keeping {
            // Filed under the session's own id, so archiving twice replaces rather than
            // duplicates — and so taking the result back knows which record to remove.
            file(finished, from: log)
        }
        // Nothing to celebrate about a session that was called off or never played.
        lastResult = keeping ? finished : nil
        // Tied to the result screen: the way back is a button on it, so offering one
        // without the other would be a capability nothing can reach.
        resultRewind = keeping ? rewinding(log) : nil

        // The counterpart has to learn this before the log disappears from here, or it
        // will keep offering the session back as though it were still live.
        let farewell = encode(.snapshot(log))
        transport.queue(farewell)
        transport.publishSnapshot(farewell)
        // Sent, then forgotten: whoever is here now needs to be told, and whoever arrives
        // afterwards must not be handed a finished match as though it were live.
        transport.forgetSnapshot()
        lastSnapshotPublished = Date()
        Task { _ = await sendLive(farewell) }

        let ended = log.sessionID
        concludedSessionID = ended
        retire(ended, archive: wasAskedToArchive)
        remember(farewell: log)
        log = MatchLog()
        outbox = Outbox()
        state = nil
        askAtTheEnd(of: ended)
        persist()
        return true
    }

    /// Bounded tighter than the retired list: these are whole logs.
    private func remember(farewell: MatchLog) {
        farewells[farewell.sessionID] = farewell
        farewellsInOrder.removeAll { $0 == farewell.sessionID }
        farewellsInOrder.append(farewell.sessionID)
        while farewellsInOrder.count > SessionStore.farewellsKept {
            farewells.removeValue(forKey: farewellsInOrder.removeFirst())
        }
        try? store?.save(farewell: farewell)
    }

    public func acknowledgeReplacedSession() {
        replacedSessionTitle = nil
    }

    /// Dismisses the result screen.
    public func acknowledgeResult() {
        lastResult = nil
        resultRewind = nil
    }

    /// Takes the result back: puts the session in play again as it stood before the event
    /// that ended it, and drops the record that was filed for it.
    ///
    /// It comes back under a fresh session id rather than resurrecting the old one, which
    /// both devices have already retired and would refuse to be handed back. A guest stays a
    /// guest: the host, standing on nothing since the ending, takes the reopened match up, and
    /// it is still theirs.
    public func undoResult() {
        guard canScore, let rewind = resultRewind else { return }
        let filed = concludedSessionID
        // Not `startNewSession()`: the log is already empty and retired, and a guest taking
        // a result back is not stepping off — the host takes the reopened match up.
        leftSessionID = nil
        clearSession()
        // The same session wherever it is taken back, so two devices doing it at once reopen
        // one match rather than splitting it in two.
        if let filed { log = MatchLog(sessionID: Self.reopening(filed), createdAt: farewells[filed]?.createdAt ?? Date()) }
        if keepsHistory, let filed, let ended = farewells[filed] {
            try? store?.save(carry: .takingBack(
                ended, into: log.sessionID, carried: store?.carry(for: filed), me: me(in: filed)
            ))
        }
        record(.restore(rewind.state, takingBack: filed))
        if keepsHistory, let filed { try? store?.deleteHistory(filed) }
    }

    /// A name for the match a session is taken back into, the same on every device.
    static func reopening(_ ended: UUID) -> UUID {
        var bytes = Array(SHA256.hash(data: Data("rekkert.reopened|".utf8) + withUnsafeBytes(of: ended.uuid) { Data($0) }).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    /// Files a session under its own id, with the timeline its log leaves behind. The one way
    /// in, so finishing, stepping off and being displaced all keep the same things.
    private func file(_ state: SessionState, from log: MatchLog) {
        let carry = store?.carry(for: log.sessionID)
        let span = log.playedSpan
        // A result taken back is the same match going on, so it started when that one did.
        let continued = carry?.reason == .takenBack ? carry?.startedAt : nil
        try? store?.archive(HistoryRecord(
            id: log.sessionID, title: state.title, state: state,
            startedAt: continued ?? span?.lowerBound ?? log.createdAt,
            playedUntil: span?.upperBound
        ))
        let timeline = MatchTimeline.make(from: log, continuing: carry, me: me(in: log.sessionID))
        if !timeline.isEmpty { try? store?.archive(timeline, for: log.sessionID) }
    }

    /// A result taken back elsewhere — on the watch, or by the host — arrives as a new session
    /// restored from it. The record this device filed for the old one goes, since this is the
    /// same match going on, and what it had been through is carried into this one.
    private func absorbTakeBack() {
        guard keepsHistory, !log.isEmpty, checkedTakeBack != log.sessionID else { return }
        checkedTakeBack = log.sessionID
        guard let named = log.takesBack else { return }
        let takenBack = store?.historyRecord(named) == nil ? endedHere(named) ?? named : named

        if store?.carry(for: log.sessionID) == nil {
            let carry: TimelineCarry?
            if let ended = farewells[takenBack] {
                carry = .takingBack(ended, into: log.sessionID, carried: store?.carry(for: takenBack), me: me(in: takenBack))
            } else if var timeline = store?.timeline(takenBack) {
                // Without the log to take the last event back from, the point that won it is
                // the one taken back.
                if case .match? = timeline.entries.last?.ended { timeline.entries.removeLast() }
                carry = TimelineCarry(
                    sessionID: log.sessionID, reason: .takenBack,
                    startedAt: store?.historyRecord(takenBack)?.startedAt, timeline: timeline
                )
            } else {
                carry = nil
            }
            if let carry { try? store?.save(carry: carry) }
        }
        try? store?.deleteHistory(takenBack)
    }

    private func me(in session: UUID) -> PlayerID? {
        guard let me = haptics.me, me.session == session else { return nil }
        return me.player
    }

    /// The state one undo short of the end, or `nil` when there is nothing to take back or
    /// taking it back would not actually reopen the session.
    private func rewinding(_ ended: MatchLog) -> RewindableResult? {
        let targets = ended.undoTargets()
        guard let target = targets.first else { return nil }
        let undoesAPoint: Bool
        switch target.kind {
        case .point, .setScore: undoesAPoint = true
        default: undoesAPoint = false
        }
        // A misclick that won the match is anybody's to take back. The ending somebody called is
        // only theirs: a guest reopening the host's Finish would be a match nobody hosts.
        guard undoesAPoint || canEndSession else { return nil }

        var rewound = ended
        for target in targets { rewound.append(.undo(target.id), from: device) }
        guard let state = SessionReducer.state(of: rewound), !state.isFinished else { return nil }
        return RewindableResult(state: state, undoesAPoint: undoesAPoint)
    }

    // MARK: - Sync

    public func run() async {
        transport.activate()
        // The inbound consumers must be live before any anti-entropy round trip, or two
        // devices starting at once would each block waiting for a reply the other cannot
        // yet produce.
        async let packets: Void = consumeInbound()
        async let reachability: Void = consumeReachability()
        async let retries: Void = retryUndelivered()
        async let initial: Void = synchroniseOnce()
        async let links: Void = consumeLinkChanges()
        async let guests: Void = watchParticipants()
        async let clockJumps: Void = watchClockChanges()
        async let clockTimes: Void = askTheTime()
        _ = await (packets, reachability, retries, initial, links, guests, clockJumps, clockTimes)
    }

    /// Every link to a device that can answer, now and then: a push and its answer span several
    /// radio chunks each way, too long a round trip to bound a clock within a tenth of a second.
    private func askTheTime() async {
        while !Task.isCancelled {
            await sleep(clockTick)
            guard role != .solo, !actsAsOlderBuild else { continue }
            for link in transport.links { await askTheTime(on: link) }
            await askThePairTheTime()
        }
    }

    /// The phone asks for both: its answer reaches the watch in the offsets of every push.
    private func askThePairTheTime() async {
        guard keepsHistory, let pairedDevice, currentDevices.contains(pairedDevice), transport.isReachableBesideLinks,
              let payload = try? Wire.clock().encoded()
        else { return }
        let asked = now()
        guard let reply = await sendLiveBesideLinks(payload) else { return }
        learnClock(asked: asked, reply: reply, from: pairedDevice)
    }

    private func askTheTime(on link: LinkID) async {
        guard let far = farEnds[link], currentDevices.contains(far),
              let payload = try? Wire.clock().encoded()
        else { return }
        let asked = now()
        guard let reply = await sendLive(payload, on: link) else { return }
        heardAnswer(on: link)
        learnClock(asked: asked, reply: reply, from: farEnds[link])
    }

    private func heardAnswer(on link: LinkID) {
        guard role == .host, let owner = linkOwners[link], participants.participant(for: owner) != nil else { return }
        participants.heard(from: owner, at: now(), limit: guestLimit)
    }

    /// A guest that only follows says hello after ten quiet seconds, but one whose phone is in a
    /// bag cannot: iOS runs it only after something arrives on Bluetooth. So the host asks a guest
    /// it has not heard from for twelve, on Bluetooth where it can, which leaves three for the
    /// answer. The smallest question it understands: the time, or a hello for 1.1.
    private func askQuietGuests() {
        let moment = now()
        for participant in participants.all {
            let asked = quietGuestAskedAt[participant.id].map { moment.timeIntervalSince($0) } ?? .infinity
            guard moment.timeIntervalSince(participant.lastHeard) >= Self.quietGuestWait, asked >= Self.quietGuestWait else { continue }
            let links = farEnds.filter { participant.devices.contains($0.value) && !departedLinks.contains($0.key) }
            guard !links.keys.contains(where: { !(delivering[$0]?.isEmpty ?? true) }),
                  let (link, far) = links.first(where: { linkRadios[$0.key] != .wifi }) ?? links.first
            else { continue }
            quietGuestAskedAt[participant.id] = moment
            quietGuestsAsked += 1
            Task {
                if currentDevices.contains(far) { return await askTheTime(on: link) }
                guard let payload = try? ownHello.encoded(), let reply = await sendLive(payload, on: link) else { return }
                handle(InboundPacket(payload: reply, link: link))
            }
        }
    }

    private static let quietGuestWait: TimeInterval = 12

    /// Set by hand or corrected by the network: delays across the change read unknown, never
    /// wrong (spec 005, Edge Cases).
    private func watchClockChanges() async {
        for await _ in NotificationCenter.default.notifications(named: .NSSystemClockDidChange) {
            clockChanged()
        }
    }

    private func consumeLinkChanges() async {
        for await change in transport.linkChanges {
            guard case .down(let link, let reason, let detail) = change else {
                if case .up(let link) = change { Task { await greet(link) } }
                continue
            }
            departedLinks.remove(link)
            heldOnLink[link] = nil
            delivering[link] = nil
            acknowledgeOutbox()
            // A host gives up on a guest that stays connected; a guest hangs up and dials again.
            let radio = linkRadios.removeValue(forKey: link)
            if let owner = farEnds.removeValue(forKey: link) {
                let kind: LinkEvent = reason == .timeout ? (role == .host ? .wroteOff : .redialled) : .dropped(reason)
                recorder?.note(kind, on: farLink(owner), in: log.sessionID, radios: radio.map { [$0] }, detail: detail)
            }
        }
    }

    /// Nobody says when a guest goes quiet, so the host looks, and records each one that has gone
    /// out of reach or come back since it last did.
    private func watchParticipants() async {
        while !Task.isCancelled {
            await sleep(participantTick)
            recorder?.offer(batteryLevel: batteryLevel?())
            recorder?.offer(device: deviceNote?())
            guard role == .host else {
                recordedOutOfReach = []
                heardStates = []
                quietGuestAskedAt = [:]
                continue
            }
            askQuietGuests()
            let states = participantStates()
            if states != heardStates {
                heardStates = states
                onParticipantsChanged?()
            }
            guard recorder != nil else { continue }
            let away = Set(states.compactMap { summary -> DeviceID? in
                if case .outOfReach = summary.state { summary.id } else { nil }
            })
            for guest in away.subtracting(recordedOutOfReach) {
                recorder?.note(.outOfReach, on: .guest(guest), in: log.sessionID, radios: radiosUp(to: guest))
            }
            for guest in recordedOutOfReach.subtracting(away) where participants.participant(for: guest) != nil {
                recorder?.note(.backInStep, on: .guest(guest), in: log.sessionID, radios: radiosUp(to: guest))
            }
            recordedOutOfReach = away
        }
    }

    private func farLink(_ owner: DeviceID) -> LinkRecordEntry.Link {
        role == .host ? .guest(owner) : .host(owner)
    }

    /// Where a packet came from, as the record names it.
    private func source(of packet: InboundPacket) -> LinkRecordEntry.Link {
        if packet.isFromPairedDevice { return .pair }
        return packet.link.flatMap { farEnds[$0] }.map(farLink) ?? .radio
    }

    private func consumeInbound() async {
        // Never await an outbound round trip here: the peer may be waiting on a reply
        // that only this loop can deliver.
        for await packet in transport.inbound {
            handle(packet)
        }
    }

    /// Reachability does not always change when a send fails, and a phone cannot wake the
    /// watch app the way a watch can wake the phone — so without this the outbox could sit
    /// full with nothing ever prompting another attempt.
    private func retryUndelivered() async {
        while !Task.isCancelled {
            await sleep(retryInterval * retryPatience)
            guard !outbox.isEmpty || isAnyLinkBehind else {
                retryPatience = 1
                continue
            }

            if transport.isReachable {
                await flush()
                let isDone = outbox.isEmpty && !isAnyLinkBehind
                retryPatience = isDone ? 1 : min(retryPatience * 2, Self.maximumRetryPatience)
            } else {
                retryPatience = 1
                queuePending()
            }
        }
    }

    /// Hands the backlog to the durable channel, which is the only one that reaches a
    /// counterpart whose app is not running. Merging is idempotent, so a duplicate that
    /// also arrives live costs nothing.
    private func queuePending() {
        let fresh = queued.admitting(outbox.pending, in: log.sessionID)
        guard !fresh.isEmpty else { return }
        transport.queue(encode(.events(sessionID: log.sessionID, events: fresh)))
    }

    private func consumeReachability() async {
        for await reachable in transport.reachability {
            isReachable = reachable
            isPairReachable = transport.isPairReachable
            if recordedPairReachable != isPairReachable {
                if recordedPairReachable != nil || isPairReachable {
                    recorder?.note(isPairReachable ? .proven : .dropped(.unknown), on: .pair)
                }
                recordedPairReachable = isPairReachable
                // Not left for the phone's hello: a watch launched to start a workout has said
                // so before its link was up, and the hello can be a while coming.
                if isPairReachable { shareWorkoutOnReconnect() }
            }
            // Back, it says again what it holds. Until then it may have come back with less.
            if !transport.isReachableBesideLinks { heldBesideLinks = nil }
            retryPatience = 1
            // A full round only when the device as a whole came or went. One link among several
            // coming or going is greeted on its own (`greet`), and a quiet guest's radio nudging
            // it needs only the question. A round each time put every guest's traffic on the
            // host's one Bluetooth queue whenever a second link dropped (spec 005, R-3).
            let presence = (onLinks: !transport.links.isEmpty, pair: isPairReachable)
            let cameOrWent = lastPresence.map { $0 != presence } ?? true
            lastPresence = presence
            guard reachable else { continue }
            if cameOrWent {
                Task { await synchroniseOnce() }
            } else if role != .host, !isSynchronising {
                Task { await askWhatIsMissing() }
            }
        }
    }

    /// One round at a time, and one more after it for whatever came in meanwhile. The fan-out
    /// says so on every child's change and the radio on every proof, and a round for each one
    /// waited on the slowest peer every time, lagging this loop and saying everything again.
    private func synchroniseOnce() async {
        guard !isSynchronising else { return synchroniseAgain = true }
        isSynchronising = true
        repeat {
            synchroniseAgain = false
            await synchronise()
        } while synchroniseAgain
        isSynchronising = false
    }

    /// Anti-entropy. Cheap enough to call on activation, on reachability changes and
    /// whenever the app comes to the foreground.
    public func synchronise() async {
        synchroniseRounds += 1
        await askWhatIsMissing()
        publishSnapshot(force: true)
        sharePresets()
        shareDisplay()
        shareHaptics()
        shareAppearance()
        shareAccess()
    }

    /// The hello, and whatever it brings back. On its own when a gap has been noticed, which
    /// wants the question asked and not everything else said again.
    private func askWhatIsMissing() async {
        isReachable = transport.isReachable
        isPairReachable = transport.isPairReachable
        await introduceAsThePairs()
        // Coverage rather than the raw vector: this is the "what am I missing" question, and
        // the highest number seen is the wrong answer to it when something below is absent.
        guard let payload = try? ownHello.encoded() else { return }
        // Through the timeout, like every other send: `consumeReachability` awaits this, so a
        // hello that was never answered would stop every later reconnect from being noticed.
        if let reply = await sendLive(payload) {
            handle(InboundPacket(payload: reply))
        }
        await flush()
    }

    /// A link coming up costs one hello on it and its answer, not a round on every link: the
    /// fan-out only says reachability changed when the device as a whole came or went.
    private func greet(_ link: LinkID) async {
        if standsInForThePair, let pairedDevice {
            _ = await sendLive(encode(.guestCard(GuestCard(device: device, name: nil, pairedTo: pairedDevice, protocol: ownProtocol))), on: link)
        }
        guard let payload = try? ownHello.encoded(),
              let reply = await sendLive(payload, on: link)
        else { return }
        handle(InboundPacket(payload: reply, link: link))
        if role != .solo { await askTheTime(on: link) }
    }

    private func introduceAsThePairs() async {
        guard standsInForThePair, let pairedDevice else { return }
        let card = encode(.guestCard(GuestCard(device: device, name: nil, pairedTo: pairedDevice, protocol: ownProtocol)))
        for link in transport.links { _ = await sendLive(card, on: link) }
    }

    private func record(_ kind: EventKind) {
        let before = state
        let session = log.sessionID
        let event = log.append(kind, from: device, at: MatchEvent.stamp(now()))
        outbox.enqueue(event)
        // Reduced before `refresh()` rather than read after it: the point that wins a match
        // takes the log and the state with it, and this is the only moment the board it
        // produced still exists.
        let after = SessionReducer.state(of: log)
        refresh(to: after)
        announce([event], before: before, after: after, session: session)
        publishSnapshot(force: false)
        push([event], in: session)
    }

    /// Tells whoever is listening that a point was played, and only when one really was.
    ///
    /// Four things have to be true, and every one of them silences a way this could go off
    /// when nothing happened:
    ///
    /// - It is a `.point`. Taking one back appends an `.undo` rather than removing anything,
    ///   and a score put right by hand or a whole state restored are not points being played.
    /// - There is exactly one in the batch. More than one is a catch-up — a watch that has
    ///   been asleep is handed everything it missed at once, and counting those out on
    ///   somebody's wrist would be an alarm rather than a score.
    /// - The board actually moved. A point for a round already finished, or a tournament
    ///   court already confirmed, is dropped by the reducer and changes nothing.
    /// - There is still a session. A farewell carries the whole log of a match already over.
    private func announce(
        _ events: [MatchEvent],
        before: SessionState?,
        after: SessionState?,
        session: UUID
    ) {
        guard onPoint != nil, let after else { return }
        let points = events.compactMap { event -> ScoredPoint? in
            guard case .point(let round, let court, let team, _) = event.kind else { return nil }
            return ScoredPoint(
                team: team, round: round, court: court,
                session: session, scoredBy: event.id.device
            )
        }
        guard points.count == 1, let point = points.first else { return }
        guard moved(from: before, to: after, round: point.round, court: point.court) else { return }
        onPoint?(point)
    }

    /// Whether the board on that court reads differently than it did. Points alone are not
    /// enough: a point that wins a game puts them back to love-all, which is the same two
    /// numbers the game started with.
    private func moved(from before: SessionState?, to after: SessionState, round: Int, court: Int) -> Bool {
        let old = before.flatMap { ScoreboardSnapshot.make(from: $0, round: round, court: court) }
        guard let new = ScoreboardSnapshot.make(from: after, round: round, court: court) else { return false }
        guard let old else { return true }
        return old.points != new.points
            || old.games != new.games
            || old.completedSets != new.completedSets
            || old.isFinished != new.isFinished
    }

    private func flush() async {
        guard !isFlushing else { return }
        isFlushing = true
        await sendPending()
        isFlushing = false
    }

    /// The pair is sent what it has not acknowledged, and each phone on a link is caught up from
    /// the log on what it lacks. The whole outbox to everybody, every retry, was more than the
    /// radio could carry once one guest fell behind, and only grew from there.
    private func sendPending() async {
        isReachable = transport.isReachable
        isPairReachable = transport.isPairReachable
        guard transport.isReachable else { return }
        let session = log.sessionID
        let catchingUp = transport.links.compactMap { link -> Task<Void, Never>? in
            let lacking = lacking(on: link)
            return lacking.isEmpty ? nil : deliver(lacking, on: link, in: session)
        }
        let forThePair = heldBesideLinks(in: session).map { held in
            outbox.pending.filter { $0.id.seq > held[$0.id.device] }
        } ?? outbox.pending
        if !forThePair.isEmpty, let payload = try? Wire.events(sessionID: session, events: forThePair).encoded() {
            if let reply = await sendLiveBesideLinks(payload) {
                acknowledge(reply, for: session)
            } else {
                queuePending()
            }
        }
        for task in catchingUp { await task.value }
    }

    /// On its own round trip, never queued behind a retry that one slow peer can hold for seconds.
    /// A phone on a link is sent only what it does not hold already, and the one these came from
    /// nothing: sent back, every point went round twice.
    private func push(_ events: [MatchEvent], in session: UUID, from source: LinkID? = nil) {
        guard !events.isEmpty, transport.isReachable else { return }
        let came = source.map { Set(links(to: $0)) } ?? []
        for link in transport.links where !came.contains(link) && !refusedLinks.contains(link) {
            let lacking = held(on: link).map { held in events.filter { $0.id.seq > held[$0.id.device] } } ?? events
            guard !lacking.isEmpty else { continue }
            deliver(lacking, on: link, in: session)
        }
        let offsets = clockOffsets(for: pairedDevice, authors: events)
        let stamps = keepsHistory ? stamps(for: events) { hadAt[$0.id].map { Had(at: $0, spread: 0) } } : nil
        guard let payload = try? Wire.events(sessionID: session, events: events, offsets: offsets, stamps: stamps).encoded() else { return }
        Task {
            let asked = now()
            guard let reply = await sendLiveBesideLinks(payload) else {
                if session == log.sessionID { queuePending() }
                return
            }
            learnClock(asked: asked, reply: reply, from: pairedDevice)
            acknowledge(reply, for: session)
        }
    }

    /// Answered by that phone alone, so nobody else's silence holds its acknowledgement back.
    /// Counted as on its way before the send starts, so nothing that looks meanwhile sends it again.
    @discardableResult
    private func deliver(_ events: [MatchEvent], on link: LinkID, in session: UUID) -> Task<Void, Never>? {
        let offsets = clockOffsets(for: farEnds[link], authors: events)
        let stamps = stamps(for: events) { linkStamps[$0.id] }
        guard let payload = try? Wire.events(sessionID: session, events: events, offsets: offsets, stamps: stamps).encoded() else { return nil }
        let ids = Set(events.map(\.id))
        delivering[link, default: []].formUnion(ids)
        return Task {
            let asked = now()
            let reply = await sendLive(payload, on: link)
            delivering[link]?.subtract(ids)
            guard let reply else { return }
            learnClock(asked: asked, reply: reply, from: farEnds[link])
            acknowledge(reply, for: session, on: link)
        }
    }

    private func acknowledge(_ reply: Data, for session: UUID, on link: LinkID? = nil) {
        guard case .hello(let answered, let vector, _, _, _)? = try? Wire.decode(reply) else {
            // Anything else is the counterpart saying it is not on the session we just
            // sent — which is the one thing that has to be acted on rather than dropped.
            return handle(InboundPacket(payload: reply, link: link))
        }
        guard answered == session, session == log.sessionID else { return }
        if let link {
            learn(vector, on: link)
            // An answer is as good as a hello for knowing how far that guest has got.
            if role == .host, let owner = linkOwners[link] {
                participants.heard(from: owner, vector: vector, at: now())
            }
        } else {
            heldBesideLinks = heldBesideLinks(in: session)?.merging(vector) ?? vector
        }
        acknowledgeOutbox()
    }

    /// The outbox lets go of an event once everything there holds it: the pair by its own answer,
    /// and every phone on a link that is up. One that is not there does not hold it back: it says
    /// what it holds when it is back, and is caught up from the log.
    private func acknowledgeOutbox() {
        startHolding()
        var held: [VersionVector] = []
        if transport.isReachableBesideLinks {
            guard let heldBesideLinks else { return }
            held.append(heldBesideLinks)
        }
        for link in transport.links {
            guard let onLink = heldOnLink[link] else { return }
            held.append(onLink)
        }
        guard !held.isEmpty, !outbox.isEmpty else { return }
        let before = outbox.pending.count
        outbox.acknowledge(upTo: .lowerBound(of: held))
        if outbox.pending.count != before { persist() }
    }

    /// This device's hello: what it holds, who it is, and its clock as it says so.
    private var ownHello: Wire {
        .hello(
            sessionID: log.sessionID, vector: log.coverage, from: device,
            clock: actsAsOlderBuild ? nil : now(), protocol: ownProtocol
        )
    }

    /// The radios of the links up to `far`.
    public func radiosUp(to far: DeviceID) -> [LinkRadio] {
        Array(Set(farEnds.compactMap { $0.value == far ? linkRadios[$0.key] : nil })).sorted()
    }

    private func radios(of packet: InboundPacket) -> [LinkRadio]? {
        packet.link.flatMap { linkRadios[$0] }.map { [$0] }
    }

    /// For one push: the recipient's clock against this one, and each author's, where known.
    private func clockOffsets(for recipient: DeviceID?, authors events: [MatchEvent]) -> [DeviceID: ClockSpan]? {
        guard !actsAsOlderBuild else { return nil }
        let moment = now()
        var known: [DeviceID: ClockSpan] = [:]
        if let recipient, let bounds = clocks[recipient] { known[recipient] = ClockSpan(bounds.aged(at: moment)) }
        for author in Set(events.map(\.id.device)) where author != device && author != recipient {
            if let bounds = clocks[author] { known[author] = ClockSpan(bounds.aged(at: moment)) }
        }
        return known.isEmpty ? nil : known
    }

    /// A reply carrying the far end's clock, to a question asked at `asked`.
    private func learnClock(asked: Date, reply: Data, from far: DeviceID?) {
        let clock: Date
        switch try? Wire.decode(reply) {
        case .hello(_, _, _, let reading?, _)?, .clock(let reading?)?: clock = reading
        default: return
        }
        guard let far else { return }
        let heard = now()
        clocks.learn(ClockBounds(asked: asked, farClock: clock, heard: heard), for: far, at: heard)
    }

    /// What `sender` knows of this device's clock, and of each author's: learned from every push,
    /// even one whose events arrived first some other way.
    private func learnOffsets(_ offsets: [DeviceID: ClockSpan], from sender: DeviceID, at arrival: Date) {
        if let mine = offsets[device] {
            clocks.learn(ClockBounds(lower: -Double(mine.upper) / 1_000, upper: -Double(mine.lower) / 1_000, sampledAt: arrival), for: sender, at: arrival)
        }
        guard let onSender = clocks[sender] else { return }
        for (author, hop) in offsets where author != device && author != sender {
            clocks.learn(onSender.composed(with: hop.bounds(at: arrival)), for: author, at: arrival)
        }
    }

    /// When this device had a point, by its own clock, and how far that could be out: `nil`
    /// when nothing on the way bounded it.
    private struct Had {
        var at: Date?
        var spread: TimeInterval
    }

    private func stamps(for events: [MatchEvent], had: (MatchEvent) -> Had?) -> [Stamp]? {
        guard !actsAsOlderBuild else { return nil }
        let stamps = events.enumerated().compactMap { index, event -> Stamp? in
            guard let tap = event.at, let had = had(event) else { return nil }
            guard let at = had.at else { return Stamp(index: index) }
            return Stamp(
                index: index, sinceTap: Int((at.timeIntervalSince(tap) * 1_000).rounded()),
                spread: Int((had.spread * 1_000).rounded(.up))
            )
        }
        return stamps.isEmpty ? nil : stamps
    }

    /// `sender`'s stamps, read on this device's clock through what it knows of the sender's.
    private func had(_ stamps: [Stamp]?, in events: [MatchEvent], from sender: DeviceID?) -> [EventID: Had] {
        guard let stamps, !actsAsOlderBuild else { return [:] }
        let arrival = now()
        let bounds = sender.flatMap { olderDevices.contains($0) ? nil : clocks[$0]?.aged(at: arrival) }
        var had: [EventID: Had] = [:]
        for stamp in stamps where events.indices.contains(stamp.index) {
            let event = events[stamp.index]
            guard let tap = event.at else { continue }
            guard let sinceTap = stamp.sinceTap, let bounds else {
                had[event.id] = Had(at: nil, spread: 0)
                continue
            }
            let onSender = tap.addingTimeInterval(TimeInterval(sinceTap) / 1_000)
            had[event.id] = Had(at: onSender.addingTimeInterval(-bounds.estimate), spread: TimeInterval(stamp.spread) / 1_000 + bounds.halfWidth)
        }
        return had
    }

    /// How long after this device had a point, by `had`, it arrived: unknown past FR-006's tenth.
    private func delay(since had: Had, arrivedAt arrival: Date) -> TimeInterval? {
        guard let at = had.at, had.spread + ClockBounds.rounding <= ClockBounds.budget else { return nil }
        if let jumped = clockChangedAt, arrival.timeIntervalSince(jumped) < 60, arrival >= jumped { return nil }
        return arrival.timeIntervalSince(at)
    }

    /// The part of the way FR-010 or FR-010a judges, for a point that arrived here, where it is
    /// not from the tap. Notes what this device passes on as it goes.
    private func leg(
        of event: MatchEvent, tapDelay latency: TimeInterval?, had: Had?, arrivedAt arrival: Date, from packet: InboundPacket
    ) -> LinkRecordEntry.Leg? {
        if stampedSession != log.sessionID {
            stampedSession = log.sessionID
            linkStamps = [:]
            hadAt = [:]
        }
        guard packet.isFromPairedDevice else {
            if keepsHistory { hadAt[event.id] = arrival }
            guard let had else { return nil }
            linkStamps[event.id] = had
            return .link(delay(since: had, arrivedAt: arrival))
        }
        if keepsHistory {
            if event.id.device == pairedDevice { linkStamps[event.id] = Had(at: arrival, spread: 0) }
            return nil
        }
        if event.id.device == pairedDevice { return .hop(latency) }
        return .hop(had.flatMap { delay(since: $0, arrivedAt: arrival) })
    }

    /// How long after its tap `event` arrived from `sender`, and whether an unknown answer is
    /// down to a 1.1 device on the way.
    private func delay(of event: MatchEvent, arrivedAt arrival: Date, from sender: DeviceID?) -> (latency: TimeInterval?, older: Bool) {
        guard let at = event.at, let sender else { return (nil, false) }
        let author = event.id.device
        let older = olderDevices.contains(sender) || olderDevices.contains(author)
        if let jumped = clockChangedAt, arrival.timeIntervalSince(jumped) < 60, arrival >= jumped { return (nil, false) }
        let latency = clocks[author]?.delay(arrivedAt: arrival, tappedAt: at)
        return (latency, latency == nil && older)
    }

    /// Tests only: what this device knows of `other`'s clock.
    func knownClock(of other: DeviceID) -> ClockBounds? { clocks[other] }

    /// This device's clock jumped: nothing it knew of other clocks holds any more.
    func clockChanged() {
        clocks.forget()
        clockChangedAt = now()
    }

    /// Every link to the device at the far end of `link`, itself included.
    private func links(to link: LinkID) -> [LinkID] {
        guard let owner = farEnds[link] else { return [link] }
        return farEnds.compactMap { $0.value == owner ? $0.key : nil }
    }

    private func held(on link: LinkID) -> VersionVector? {
        heldSession == log.sessionID ? heldOnLink[link] : nil
    }

    private func heldBesideLinks(in session: UUID) -> VersionVector? {
        heldSession == session ? heldBesideLinks : nil
    }

    private func learn(_ vector: VersionVector, on link: LinkID) {
        startHolding()
        heldOnLink[link] = heldOnLink[link]?.merging(vector) ?? vector
    }

    /// What anybody holds is of one session, and a new one starts it over.
    private func startHolding() {
        guard heldSession != log.sessionID else { return }
        heldSession = log.sessionID
        heldOnLink = [:]
        heldBesideLinks = nil
    }

    /// What the phone on `link` is known to lack here, besides what is on its way to it. Nothing for
    /// one that has not said what it holds: it says so as its link comes up.
    private func lacking(on link: LinkID) -> [MatchEvent] {
        guard let held = held(on: link) else { return [] }
        let underway = delivering[link] ?? []
        return log.events(missingRelativeTo: held).filter { !underway.contains($0.id) }
    }

    private var isAnyLinkBehind: Bool {
        transport.links.contains { !lacking(on: $0).isEmpty }
    }

    /// WatchConnectivity does not promise to call back. A reply that never arrives would
    /// otherwise leave `isFlushing` set for the life of the app and wedge the outbox
    /// permanently — which looks exactly like one-way sync.
    ///
    /// Not a task group: a group waits for every child before it returns, and a send parked
    /// on a continuation the framework never resumes cannot see that it was cancelled. The
    /// send is left to finish on its own instead, and whatever it comes back with is dropped.
    private func sendLive(_ payload: Data) async -> Data? {
        let transport = transport
        return await answer { await transport.sendLive(payload) }
    }

    private func sendLiveBesideLinks(_ payload: Data) async -> Data? {
        let transport = transport
        return await answer { await transport.sendLiveBesideLinks(payload) }
    }

    private func sendLive(_ payload: Data, on link: LinkID) async -> Data? {
        let transport = transport
        return await answer { await transport.sendLive(payload, on: link) }
    }

    /// Tells every phone on a link that this match is no longer shared, and is done once each has
    /// said it heard or `patience` is up. Said to the links up now, before anything turns them round.
    public func sayStoppedSharing(within patience: Duration = .seconds(2), reason: SharingStopReason = .host) -> Task<Void, Never> {
        let notice = encode(.sharingStopped(sessionID: log.sessionID, reason: reason))
        let links = transport.links
        let (transport, sleep) = (transport, sleep)
        return Task {
            await withTaskGroup(of: Void.self) { group in
                for link in links {
                    group.addTask {
                        _ = await Self.answer(within: patience, sleep: sleep) { await transport.sendLive(notice, on: link) }
                    }
                }
            }
        }
    }

    private func answer(_ send: @escaping @Sendable () async -> Data?) async -> Data? {
        await Self.answer(within: sendTimeout, sleep: sleep, send)
    }

    private nonisolated static func answer(
        within timeout: Duration, sleep: @escaping @Sendable (Duration) async -> Void,
        _ send: @escaping @Sendable () async -> Data?
    ) async -> Data? {
        await withCheckedContinuation { continuation in
            let once = ResumeOnce(continuation)
            Task { once.resume(await send()) }
            Task {
                await sleep(timeout)
                once.resume(nil)
            }
        }
    }

    private func handle(_ packet: InboundPacket) {
        guard let wire = try? Wire.decode(packet.payload) else {
            // Always answer, so a peer awaiting a reply can never hang on bad input.
            packet.reply?(encode(ownHello))
            return
        }
        // Off the host's match and only saying so: nothing it sends now is for this device.
        if isSayingGoodbye, !packet.isFromPairedDevice {
            packet.reply?(encode(ownHello))
            return
        }
        if refusesAsNeedingUpdate, role == .host, case .hello = wire, let link = packet.link, !packet.isFromPairedDevice {
            packet.reply?(encode(.needsUpdate(sessionID: log.sessionID)))
            return transport.refuse(link)
        }
        if let link = packet.link, !packet.isFromPairedDevice, let speaks = refusedForNeed[link] {
            packet.reply?(encode(refusal(speaks: speaks)))
            return
        }
        if role == .host, case .hello(_, _, let sender, _, let speaks) = wire, let link = packet.link,
           !packet.isFromPairedDevice, (speaks ?? 1) < protocolNeeded {
            packet.reply?(encode(refusal(speaks: speaks ?? 1)))
            refusedLinks.insert(link)
            refusedForNeed[link] = speaks ?? 1
            transport.refuse(link)
            recorder?.note(.refused(.needsUpdate), on: .guest(sender ?? DeviceID(link.raw)), in: log.sessionID)
            return
        }
        guard noteParticipant(wire, from: packet) else {
            packet.reply?(encode(.noRoom(sessionID: log.sessionID, limit: guestLimit)))
            if let link = packet.link {
                transport.refuse(link)
                var sender: DeviceID?
                if case .hello(_, _, let named, _, _) = wire { sender = named }
                recorder?.note(.refused(.noRoom), on: .guest(sender ?? DeviceID(link.raw)), in: log.sessionID)
            }
            return
        }

        switch wire {
        case .hello(let sessionID, let vector, let sender, _, let sharingProtocol):
            // The first word on a link names who is on the far end of it.
            if let link = packet.link, !packet.isFromPairedDevice, farEnds[link] == nil {
                let owner = sender ?? DeviceID(link.raw)
                farEnds[link] = owner
                linkRadios[link] = transport.radio(of: link)
                if role != .host { hostDevice = owner }
                recorder?.note(.proven, on: farLink(owner), in: sessionID, radios: linkRadios[link].map { [$0] })
            }
            if let sender, sender != device {
                let heard = sharingProtocol ?? 1
                if peerProtocols[sender] != heard {
                    peerProtocols[sender] = heard
                    if packet.isFromPairedDevice { persist() }
                }
                if sharingProtocol == nil {
                    olderDevices.insert(sender)
                    currentDevices.remove(sender)
                } else {
                    olderDevices.remove(sender)
                    currentDevices.insert(sender)
                }
            }
            // Only the pair's: a stranger's phone is somebody else by definition, and on a
            // watch every packet arrives through its own phone anyway.
            if packet.isFromPairedDevice, let sender, sender != device, sender != pairedDevice {
                pairedDevice = sender
                persist()
            }
            if packet.isFromPairedDevice { updatePairHold() }
            // The pair coming back is what these are said again for. Every other phone's hello
            // repeated them to this one's own watch, and onto its queue whenever it was slow.
            if packet.isFromPairedDevice {
                sharePresets()
                shareDisplay()
                shareHaptics()
                shareAppearance()
                shareRoleOnReconnect()
                shareAccess()
                shareWorkoutOnReconnect()
                shareStandbyOnReconnect()
            }
            guard !retired.contains(sessionID) else {
                return announceRetirement(of: sessionID, to: packet)
            }
            guard sessionID == log.sessionID else { return requestSnapshot(packet) }
            arrive(on: sessionID, from: packet)
            if packet.isFromPairedDevice, pairNeedsUpdate { return packet.reply?(encode(ownHello)) ?? () }
            packet.reply?(encode(.events(sessionID: log.sessionID, events: log.events(missingRelativeTo: vector))))
            if let link = packet.link, !packet.isFromPairedDevice {
                // Answered with everything it lacked, so it holds at least everything here too.
                learn(packet.reply == nil ? vector : vector.merging(log.coverage), on: link)
            }

        case .events(let sessionID, let events, let offsets, let stamps):
            if retired.contains(sessionID) {
                guard let ended = overturnedEnding(of: sessionID, by: events) else {
                    return announceRetirement(of: sessionID, to: packet)
                }
                pickBackUp(ended)
            }
            guard sessionID == log.sessionID else { return requestSnapshot(packet) }
            arrive(on: sessionID, from: packet)
            if let link = packet.link, !packet.isFromPairedDevice {
                for sibling in links(to: link) {
                    guard let held = held(on: sibling) else { continue }
                    heldOnLink[sibling] = held.extended(by: events.map(\.id))
                }
            }
            relay(events, from: packet, offsets: offsets, stamps: stamps)
            packet.reply?(encode(ownHello))

        case .retired(let sessionID, let archive, let farewell):
            // Only ever our own live session, and only once: concluding puts it in the
            // retired list here too, so a second notice is a no-op rather than a volley.
            if sessionID == log.sessionID, !log.isEmpty, !retired.contains(sessionID) {
                // Everything the other end had when it ended, merged rather than obeyed: the
                // log says whether the match is over. That is what lets a guest's copy that
                // won the match out of earshot end it here too — the winning point is in
                // there — while a guest that merely retired its copy ends nothing.
                if let farewell, farewell.sessionID == sessionID {
                    relay(farewell.ordered, from: packet)
                }
                // Still in play after that, so the ending has to be said. The same path the
                // `.finish` event would have taken, so the match is archived and the result
                // shown rather than quietly dropped. Only an ending from whoever may end the
                // match counts: a host hears it from its own watch, a guest from the host — and
                // never from its own watch, whose copy ending alone ends nothing of the host's.
                let isTheMatchsToEnd = packet.isFromPairedDevice ? canEndSession : role != .host
                if sessionID == log.sessionID, !log.isEmpty, isTheMatchsToEnd {
                    record(.finish(archive: archive))
                }
            }
            packet.reply?(encode(ownHello))

        case .presets(let incoming):
            let merged = presets.adopting(incoming)
            if merged != presets { apply(merged, publish: false) }
            packet.reply?(encode(ownHello))

        case .role(let incoming):
            let heldBefore = (pairedRole, leftSessionID, counterpartLeftSessionID)
            pairedRole = incoming
            defer {
                if heldBefore != (pairedRole, leftSessionID, counterpartLeftSessionID) { persist() }
            }
            // A role on its own says the pair is on something else now: ask what, rather than
            // wait for its next snapshot or point to say.
            if packet.isFromPairedDevice, incoming != heldBefore.0 {
                if incoming != .guest { pairsSharedMatch = nil }
                Task { await synchronise() }
            }
            // Dropping a session says solo, so this is the pair confirming it is off the one
            // left here. Until then it may still be pushing that session back; from now on
            // the only way it can hold that session is by having walked back in. This reads
            // solo as a drop because nothing else from a watch says it: `shareRoleOnReconnect`
            // keeps quiet about solo, and a watch never hosts.
            if incoming == .solo, let left = leftSessionID {
                leftSessionID = nil
                counterpartLeftSessionID = left
            }
            // The phone holds the whistle, so nothing this end left was a match it could step
            // off. A Leave taken on a role the watch had wrong is undone by this, or the watch
            // would refuse the phone's own match for the rest of it.
            if incoming == .host {
                leftSessionID = nil
                counterpartLeftSessionID = nil
            }
            // The phone walked back in — but only as the durable queue says it, which is the one
            // channel in step with the Leave: it carried the notice too. A live guest can be one
            // sent before the Leave that overtook it, and neither counts while this end's own
            // Leave is unconfirmed. Whatever came on the way back was refused, so ask for it.
            if incoming == .guest, packet.reply == nil, counterpartLeftSessionID != nil {
                counterpartLeftSessionID = nil
                Task { await synchronise() }
            }
            packet.reply?(encode(ownHello))

        case .left(let sessionID):
            // Only ever from this device's own phone or watch — the shared scope does not
            // carry it — so the one match it can name is the one mirrored from there. A host
            // is not taken off its own match: that is ending it, and a watch cannot do that.
            // Between matches the two halves hold empty logs of their own, so a guest waiting
            // for the next match goes with its watch whatever the notice names.
            if packet.isFromPairedDevice, role == .guest, log.isEmpty, !isJoining {
                onLeft?()
                counterpartLeftSessionID = sessionID
                dropSession()
            } else if sessionID == log.sessionID, !log.isEmpty {
                if role == .host || isThePairsOwn(log, strictly: true) {
                    // The watch has already dropped its copy on a role it had wrong: a Leave
                    // names somebody else's match, and this one is not. Told who holds the
                    // whistle, it lets go of the refusal, and is then handed the match back.
                    shareRole()
                    offerOurSession()
                } else {
                    // Links first: what the store says on its way off is for its own watch, and
                    // said to the host it would hand the whole match out to everybody again.
                    onLeft?()
                    counterpartLeftSessionID = sessionID
                    dropSession()
                }
            }
            packet.reply?(encode(ownHello))

        case .display(let incoming):
            let merged = display.adopting(incoming)
            if merged != display { apply(merged, publish: false) }
            packet.reply?(encode(ownHello))

        case .haptics(let incoming):
            let merged = haptics.adopting(incoming)
            if merged != haptics {
                apply(merged, publish: false)
                identifyAsMe()
            }
            packet.reply?(encode(ownHello))

        case .appearance(let incoming):
            let merged = appearance.adopting(incoming)
            if merged != appearance { apply(merged, publish: false) }
            packet.reply?(encode(ownHello))

        case .workout(var signal):
            // A finished workout is filed here because the watch that recorded it keeps no
            // history. Under its own id, so at-least-once delivery lands as exactly-once on
            // disk. Everything else is somebody's live state, and belongs to whoever asked.
            if keepsHistory {
                switch signal {
                case .finished(var record):
                    // The queued copy lands after the live one, and may land after a rating
                    // given on this phone that the watch has no way of repeating. Passed on
                    // as filed, so nothing asks for a rating it already has.
                    if record.effort == nil { record.effort = store?.workout(record.id)?.effort }
                    try? store?.archive(record)
                    signal = .finished(record)
                case .series(let series): try? store?.archive(series)
                case .rated(let id, let effort):
                    if var record = store?.workout(id) {
                        record.effort = effort
                        try? store?.archive(record)
                    }
                case .stop, .pause, .resume, .running, .paused, .idle, .skipped: break
                }
            }
            onWorkout?(signal)
            packet.reply?(encode(ownHello))

        case .displaced(let lost):
            if packet.isFromPairedDevice { keep(lost, handedOverBy: .displacement) }
            packet.reply?(encode(ownHello))

        case .access(let incoming):
            take(incoming, from: packet)
            packet.reply?(encode(ownHello))

        case .guestCard(let card):
            guard role == .host, !packet.isFromPairedDevice, card.device != device else {
                packet.reply?(encode(ownHello))
                return
            }
            if card.leaving == true {
                participants.remove(card.device)
                guests.removeAll { $0.device == card.device }
                if let link = packet.link {
                    departedLinks.insert(link)
                    linkOwners[link] = nil
                }
                persist()
                onParticipantsChanged?()
                packet.reply?(encode(ownHello))
                return
            }
            // A watch speaking for its phone is that guest, already listed by the phone.
            if card.pairedTo == nil {
                if let index = guests.firstIndex(where: { $0.device == card.device }) {
                    if guests[index] != card {
                        guests[index] = card
                        persist()
                    }
                } else {
                    guests.append(card)
                    persist()
                }
            }
            // The reply is the only way to answer one phone alone, and a new one knows nothing yet.
            if let accessTable, let reply = packet.reply {
                reply(encode(.access(accessTable)))
            } else {
                packet.reply?(encode(ownHello))
                shareAccess()
            }

        case .sharingStopped(let sessionID, let reason):
            // The host letting everybody go, and saying so first. Kept in History as it stood,
            // as a Leave keeps it, and the watch on the same wrist goes with it. Between matches
            // the host's empty log and this one's have ids of their own, so a guest waiting for
            // the next match takes it whatever it names: only its host's links reach it.
            let holdsTheMatch = sessionID == log.sessionID && !log.isEmpty && !canEndSession
            let isWaiting = role == .guest && log.isEmpty && !isJoining
            if !packet.isFromPairedDevice, holdsTheMatch || isWaiting {
                onStoppedByHost?(reason)
                leaveSharedSession()
            }
            packet.reply?(encode(ownHello))

        case .noRoom(_, let limit):
            if !packet.isFromPairedDevice, isJoining || role == .guest {
                noRoomLimit = limit
                onRefused?(.noRoom)
            }
            packet.reply?(encode(ownHello))

        case .needsUpdate:
            // Sent by no host yet: a later breaking change will, and it is said on the screen.
            if !packet.isFromPairedDevice, isJoining || role == .guest { onRefused?(.needsUpdate) }
            packet.reply?(encode(ownHello))

        case .clock(let reading):
            guard reading == nil else { return }
            clockQuestionsHeard += 1
            packet.reply?(encode(.clock(reading: now())))

        case .sharing(let signal):
            // Only ever from the device in the same pocket — the scope drops this case before
            // it can reach anybody else — but said out loud here too, because acting on a
            // stranger's `.join` would be joining a match on their say-so.
            if packet.isFromPairedDevice {
                hearThePair(signal)
                onSharing?(signal)
            }
            packet.reply?(encode(ownHello))

        case .snapshot(let incoming, let pairRole, let access, let stamps):
            if packet.isFromPairedDevice, let pairRole { heardThePairIsOn(incoming, as: pairRole) }
            if retired.contains(incoming.sessionID) {
                guard let ended = overturnedEnding(of: incoming.sessionID, by: incoming.ordered) else {
                    return announceRetirement(of: incoming.sessionID, to: packet)
                }
                pickBackUp(ended)
                arrive(on: ended.sessionID, from: packet)
                relay(incoming.ordered, from: packet, stamps: packet.isFromPairedDevice ? stamps : nil)
            } else if incoming.isEmpty {
                // A peer that has not started anything yet is not a competing session, but
                // it does need ours — and it cannot ask for it, since the reply it would
                // ask down is the one it just used to tell us it has nothing. Live as well
                // as queued: the queue reaches only this device's own watch, and a phone
                // saying this over Bluetooth would otherwise wait for its next hello, which
                // is its next unlock. Not while joining, though: that nothing is the host
                // between matches, and what this end holds is not what it went looking for.
                if isJoining, log.isEmpty, !packet.isFromPairedDevice, let access {
                    joinedBetweenMatches(access: access, from: packet)
                }
                offerOurSession(live: !isJoining)
            } else if isJoining, !packet.isFromPairedDevice {
                if incoming.sessionID == joinRefuses {
                    // The match this device is walking away from, still in flight.
                } else if incoming.sessionID == log.sessionID {
                    // Already holding the match that was asked for — back from a relaunch,
                    // or handed it before the code was typed. Taken up rather than adopted:
                    // adopting would file the live match to History as displaced and drop
                    // whatever was scored here while out of reach.
                    arrive(on: incoming.sessionID, from: packet)
                    relay(incoming.ordered, from: packet, stamps: packet.isFromPairedDevice ? stamps : nil)
                } else {
                    // A code was typed, so this is the session that was asked for, whatever
                    // the clocks say about which of the two was started more recently — and
                    // even if there is nothing here to weigh it against. Unless it is this
                    // device's own watch talking, which repeats what is already here and
                    // offers nothing.
                    let steppedOff = log.sessionID
                    let wasShared = !log.isEmpty && (role == .guest || pairedRole == .guest)
                    let hadHostName = hostName
                    adopt(incoming, publishing: false)
                    // Filed all the same, but nobody needs telling: the code was typed to get here.
                    replacedSessionTitle = nil
                    role = .guest
                    isJoining = false
                    joinRefuses = nil
                    accessTable = access
                    betweenMatches.matchBegan()
                    forgetLeaving(log.sessionID)
                    shareRole()
                    shareAccess()
                    // Off the last shared match, for the watch on the same wrist too.
                    if wasShared {
                        leftSessionID = steppedOff
                        tellThePairItLeft(steppedOff)
                    }
                    persist()
                    if hostName != hadHostName { onHostNameChanged?() }
                    // The watch weighs this against its own match by the role it carries.
                    publishSnapshot(force: true)
                    announceJoined()
                }
            } else if incoming.sessionID == leftSessionID, !isThePairsOwnFromThePair(incoming, packet) {
                // Stepped off this one on purpose. Whoever is still on it is not being
                // refused — nothing is retired — only not taken up again.
            } else if incoming.sessionID == counterpartLeftSessionID, !isThePairsOwnFromThePair(incoming, packet) {
                // Off this one as a pair, and neither the host's link nor the pair's own
                // packets in flight can be trusted to have caught up.
            } else if log.isEmpty, role == .host, !packet.isFromPairedDevice, !takesBackOneOfOurs(incoming) {
                // A host between matches keeps its code, and the phones dialling in bring whatever
                // they have on. That is theirs: the only match a guest can hand a host is the
                // host's own, taken back.
            } else if log.isEmpty, joinCalledOff, !packet.isFromPairedDevice {
                // The host's answer to a join this end has already called off: taken as a
                // hand-off it would sit here as a match of its own that nobody scores with, under
                // the "not found" just said.
            } else if log.isEmpty {
                joinCalledOff = false
                log = incoming
                forgetLeaving(incoming.sessionID)
                // An empty guest is handed the host's next match; that is the code lasting
                // an evening. A match its own watch started is the pair stepping off the shared
                // one — or the phone would be a guest on a match nobody hosts, unable to end it
                // and offered a Leave that throws it away. But the watch also hands on the
                // host's: a result it took back, or the next match it heard standing in.
                let steppingOff = role == .guest && packet.isFromPairedDevice && !isJoining
                    && isThePairsOwn(incoming)
                if steppingOff {
                    role = .solo
                    shareRole()
                }
                refresh()
                if steppingOff {
                    onLeft?()
                } else {
                    publishSnapshot(force: true)
                    if role == .guest, packet.isFromPairedDevice, !isJoining { offerOurSession(live: true) }
                    // The host's next match on a code kept all evening, or on a watch standing in
                    // for its phone. A watch with a link of its own may hear it first and hand it
                    // to its phone, which announces it all the same.
                    let fromTheHost = !packet.isFromPairedDevice || (keepsHistory && !isThePairsOwn(incoming))
                    let isTheHostsNext = fromTheHost && !isJoining && incoming.takesBack == nil
                        && (role == .guest || (!keepsHistory && pairedRole == .guest))
                    if isTheHostsNext {
                        reidentify()
                        announceTheHostsNextMatch(incoming.sessionID)
                    }
                }
            } else if incoming.sessionID == log.sessionID {
                arrive(on: incoming.sessionID, from: packet)
                relay(incoming.ordered, from: packet, stamps: packet.isFromPairedDevice ? stamps : nil)
            } else if packet.isFromPairedDevice, pairedRole == .host {
                // A host is never taken over, so the watch on the same wrist is the one that
                // gives way, whatever it thought it was on.
                follow(incoming)
            } else if role == .guest, packet.isFromPairedDevice, pairedRole == .guest {
                // Both of the pair joined something. Each refusing the other would have them
                // pushing sessions at each other for ever, so the clock settles it.
                if incoming.createdAt > log.createdAt {
                    follow(incoming)
                } else if incoming.createdAt < log.createdAt {
                    offerOurSession()
                    if packet.isFromPairedDevice { keep(incoming, handedOverBy: .refusedEnding) }
                }
            } else if role == .guest, !packet.isFromPairedDevice, let ended = untakenTakeBack() {
                // The point that won it was taken back here after the host had already moved on,
                // so the host never took the reopened match up and never will. The match ended as
                // it ended; the host's next one is where this guest belongs.
                giveUpTakingBack(ended)
                log = incoming
                outbox = Outbox()
                refresh()
                publishSnapshot(force: true)
            } else if role != .solo {
                // A host is never taken over. The people in front of it are playing this
                // match, and a phone that happened to start one a moment ago is not. Nor is a
                // guest: it chose its match by code, and the only thing left to offer it
                // another is its own watch, still holding what the phone had before.
                offerOurSession()
                if packet.isFromPairedDevice { keep(incoming, handedOverBy: .refusedEnding) }
            } else if packet.isFromPairedDevice, pairedRole == .guest {
                // The phone this is paired to joined somebody else's match. Whatever it holds
                // is that match, and it is not this end's to weigh against the clock.
                adopt(incoming)
            } else if incoming.createdAt > log.createdAt {
                adopt(incoming)
            } else if incoming.createdAt < log.createdAt {
                // Ours is the newer session and wins. Only the strictly newer one offers,
                // so two devices can never sit pushing sessions at each other.
                offerOurSession()
                if packet.isFromPairedDevice { keep(incoming, handedOverBy: .refusedEnding) }
            }
            // With the match, so a guest is never on it without the host's say on what it may do.
            // Only to fill in or bring up to date: a kept snapshot can be older than a list from a
            // later share, which only `.access` replaces.
            if let access, log.sessionID == incoming.sessionID, accessTable.map({ $0.id == access.id }) ?? true {
                take(access, from: packet)
            }
            packet.reply?(encode(ownHello))
        }
    }

    /// Merges what a peer sent and passes on whatever was new.
    ///
    /// Where there are several peers this device is the road between them, so an event that
    /// arrives here has to go back out as though it had been scored here — otherwise a point
    /// tapped on one phone reaches this one and stops dead. Only the genuinely new ones are
    /// passed on, so two devices cannot volley the same event back and forth for ever.
    /// Joining is an explicit act, so it has to conclude even when this device already
    /// happens to be on the session it asked for.
    ///
    /// A phone with nothing on it is handed a peer's match automatically — that is how the
    /// pair has always worked — so a guest can arrive already holding the right session and
    /// never be told anything about it. Without this it would go on holding the whistle for
    /// a match that belongs to whoever started it.
    ///
    /// The one voice that does not count is this device's own watch. It is on the same match
    /// the phone is, so the first answer to a join is always its, naming the session already on
    /// screen — and taking that as the host's would end the join on a stranger's behalf.
    private func arrive(on sessionID: UUID, from packet: InboundPacket) {
        guard isJoining, !packet.isFromPairedDevice, sessionID == log.sessionID, sessionID != joinRefuses,
              !log.isEmpty else { return }
        isJoining = false
        joinRefuses = nil
        role = .guest
        forgetLeaving(sessionID)
        persist()
        shareRole()
        shareAccess()
        publishSnapshot(force: true)
        announceJoined()
    }

    /// Walked back in by code, so whatever said this match was left no longer does.
    private func forgetLeaving(_ session: UUID) {
        if leftSessionID == session { leftSessionID = nil }
        if counterpartLeftSessionID == session { counterpartLeftSessionID = nil }
    }

    private func relay(_ incoming: [MatchEvent], from packet: InboundPacket, offsets: [DeviceID: ClockSpan]? = nil, stamps: [Stamp]? = nil) {
        if packet.link != nil { echoesHeard += incoming.count { $0.id.device == device } }
        let arrival = now()
        let sender = packet.isFromPairedDevice ? pairedDevice : packet.link.flatMap { farEnds[$0] }
        if let offsets, let sender { learnOffsets(offsets, from: sender, at: arrival) }
        let fresh = incoming.filter { log.events[$0.id] == nil }
        let had = had(stamps, in: incoming, from: sender)
        let before = state
        let session = log.sessionID
        guard log.merge(fresh) else { return }
        if fresh.count > 1 { recorder?.note(.caughtUp(events: fresh.count), on: source(of: packet), in: session) }
        for event in fresh {
            guard case .point = event.kind else { continue }
            let (latency, older) = delay(of: event, arrivedAt: arrival, from: sender)
            let leg = leg(of: event, tapDelay: latency, had: had[event.id], arrivedAt: arrival, from: packet)
            recorder?.note(
                .pointArrived(latency: latency), on: source(of: packet), in: session,
                radios: radios(of: packet), detail: older ? "older" : nil, leg: leg
            )
        }
        let overruled = packet.isFromPairedDevice ? [] : overrule(endingsIn: fresh)
        outbox.enqueue(contentsOf: fresh + overruled)
        push(fresh + overruled, in: session, from: packet.link)
        // Only what was genuinely new, so the same point arriving over both radios is
        // mentioned once, and the board as it stands before this device redraws it.
        let after = SessionReducer.state(of: log)
        refresh(to: after)
        announce(fresh, before: before, after: after, session: session)
        // The snapshot channel too, exactly as a tap made here would. It is the one channel a
        // watch that was not reachable reads the moment it wakes; without it a point scored
        // on somebody else's phone reached this device's own watch only when the durable
        // queue got round to it, while this device's own points were there straight away.
        publishSnapshot(force: false)
        // Something new arrived over the top of something missing: a push this device never
        // got, acknowledged on the sender's behalf by a peer that did. Nothing is coming to
        // fill it unprompted, so ask now rather than wait for the next reconnect.
        if log.coverage != log.vector { Task { await askWhatIsMissing() } }
    }

    private enum Handover {
        /// The watch let go of it for another match.
        case displacement
        /// Offered by the watch and refused here as the older, having already ended there.
        case refusedEnding
    }

    /// Files a match the watch played and no longer has, since the watch keeps no history. Retired
    /// here too, so a copy the watch sent before it let go is not taken up as live.
    private func keep(_ lost: MatchLog, handedOverBy handover: Handover) {
        guard keepsHistory, !lost.isEmpty, lost.sessionID != log.sessionID, !retired.contains(lost.sessionID),
              let state = SessionReducer.state(of: lost) else { return }
        let archive: Bool = lost.effectiveEvents.reversed().lazy.compactMap { event -> Bool? in
            if case .finish(let archive) = event.kind { archive } else { nil }
        }.first ?? true
        switch handover {
        case .displacement:
            guard lost.hasProgress, store?.historyRecord(lost.sessionID) == nil else { break }
            file(state, from: lost)
        case .refusedEnding:
            guard state.isFinished else { return }
            if state.hasResults, archive { file(state, from: lost) }
        }
        retired.append(lost.sessionID)
        if !archive { discarded.append(lost.sessionID) }
        if retired.count > 20 { retired.removeFirst(retired.count - 20) }
        discarded.removeAll { !retired.contains($0) }
        persist()
    }

    /// A shared match ends where it belongs. A Finish from anybody else's phone — a build that let
    /// a guest end it, or a watch that took the host's match for its own — is taken back here
    /// before it can end anything, and the taking back goes out to everybody who has it.
    private func overrule(endingsIn fresh: [MatchEvent]) -> [MatchEvent] {
        guard role == .host else { return [] }
        return fresh.compactMap { event in
            guard case .finish = event.kind, event.id.device != device, event.id.device != pairedDevice else { return nil }
            return log.append(.undo(event.id), from: device, at: MatchEvent.stamp(now()))
        }
    }

    /// Replaces the local session with the peer's. Anything already scored locally is
    /// archived first, so a session is never silently destroyed.
    ///
    /// `publishing` false for a join, which says it once the role and the host's list are in.
    private func adopt(_ incoming: MatchLog, publishing: Bool = true) {
        if keepsHistory, log.hasProgress, let state = SessionReducer.state(of: log) {
            file(state, from: log)
            replacedSessionTitle = state.title
        } else if !keepsHistory, log.hasProgress {
            // Somebody else's history, then: the phone's.
            transport.queue(encode(.displaced(log)))
        }
        log = incoming
        outbox = Outbox()
        refresh()
        // Nothing else says so. A watch holding nothing would otherwise learn of the match
        // the phone just joined only from the next point scored on it.
        if publishing { publishSnapshot(force: true) }
    }

    /// Started by this phone or its watch rather than handed on from somebody else's: no event in
    /// it is anybody else's, and it is not a result taken back. With the other half not yet
    /// known, a match with one author besides this device is read as that half's.
    ///
    /// `strictly` refuses to guess: only a known other half counts.
    private func isThePairsOwn(_ incoming: MatchLog, strictly: Bool = false) -> Bool {
        guard !incoming.isEmpty, incoming.takesBack == nil else { return false }
        let others = Set(incoming.events.keys.map(\.device)).subtracting([device])
        guard let pairedDevice else { return !strictly && others.count <= 1 }
        return others.isSubset(of: [pairedDevice])
    }

    /// The session a result was taken back from, while nobody but this pair has touched the match
    /// it was taken back into.
    private func untakenTakeBack() -> UUID? {
        guard let takenBack = log.takesBack, log.events.keys.allSatisfy({ isOurs($0.device) }) else { return nil }
        return takenBack
    }

    private func giveUpTakingBack(_ ended: UUID) {
        if keepsHistory, let farewell = farewells[ended], let state = SessionReducer.state(of: farewell) {
            file(state, from: farewell)
        }
        if !retired.contains(log.sessionID) { retired.append(log.sessionID) }
        if retired.count > 20 { retired.removeFirst(retired.count - 20) }
    }

    /// Nobody leaves their own match — they end it — so a Leave that names one was a mistake.
    private func isThePairsOwnFromThePair(_ incoming: MatchLog, _ packet: InboundPacket) -> Bool {
        packet.isFromPairedDevice && isThePairsOwn(incoming, strictly: true)
    }

    private func takesBackOneOfOurs(_ incoming: MatchLog) -> Bool {
        incoming.takesBack.flatMap(endedHere) != nil
    }

    /// The session that ended here which a take-back leads back to. A result taken back out of
    /// reach can be won and taken back again, and the match that reopens then names one this end
    /// never saw — but each reopened name follows from the last, so the chain can be walked on
    /// from whatever ended here. The nearest one, when more than one of them did.
    private func endedHere(_ takenBack: UUID) -> UUID? {
        let ended = Set(retired).union(farewells.keys)
        if ended.contains(takenBack) { return takenBack }
        var nearest: (session: UUID, steps: Int)?
        for session in ended {
            var reopened = session
            for steps in 1 ..< (nearest?.steps ?? 9) {
                reopened = Self.reopening(reopened)
                if reopened == takenBack {
                    nearest = (session, steps)
                    break
                }
            }
        }
        return nearest?.session
    }

    /// Takes the pair's match, and steps off whatever shared one this end was on.
    private func follow(_ incoming: MatchLog) {
        let wasShared = role != .solo
        role = .solo
        adopt(incoming)
        guard wasShared else { return }
        betweenMatches.sharingEnded()
        forgetSharing()
        shareRole()
        onLeft?()
    }

    /// Offered on every reconnect, so a watch that has never seen them catches up without
    /// anyone having to think about it.
    /// Tells this device's own watch, or its own phone, what the workout is doing.
    ///
    /// A finished one is queued as well as sent, deliberately: `sendLive` returns without
    /// doing anything at all when nothing is reachable, so leaning on its own durable
    /// fallback would drop exactly the case this exists for — a workout ended with the
    /// phone in a bag on the other side of the club. Losing it is not fatal even then, since
    /// Health has the real copy, but the list should not need the Health app to explain it.
    public func send(_ signal: WorkoutSignal) {
        switch signal {
        case .running, .paused, .idle:
            announcedWorkout = signal
        // A request is not a state. Saying one again on reconnect would ask a second time
        // for something already done.
        case .stop, .pause, .resume, .finished, .series, .rated, .skipped:
            break
        }
        let payload = encode(.workout(signal))
        // A statement about right now goes live only. Queued, `.stop` would land twenty
        // minutes late and end a workout started since; `.running` would switch a glyph back
        // on with nothing behind it. Only a finished workout, and how hard it was, is a fact
        // worth keeping.
        switch signal {
        case .finished, .series, .rated: transport.queue(payload)
        case .stop, .pause, .resume, .running, .paused, .idle, .skipped: break
        }
        Task { _ = await sendLive(payload) }
    }

    /// Passes a join between this device and the one in the same pocket: the code from the
    /// wrist, and how it is going back the other way.
    ///
    /// Live only. A request or a word on a join in progress goes stale: a `.join` queued and
    /// handed over twenty minutes later would go looking for a match that finished, and a
    /// `.searching` delivered after the fact would leave a watch spinning at a search nobody
    /// is running. If it did not arrive, there is nothing worth saying late. A `.standby` and a
    /// `.hostingStatus` are the exceptions: they say what is true now, so they are said again on
    /// reconnect.
    /// Answers whether it actually landed, which the other signals have no need of and this
    /// one does: a watch that asked and was not heard would otherwise sit watching a search
    /// nobody is running.
    @discardableResult
    public func send(_ signal: SharingSignal) async -> Bool {
        keepToSayAgain(signal)
        return await sendLive(encode(.sharing(stamped(signal)))) != nil
    }

    /// Queued as well as sent: what a watch whose app is not running has to find when it is.
    public func sendDurably(_ signal: SharingSignal) async {
        keepToSayAgain(signal)
        let payload = encode(.sharing(stamped(signal)))
        transport.queue(payload)
        _ = await sendLive(payload)
    }

    private func keepToSayAgain(_ signal: SharingSignal) {
        switch signal {
        case .standby: announcedStandby = signal
        case .hostingStatus: announcedHosting = signal
        case .join, .cancel, .startHosting, .stopHosting, .followPhone, .state, .hostStoppedSharing, .answered, .newMatch: break
        }
    }

    /// A standby is what is true when it goes, so it is dated then, replays included.
    private func stamped(_ signal: SharingSignal) -> SharingSignal {
        if case .state(.failed(.noRoom), nil) = signal, let noRoomLimit { return .state(.failed(.noRoom), limit: noRoomLimit) }
        guard case .standby(var standby?) = signal else { return signal }
        standby.issuedAt = now()
        return .standby(standby)
    }

    /// A watch whose app was ended has forgotten both, and the queue it was sent them on has
    /// long since been emptied.
    private func shareStandbyOnReconnect() {
        guard announcedStandby != nil || announcedHosting != nil else { return }
        // Read when they go, not when they were asked for: one said in between would be overtaken.
        Task {
            for signal in [announcedStandby, announcedHosting].compactMap(\.self) {
                _ = await sendLive(encode(.sharing(stamped(signal))))
            }
        }
    }

    /// Offered alongside the presets on reconnect. A workout signal is never queued, so a
    /// phone that has just come back has to be told again — and one that heard "running" and
    /// missed the ending has to be corrected, or its glyph stays on over nothing.
    private func shareWorkoutOnReconnect() {
        guard announcedWorkout != nil else { return }
        Task {
            guard let announcedWorkout else { return }
            _ = await sendLive(encode(.workout(announcedWorkout)))
        }
    }

    private func sharePresets() {
        guard !presets.isEmpty else { return }
        let payload = encode(.presets(presets))
        Task { _ = await sendLive(payload) }
    }

    /// Offered alongside the presets on reconnect, so the watch's flip button knows which
    /// way the phone is currently reading before it sends the opposite.
    /// Offered alongside the presets on reconnect, so a watch that has just woken knows
    /// whether the phone it is paired to is holding the whistle. Never solo: the counterpart
    /// reads solo as this end having dropped a session, and a reconnect is not that.
    private func shareRoleOnReconnect() {
        Task {
            guard role != .solo || roleIsUnsaid else { return }
            if await sendLive(encode(.role(role))) != nil, role == .solo { roleIsUnsaid = false }
        }
    }

    private func shareDisplay() {
        guard display.hasBeenSet else { return }
        let payload = encode(.display(display))
        Task { _ = await sendLive(payload) }
    }

    private func shareHaptics() {
        guard haptics.hasBeenSet else { return }
        let payload = encode(.haptics(haptics))
        Task { _ = await sendLive(payload) }
    }

    private func shareAppearance() {
        guard appearance.hasBeenSet else { return }
        let payload = encode(.appearance(appearance))
        Task { _ = await sendLive(payload) }
    }

    /// Hands our session to a counterpart that is not on it. The snapshot channel
    /// coalesces and the live one needs the counterpart awake, so the one thing that must
    /// not be missed — which session is being played — goes on the durable queue too.
    ///
    /// `live` sends it to whoever is connected as well. Only for a counterpart known to hold
    /// nothing: offered live to one holding a different match, two devices that each think
    /// theirs is the one would sit pushing sessions at each other for ever.
    /// The queue reaches only the pair, so only that copy says the role.
    private func offerOurSession(live: Bool = false) {
        guard !log.isEmpty else { return }
        transport.queue(snapshot())
        if live { Task { _ = await sendLive(snapshot(forThePair: false, withTheList: false)) } }
    }

    private func requestSnapshot(_ packet: InboundPacket) {
        if packet.isFromPairedDevice, pairNeedsUpdate { return packet.reply?(encode(ownHello)) ?? () }
        packet.reply?(snapshot(forThePair: packet.isFromPairedDevice))
    }

    /// The whole log, and for this device's own watch or phone the role it is held in: a watch
    /// that reads its phone is a guest takes the match without weighing the clocks. Nobody else
    /// is told the role, and over Bluetooth the bytes count: on a host answering seven guests at
    /// once, they were enough to hold the first point back.
    ///
    /// The host's list goes with it to everybody, and a guest's copy to its own watch or phone:
    /// what the match arrives in, the list arrives in too. Over Bluetooth that is only the answer
    /// to a hello, since the radio does not carry a published one. Not in a live offer, which goes
    /// to every link at once and, with seven joining, once for each of them.
    private func snapshot(forThePair: Bool = true, withTheList: Bool = true) -> Data {
        let access = (role == .host && withTheList) || (forThePair && role == .guest) ? accessTable : nil
        return encode(.snapshot(log, role: forThePair ? role : nil, access: access, stamps: forThePair ? recentStamps() : nil))
    }

    private func recentStamps() -> [Stamp]? {
        guard keepsHistory, stampedSession == log.sessionID else { return nil }
        let moment = now()
        return stamps(for: log.ordered) { event in
            hadAt[event.id].flatMap { moment.timeIntervalSince($0) <= 60 ? Had(at: $0, spread: 0) : nil }
        }
    }

    /// Put down before anything is weighed. Only a guest is acted on here: the other roles carry
    /// meaning about leaving that the role message alone is in step with.
    private func heardThePairIsOn(_ incoming: MatchLog, as pairRole: SessionRole) {
        pairsSharedMatch = pairRole == .guest && !incoming.isEmpty ? incoming.sessionID : nil
        guard pairRole == .guest, pairedRole != .guest else { return }
        pairedRole = .guest
        persist()
    }

    /// Tells the counterpart the session it is offering is over here.
    ///
    /// Pushed rather than only replied: the durable and snapshot channels both arrive with
    /// no reply handler, so answering only down the reply would leave the counterpart
    /// scoring into a session every packet of which we refuse — silently, and for good,
    /// since the retired list outlives a relaunch.
    private func announceRetirement(of sessionID: UUID, to packet: InboundPacket) {
        let notice = encode(.retired(
            sessionID: sessionID, archive: !discarded.contains(sessionID), farewell: farewells[sessionID]
        ))
        if let reply = packet.reply {
            reply(notice)
        } else if canEndSession {
            // Refusing a packet is not the same as ending a match, and a push has no
            // addressee: a guest doing this — or a watch following one — would tell everybody
            // the host's match was over.
            transport.queue(notice)
            Task { _ = await sendLive(notice) }
        }
    }

    /// The log this end ended on, when what just arrived for that match means it did not end.
    ///
    /// A copy can finish on its own — the winning point scored out of earshot while somebody
    /// else took back the point before it — and together the two are still in play. Whoever the
    /// match belongs to plays on, and this end, holding its own copy's ending as final, refused
    /// the match for good and answered every point with a notice of an ending nobody else had.
    ///
    /// Never for the end the match belongs to, whose ending is the match's; and only onto
    /// nothing, so it never displaces anything else. A code typed again is asking for exactly
    /// this match, unless it is the one being walked away from.
    private func overturnedEnding(of session: UUID, by incoming: [MatchEvent]) -> MatchLog? {
        guard !canEndSession, log.isEmpty, !(isJoining && session == joinRefuses),
              let ended = farewells[session] else { return nil }
        var merged = ended
        guard merged.merge(incoming), SessionReducer.state(of: merged)?.isFinished == false else { return nil }
        return ended
    }

    /// Back on a match whose ending turned out to be this copy's alone. The result filed for it
    /// goes, since that is not how it ended; what it ended on goes back out, since that may be
    /// exactly what the others are missing.
    private func pickBackUp(_ ended: MatchLog) {
        retired.removeAll { $0 == ended.sessionID }
        discarded.removeAll { $0 == ended.sessionID }
        if keepsHistory { try? store?.deleteHistory(ended.sessionID) }
        log = ended
        outbox = Outbox(pending: ended.ordered)
        Task { await flush() }
    }

    /// Throttled, but never dropped: a change that arrives inside the window is published
    /// when the window closes. The application context holds one value, and it is the only
    /// thing a counterpart sees at cold launch, so it must end up holding the newest state
    /// rather than whichever update happened to win the race.
    private func publishSnapshot(force: Bool) {
        // An empty log tells a counterpart nothing — it ignores empty snapshots — but
        // publishing one replaces a context that did say something. On the point that ends
        // a match the log is already cleared by the time this runs, so without this the
        // farewell would be overwritten by "nothing here" a moment after being sent.
        guard !log.isEmpty else { return }
        let elapsed = Date().timeIntervalSince(lastSnapshotPublished)
        guard force || elapsed >= snapshotInterval else {
            scheduleSnapshot(after: snapshotInterval - elapsed)
            return
        }
        snapshotPending = false
        lastSnapshotPublished = Date()
        transport.publishSnapshot(snapshot())
    }

    private func scheduleSnapshot(after delay: TimeInterval) {
        guard !snapshotPending else { return }
        snapshotPending = true
        Task { [weak self] in
            await self?.sleep(.seconds(max(0, delay)))
            guard let self, self.snapshotPending else { return }
            // Cleared before the log is looked at. Waking to find the match over left the
            // flag set, and every throttled publish after that was dropped on it until
            // something forced one.
            self.snapshotPending = false
            guard !self.log.isEmpty else { return }
            self.lastSnapshotPublished = Date()
            self.transport.publishSnapshot(self.snapshot())
        }
    }

    private func encode(_ wire: Wire) -> Data {
        (try? wire.encoded()) ?? Data()
    }

    private func refresh() {
        refresh(to: SessionReducer.state(of: log))
    }

    /// With the board already folded where the caller needed it first, so each event folds the log once.
    private func refresh(to reduced: SessionState?) {
        let neededBefore = protocolNeeded
        state = reduced
        absorbTakeBack()
        if role == .host, protocolNeeded > neededBefore { turnAwayOlderGuests() }
        updatePairHold()
        // A session in play supersedes whatever result was on screen — including one the
        // counterpart took back, which arrives here as a new session.
        if state != nil {
            lastResult = nil
            resultRewind = nil
        }
        let wasInPlay = sessionInPlay
        if concludeIfFinished() {
            sessionInPlay = nil
            if let wasInPlay, wasInPlay == concludedSessionID { onMatch?(.ended(wasInPlay)) }
            return
        }
        sessionInPlay = state == nil ? nil : log.sessionID
        if let sessionInPlay, sessionInPlay != wasInPlay { onMatch?(.inPlay(sessionInPlay)) }
        persist()
    }

    private func announceBegan() {
        guard let sessionInPlay, sessionInPlay == log.sessionID else { return }
        onMatch?(.began(sessionInPlay))
    }

    private func announceJoined() {
        if !joiningForThePair { announceBegan() }
        joiningForThePair = false
    }

    // MARK: - Older builds (spec 006, FR-014; spec 008, FR-014)

    static let pairingRulesProtocol = 3
    static let absenceProtocol = 4
    static let pickProtocol = 5

    /// Links turned away for being older than the session needs, and what each one speaks:
    /// everything they send after is answered with the same refusal, so a guest is never told
    /// the match is full instead.
    @ObservationIgnored private var refusedForNeed: [LinkID: Int] = [:]

    public private(set) var pairNeedsUpdate = false

    private var protocolNeeded: Int { state?.sharingProtocolNeeded ?? 1 }

    public var canEditPairingRules: Bool {
        guard canRunRounds, case .friendly(let session)? = state, session.players.count >= 4 else { return false }
        guard role == .guest else { return true }
        return (hostDevice.flatMap { peerProtocols[$0] } ?? 1) >= Self.pairingRulesProtocol
    }

    public func setPairingRules(_ rules: [PairingRule]) {
        guard canEditPairingRules, rules.conflicts.isEmpty, case .friendly(var session)? = state else { return }
        session.pairingRules = rules.pruned(to: session.players.map(\.id))
        record(.configure(.friendly(session)))
    }

    /// A watch picks only among the three pairings of four, and only through a phone, and a host,
    /// that would not drop the pick.
    public var canPickTeams: Bool {
        guard canRunRounds, case .friendly(let session)? = state, session.players.count >= 3,
              let pickable = session.pickableRound else { return false }
        if keepsHistory {
            guard role == .guest else { return true }
            return (hostDevice.flatMap { peerProtocols[$0] } ?? 1) >= Self.pickProtocol
        }
        guard session.players.count == 4, case .inPlay = pickable,
              (pairedDevice.flatMap { peerProtocols[$0] } ?? 1) >= Self.pickProtocol else { return false }
        return pairedRole != .guest || (accessTable?.hostProtocol ?? 1) >= Self.pickProtocol
    }

    /// Older phones the first pick of this friendly would turn away; none once one stands.
    public var olderPeersTurnedAwayByPicking: Int {
        guard case .friendly(let session)? = state, !session.hasPickedRound else { return 0 }
        return olderPeersTurnedAway(ifNeeding: Self.pickProtocol)
    }

    public func pickTeams(_ option: PairingOption) {
        guard canPickTeams, !option.isCurrent, case .friendly(let session)? = state,
              case .inPlay(let round)? = session.pickableRound else { return }
        record(.pickRound(round: round, at: Date(), placed: RoundPlacement(courts: [option.teams], sitOuts: [])))
    }

    /// This device's own last pick, if it did not take, until it is dismissed.
    public var refusedPick: RefusedPick? {
        let refused: RefusedPick?
        if let known = knownRefusedPick, known.session == log.sessionID, known.count == log.events.count {
            refused = known.refused
        } else {
            refused = log.lastRefusedPick(by: device)
            knownRefusedPick = (log.sessionID, log.events.count, refused)
        }
        return refused?.event == dismissedRefusal ? nil : refused
    }

    public func dismissRefusedPick() {
        dismissedRefusal = refusedPick?.event
    }

    @ObservationIgnored private var knownRefusedPick: (session: UUID, count: Int, refused: RefusedPick?)?
    private var dismissedRefusal: EventID?

    /// The next round's offer confirmed as it stands is a plain draw, not a pick, so it turns no
    /// older device away.
    public func pickTeams(_ draft: LineupDraft) {
        guard canPickTeams, case .friendly(let session)? = state, draft.pickable == session.pickableRound else { return }
        if !draft.isUnchanged {
            record(.pickRound(round: draft.round, at: Date(), placed: draft.placement))
        } else if case .next = draft.pickable {
            record(.nextRound(after: draft.round - 1, at: Date(), placed: draft.placement))
        }
    }

    public var canMarkAway: Bool {
        guard canRunRounds, case .tournament(let tournament)? = state, !tournament.isLadder,
              !tournament.isFinished else { return false }
        guard role == .guest else { return true }
        return (hostDevice.flatMap { peerProtocols[$0] } ?? 1) >= Self.absenceProtocol
    }

    /// Carries the redrawn round in play: a Mexicano redraw reads the table, which a racing point
    /// could change.
    public func setAway(_ player: PlayerID, isAway: Bool) {
        guard canMarkAway, case .tournament(let tournament)? = state else { return }
        let after = tournament.rounds.count - 1
        var placed: RoundPlacement?
        if tournament.canRedrawCurrentRound {
            let folded = TournamentEngine.settingAway(player, isAway: isAway, after: after, placed: nil, in: tournament)
            if folded.rounds.count == tournament.rounds.count, let round = folded.currentRound, !round.isCancelled,
               round != tournament.currentRound {
                placed = RoundPlacement(round)
            }
        }
        record(.setAway(player: player, isAway: isAway, after: after, placed: placed))
    }

    public func olderPeersTurnedAway(ifNeeding needed: Int) -> Int {
        guard role == .host else { return 0 }
        let owners = transport.links.filter { !refusedLinks.contains($0) }.compactMap { linkOwners[$0] ?? farEnds[$0] }
        return Set(owners).filter { (peerProtocols[$0] ?? needed) < needed }.count
    }

    private func refusal(speaks: Int) -> Wire {
        speaks <= 1 ? .noRoom(sessionID: log.sessionID, limit: guestLimit) : .needsUpdate(sessionID: log.sessionID)
    }

    private func turnAwayOlderGuests() {
        let needed = protocolNeeded
        for link in transport.links where !refusedLinks.contains(link) {
            guard let owner = linkOwners[link] ?? farEnds[link], let speaks = peerProtocols[owner],
                  speaks < needed else { continue }
            refusedLinks.insert(link)
            refusedForNeed[link] = speaks
            participants.remove(owner)
            recorder?.note(.refused(.needsUpdate), on: .guest(owner), in: log.sessionID)
            let refusal = encode(refusal(speaks: speaks))
            Task {
                _ = await sendLive(refusal, on: link)
                transport.refuse(link)
            }
        }
    }

    private func updatePairHold() {
        let needed = protocolNeeded
        let olderPair = needed > 1 && (pairedDevice.flatMap { peerProtocols[$0] }.map { $0 < needed } ?? false)
        let holds = keepsHistory && olderPair
        guard holds != pairNeedsUpdate else { return }
        pairNeedsUpdate = holds
        transport.holdSessionFromPair(holds)
        if !holds {
            publishSnapshot(force: true)
            offerOurSession()
            queuePending()
        }
    }

    private func persist() {
        if role == .guest, !log.isEmpty { guestOf = log.sessionID }
        try? store?.save(ActiveSession(
            log: log, outbox: outbox, retired: retired, discarded: discarded, role: role,
            pairedRole: pairedRole, guestOf: guestOf,
            leftSessionID: leftSessionID, counterpartLeftSessionID: counterpartLeftSessionID,
            pairedDevice: pairedDevice, pairedProtocol: pairedDevice.flatMap { peerProtocols[$0] },
            access: accessTable, guests: guests, identity: identity,
            betweenMatches: betweenMatches
        ))
    }
}

/// A finished session and the way back into it.
public struct RewindableResult: Sendable {
    /// The session as it stood before the event that ended it.
    public let state: SessionState
    /// True when what would be taken back is a score rather than a deliberate ending.
    public let undoesAPoint: Bool
}
