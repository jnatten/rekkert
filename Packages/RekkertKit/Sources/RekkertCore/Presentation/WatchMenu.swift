/// What the watch's menu page offers for the match on the wrist, and what it asks before doing
/// it. Each look draws it its own way; what is on offer, and what it is called, is decided here once.
public struct WatchMenu: Sendable, Hashable {
    /// Everything that ends something asks first.
    public enum Confirmation: String, Sendable, Hashable, Identifiable {
        case endRound, nextRound, finish, discard

        public var id: String { rawValue }

        public var confirmLabel: String {
            switch self {
            case .endRound: "End round"
            case .nextRound: "Next round"
            case .finish: "Finish"
            case .discard: "Discard"
            }
        }

        /// Finishing and discarding end the session, so the button that does it is destructive.
        public var endsSession: Bool { self == .finish || self == .discard }

        fileprivate var question: String {
            switch self {
            case .endRound: "End this round?"
            case .nextRound: "Finish the round and draw the next?"
            case .finish: "Finish and save?"
            case .discard: "Call this off without saving?"
            }
        }
    }

    /// The rows that run the rounds, in the order the menu offers them.
    public enum RoundAction: Sendable, Hashable, Identifiable {
        case pause
        case resume
        case addTime(minutes: Int)
        case endRound(isEnabled: Bool)
        /// The plan is played out, so finishing comes before another round.
        case finish
        case nextRound(isAnother: Bool, isEnabled: Bool)
        /// A friendly of four before its first point: pick among the three pairings (spec 010).
        case pickTeams

        /// The same row as it changes: a clock that pauses, a round that can now be drawn.
        public var id: String {
            switch self {
            case .pause, .resume: "clock"
            case .addTime: "addTime"
            case .endRound: "endRound"
            case .finish: "finish"
            case .nextRound: "nextRound"
            case .pickTeams: "pickTeams"
            }
        }

        public var title: String {
            switch self {
            case .pause: "Pause"
            case .resume: "Resume"
            case .addTime(let minutes): "Add \(minutes) min"
            case .endRound: "End round"
            case .finish: "Finish & save"
            case .nextRound(let isAnother, _): isAnother ? "Another round" : "Next round"
            case .pickTeams: PickText.pickTeams
            }
        }

        public var isEnabled: Bool {
            switch self {
            case .endRound(let isEnabled), .nextRound(_, let isEnabled): isEnabled
            default: true
            }
        }

        /// Nil for a row that does what it says on the tap.
        public var confirmation: Confirmation? {
            switch self {
            case .pause, .resume, .addTime, .pickTeams: nil
            case .endRound: .endRound
            case .finish: .finish
            case .nextRound: .nextRound
            }
        }
    }

    /// How the wrist gets off the match, at the foot of the menu.
    public enum Ending: Sendable, Hashable, Identifiable {
        case finish
        case discard
        /// Nothing played yet, so there is nothing to discard.
        case callOff
        /// Somebody else's match: step off it rather than end it for them.
        case leave

        public var id: String {
            switch self {
            case .finish: "finish"
            case .discard, .callOff: "discard"
            case .leave: "leave"
            }
        }

        public var title: String {
            switch self {
            case .finish: "Finish & save"
            case .discard: "Discard"
            case .callOff: "Call it off"
            case .leave: "Leave"
            }
        }

        /// Nil for leaving, which asks a question of its own.
        public var confirmation: Confirmation? {
            switch self {
            case .finish: .finish
            case .discard, .callOff: .discard
            case .leave: nil
            }
        }
    }

    /// One row of the new look's match actions, the page above every court.
    public enum Action: Sendable, Hashable, Identifiable {
        case nextRound(isAnother: Bool)
        case endRound
        case pickTeams
        case pause
        case resume
        case addTime(minutes: Int)
        case finish
        case discard
        /// Nothing played yet, so there is nothing to discard.
        case callOff
        /// Somebody else's match: step off it rather than end it for them.
        case leave

        public var id: String {
            switch self {
            case .nextRound: "nextRound"
            case .endRound: "endRound"
            case .pickTeams: "pickTeams"
            case .pause, .resume: "clock"
            case .addTime: "addTime"
            case .finish: "finish"
            case .discard, .callOff: "discard"
            case .leave: "leave"
            }
        }

        public var title: String {
            switch self {
            case .nextRound(let isAnother): isAnother ? "Another round" : "Next round"
            case .endRound: "End round"
            case .pickTeams: PickText.pickTeams
            case .pause: "Pause"
            case .resume: "Resume"
            case .addTime(let minutes): "Add \(minutes) min"
            case .finish: "Finish & save"
            case .discard: "Discard"
            case .callOff: "Call it off"
            case .leave: "Leave"
            }
        }

        /// Nil for a row that does what it says on the tap, and for leaving, which asks a
        /// question of its own.
        public var confirmation: Confirmation? {
            switch self {
            case .nextRound: .nextRound
            case .endRound: .endRound
            case .finish: .finish
            case .discard, .callOff: .discard
            case .pickTeams, .pause, .resume, .addTime, .leave: nil
            }
        }

        public var endsSession: Bool { confirmation?.endsSession ?? false }

