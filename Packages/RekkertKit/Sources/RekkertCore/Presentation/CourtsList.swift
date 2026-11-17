/// What a tournament's list of courts offers for the round on screen, and to whom. Each look
/// draws it its own way; what is on offer, and what it is called, is decided here once.
public struct CourtsList: Sendable, Hashable {
    /// What this phone may do on the tournament.
    public struct Role: Sendable, Hashable {
        public var canScore: Bool
        public var canRunRounds: Bool
        public var canEndSession: Bool
        public var canMarkAway: Bool
        /// The paired watch is on a build that can't follow who has left.
        public var pairNeedsUpdate: Bool

        public init(
            canScore: Bool, canRunRounds: Bool, canEndSession: Bool,
            canMarkAway: Bool = false, pairNeedsUpdate: Bool = false
        ) {
            self.canScore = canScore
            self.canRunRounds = canRunRounds
            self.canEndSession = canEndSession
            self.canMarkAway = canMarkAway
            self.pairNeedsUpdate = pairNeedsUpdate
        }
    }

    public enum Action: Sendable, Hashable {
        /// The plan is played out, so finishing is offered first.
        case finishTournament
        /// The ladder's whistle.
        case endRound(index: Int)
        case drawLadderRound(index: Int, isEnabled: Bool)
        case cancelRound
        case drawNextRound
        case restoreRound(index: Int)
        case reopenRound(index: Int)
        /// A round closed without the next drawn: its last court stopped when its player left.
        case drawAfterClosedRound(index: Int, isReached: Bool)
        case backToCurrentRound
        case finishRound(index: Int, isReached: Bool, isEnabled: Bool)
        case drawFirstRound(isEnabled: Bool)
        case whosHere

        public var title: String {
            switch self {
            case .finishTournament: "Finish tournament"
            case .endRound(let index): "End round \(index + 1)"
            case .drawLadderRound(let index, _): "Draw round \(index + 2)"
            case .cancelRound: "Cancel this round"
            case .drawNextRound: "Draw the next round"
            case .restoreRound: "Restore this round"
            case .reopenRound: "Reopen this round"
            case .drawAfterClosedRound(_, let isReached): isReached ? "Play another round" : "Draw the next round"
            case .backToCurrentRound: "Back to the current round"
            case .finishRound(_, let isReached, _): isReached ? "Play another round" : "Finish round and draw the next"
            case .drawFirstRound: "Draw the first round"
            case .whosHere: AwayText.button
            }
        }

        public var isEnabled: Bool {
            switch self {
            case .drawLadderRound(_, let isEnabled), .finishRound(_, _, let isEnabled), .drawFirstRound(let isEnabled):
                isEnabled
            default:
                true
            }
        }
    }

    /// How this phone gets off the tournament, at the foot of the list.
    public enum Ending: Sendable, Hashable {
        case finish
        case discard
        /// Somebody else's tournament: step off it rather than end it for them.
        case leave

        public var title: String {
            switch self {
            case .finish: "Finish tournament"
            case .discard: "Discard tournament"
            case .leave: "Leave"
            }
        }
    }

    public let viewed: Int
    public let round: Round?
    public let isLatest: Bool
    public let actions: [Action]
    /// Nil when finishing is already offered first, among the actions.
    public let ending: Ending?
    /// How far the tournament is through its planned length, on the round in play.
    public let progress: String?
    public let footer: String?
    /// Who has left, under the footer.
    public let awayNote: String?
    public let showsWatchNeedsUpdate: Bool
    /// What tapping a court does on this round, said under the courts.
    public let roundNote: String?
    public let countdown: RoundClock?
    public let canChangeSitOuts: Bool
    public let sitOutNote: String?

    /// `browsing` is the round picked to look at, or nil to follow the newest.
    public init(tournament: Tournament, browsing: Int?, role: Role, hasResults: Bool) {
        let latest = tournament.latestRoundIndex
        let index = min(browsing ?? latest, latest)
        let round = tournament.round(at: index)
        let plan = tournament.plan
        let isReached = plan?.isReached == true
        let isShort = tournament.isShortOfPlayers
        let finishFirst = (isReached || isShort) && role.canEndSession && hasResults && index == latest

        viewed = index
        self.round = round
        isLatest = index == latest

        var actions: [Action] = finishFirst ? [.finishTournament] : []
        if role.canRunRounds {
            if let round, tournament.isLadder, round.index == latest, !round.isCancelled {
                if !round.isEnded, !tournament.isDone(round) {
                    actions.append(.endRound(index: round.index))
                }
                actions.append(.drawLadderRound(index: round.index, isEnabled: tournament.canDrawNextRound))
                actions.append(.cancelRound)
            } else if let round {
                if round.isCancelled, round.index == latest {
                    if !isShort { actions.append(.drawNextRound) }
                    actions.append(.restoreRound(index: round.index))
                } else if round.matches.allSatisfy(\.isConfirmed), !round.isCancelled {
                    if round.index == latest, !isShort {
                        actions.append(.drawAfterClosedRound(index: round.index, isReached: isReached))
                    }
                    actions.append(.reopenRound(index: round.index))
                } else if round.index < latest {
                    actions.append(.backToCurrentRound)
                } else {
                    if !isShort {
                        actions.append(.finishRound(index: round.index, isReached: isReached, isEnabled: tournament.isDone(round)))
                    }
                    actions.append(.cancelRound)
                }
            } else {
                actions.append(.drawFirstRound(isEnabled: tournament.playableCourts >= 1))
            }
        } else if let round, round.index < latest {
            actions.append(.backToCurrentRound)
        }
        if role.canMarkAway { actions.append(.whosHere) }
        self.actions = actions

        if role.canEndSession {
            ending = finishFirst ? nil : hasResults ? .finish : .discard
        } else {
            ending = .leave
        }

        progress = index == latest ? plan?.progress : nil

        if isShort, tournament.hasAbsences {
            footer = AwayText.shortOfPlayers
        } else if tournament.playableCourts < 1 {
            footer = "A court needs four players — this tournament has \(tournament.presentPlayers.count)."
        } else if let round, round.index < latest {
            footer = tournament.isLadder
                ? "You are looking at an earlier round. The round after it was drawn from how it finished."
                : "You are looking at an earlier round. Later rounds were drawn from the standings as they were, so changing a score here will not re-pair them."
        } else {
            footer = nil
        }
        awayNote = AwayText.awayFooter(tournament.players.filter { tournament.isAway($0.id) }.map(\.name))
        showsWatchNeedsUpdate = role.pairNeedsUpdate

        roundNote = round.map { Self.note(on: $0, of: tournament, canScore: role.canScore) }
        countdown = round.flatMap { round in
            round.index == latest && !round.isEnded && !round.isCancelled ? round.clock : nil
        }
        canChangeSitOuts = role.canRunRounds && round?.index == latest && tournament.canRedrawCurrentRound
        sitOutNote = canChangeSitOuts
            ? "Somebody late? Pick who sits out before the first point and the round is drawn again around them."
            : nil
    }

    private static func note(on round: Round, of tournament: Tournament, canScore: Bool) -> String {
        if round.isCancelled { return "This round was cancelled. Nothing in it counts." }
        if tournament.isLadder { return ladderNote(on: round, of: tournament) }
        if round.matches.allSatisfy(\.isConfirmed) { return "This round is finished. Reopen it to change a score." }
        return canScore
            ? "Tap a court to set its score, or open the scoreboard to count point by point."
            : "Tap a court to follow its score."
    }

    private static func ladderNote(on round: Round, of tournament: Tournament) -> String {
        let isTimed = tournament.ladder?.isTimed == true
        if round.isEnded {
            return tournament.isDone(round)
                ? "Every court is settled. Winners go up a court, losers go down."
                    + (isTimed ? " Tap a court to correct its games." : "")
                : "Courts still level play one deciding point. Tap the court, then the side that wins it."
                    + (isTimed ? " A court nobody kept can have its games typed in instead." : "")
        }
        return isTimed
            ? "Tap a court to score it point by point, or to set its games."
            : "Tap a court to score it. The next round is drawn once every court is won."
    }

    /// Points still to be played across the round's courts, for a tournament played in points.
    /// Nil for a ladder, a round that is cancelled or closed, and once there are none left.
    public static func pointsToPlay(in round: Round, of tournament: Tournament) -> Int? {
        guard !tournament.isLadder, !round.isCancelled else { return nil }
        let engine = tournament.pointEngine
        let left = round.matches
            .filter { !$0.isConfirmed }
            .reduce(0) { $0 + engine.pointsRemaining($1.state) }
        return left > 0 ? left : nil
    }

    /// The points a player sitting this round out is given, when they are given any.
    public static func sitOutPoints(in tournament: Tournament) -> Int? {
        guard !tournament.isLadder else { return nil }
        let points = tournament.config.sitOutCompensation.points(target: tournament.config.pointRules.target)
        return points > 0 ? points : nil
    }
}

/// Asking whether to finish once the planned length is played, once for each time it is.
public struct FinishOffer: Sendable, Hashable {
    public let tournament: TournamentID
    public let round: Int

    public init(tournament: TournamentID, round: Int) {
        self.tournament = tournament
        self.round = round
    }

    public init?(_ tournament: Tournament) {
        guard let round = tournament.plan?.finishPromptRound else { return nil }
        self.init(tournament: tournament.id, round: round)
    }

    public static func title(for tournament: Tournament?) -> String {
        switch tournament?.length {
        case .rounds(let count)?: count == 1 ? "That's the planned round" : "That's the \(count) planned rounds"
        case .fullRotation?: "Everyone has partnered everyone"
        case nil: "Finish the tournament?"
        }
    }
}

extension Tournament {
    /// The round in play when it has not been played out, and there are rounds before it to
    /// keep: finishing asks whether to leave it out.
    public var unfinishedRound: Round? {
        guard let round = currentRound, round.index > 0, !round.isCancelled,
              !round.matches.allSatisfy(\.isConfirmed),
              !isDone(round) else { return nil }
        return round
    }
}