        /// Where the row stands in the one order the page keeps.
        fileprivate var rank: Int {
            switch self {
            case .nextRound: 0
            case .endRound: 1
            case .pickTeams: 2
            case .pause, .resume: 3
            case .addTime: 4
            case .finish: 5
            case .discard, .callOff, .leave: 6
            }
        }
    }

    /// The new look's match actions: only what can be done now, always in the same order, so
    /// a row that comes and goes never moves another under the finger.
    public var actions: [Action] {
        var rows: [Action] = roundActions.compactMap { action in
            guard action.isEnabled else { return nil }
            return switch action {
            case .pause: .pause
            case .resume: .resume
            case .addTime(let minutes): .addTime(minutes: minutes)
            case .endRound: .endRound
            case .finish: .finish
            case .nextRound(let isAnother, _): .nextRound(isAnother: isAnother)
            case .pickTeams: .pickTeams
            }
        }
        for ending in endings {
            let row: Action = switch ending {
            case .finish: .finish
            case .discard: .discard
            case .callOff: .callOff
            case .leave: .leave
            }
            if !rows.contains(row) { rows.append(row) }
        }
        return rows.enumerated()
            .sorted { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }
            .map(\.element)
    }

    public let roundActions: [RoundAction]
    public let endings: [Ending]
    public let offersSharing: Bool
    public let offersUndo: Bool
    /// The Americano or Mexicano round drawing the next one settles first.
    public let roundSettledByNext: Int?
    private let state: SessionState?

    public init(state: SessionState?, canRunRounds: Bool, canEndSession: Bool, canPickTeams: Bool = false) {
        self.state = state
        let isWarmingUp = state?.warmingUpSince != nil
        let hasResults = !isWarmingUp && state?.hasResults ?? false
        let runsRounds = canRunRounds && !isWarmingUp

        var actions: [RoundAction] = []
        var finishesFirst = false
        var settled: Int?
        switch state {
        case .winnerCourt?:
            if runsRounds { actions.append(.endRound(isEnabled: true)) }
        case .tournament(let tournament)?:
            if runsRounds, tournament.isLadder, let round = tournament.currentRound, !round.isCancelled, !round.isEnded {
                if let clock = round.clock {
                    actions.append(clock.isPaused ? .resume : .pause)
                    actions.append(.addTime(minutes: 2))
                }
                if !tournament.isDone(round) { actions.append(.endRound(isEnabled: true)) }
            }
            // Once the planned rounds are played, finishing is what comes next.
            finishesFirst = tournament.plan?.isReached == true && canEndSession && hasResults
            if finishesFirst { actions.append(.finish) }
            if runsRounds {
                actions.append(.nextRound(
                    isAnother: tournament.plan?.isReached == true,
                    isEnabled: !tournament.isLadder || tournament.canDrawNextRound
                ))
            }
            if !tournament.isLadder { settled = tournament.currentRound?.index }
        case .friendly(let session)?:
            // One button, whichever the round is asking for: draw the next one when this is
            // over, stop this one where it stands while it is not.
            if runsRounds, let round = session.currentRound {
                actions.append(round.isFinished ? .nextRound(isAnother: false, isEnabled: true) : .endRound(isEnabled: round.wasPlayed))
            }
            // Offered in warm-up too, unlike ending or drawing a round: it is when people line up.
            if canPickTeams, !session.pairingOptions().isEmpty { actions.append(.pickTeams) }
        default:
            break
        }
        roundActions = actions
        roundSettledByNext = settled

        if canEndSession {
            endings = (hasResults && !finishesFirst ? [.finish] : []) + [hasResults ? .discard : .callOff]
        } else {
            endings = [.leave]
        }
        offersSharing = state != nil && canEndSession
        offersUndo = !isWarmingUp
    }

    /// A friendly ends a round rather than a set, and draws rather than finishes, and a ladder
    /// whistles every court at once — so the questions are their own.
    public func question(_ pending: Confirmation) -> String {
        if pending == .nextRound, case .tournament(let tournament)? = state, tournament.plan?.isReached == true {
            return tournament.length == .fullRotation
                ? "Everyone has partnered everyone. Play another round?"
                : "The planned rounds are played. Play another?"
        }
        switch (state, pending) {
        case (.tournament(let tournament)?, .endRound) where tournament.isLadder: return "End the round on every court?"
        case (.tournament(let tournament)?, .nextRound) where tournament.isLadder: return "Draw the next round?"
        case (.friendly(let session)?, .endRound) where session.currentRound != nil: return "Stop this round where it stands?"
        case (.friendly(let session)?, .nextRound) where session.currentRound != nil: return "Draw the next round?"
        default: return pending.question
        }
    }

    /// Who the wearer said they are in a tournament, which decides the court that buzzes.
    public static func me(_ player: PlayerID?, in tournament: Tournament) -> String {
        "Me: \(player.flatMap(tournament.player)?.name ?? "Not set")"
    }

    public static let meHint = "Only your court buzzes, and your team follows you each round"

    public static func leaveQuestion(host: String?) -> String {
        "Leave \(host.map { "\($0)'s" } ?? "the host's") sharing? Your iPhone leaves too."
    }

    public static let stopSharingQuestion = "Stop sharing? Everyone else stops following your matches."
}
