/// One court of a round as the list of courts shows it: who is on, who serves, and how far
/// it has got.
public struct CourtSummary: Sendable, Hashable {
    public enum Progress: Sendable, Hashable {
        case toPlay
        case inPlay
        case decidingPoint
        case settled
    }

    public struct Points: Sendable, Hashable {
        public let played: Int
        public let target: Int
    }

    /// How a court's bar is shared: each side's part, then what is left to play.
    public struct Bar: Sendable, Hashable {
        public let parts: BySide<Int>
        public let left: Int
    }

    public let court: Int
    public let isConfirmed: Bool
    public let status: CourtStatus
    public let teams: BySide<[Player]>
    /// Who serves next on this court, or nobody once it is over.
    public let server: PlayerID?
    /// A ladder court's games, set by set, the last the one that counts now. Nil for a court
    /// played in points.
    public let sets: [BySide<Int>]?
    /// A ladder court's point in play, while there is one.
    public let pointInPlay: BySide<String>?
    /// Points played towards the target, and the target, for a court played in points.
    public let points: Points?
    public let bar: Bar

    public init(tournament: Tournament, round: Round, match: CourtMatch) {
        let status = tournament.status(of: match, in: round)
        court = match.courtIndex
        isConfirmed = match.isConfirmed
        self.status = status
        teams = match.teams.map { $0.compactMap(tournament.player) }

        if !match.isConfirmed, !status.isFinished {
            let slot = tournament.serve(of: match).slot
            let line = match.teams[slot.team]
            server = line.indices.contains(slot.playerIndex) ? line[slot.playerIndex] : nil
        } else {
            server = nil
        }

        if tournament.isLadder,
           let board = ScoreboardSnapshot.make(from: .tournament(tournament), round: round.index, court: match.courtIndex) {
            let live = !board.isLocked && !round.isEnded
            let current = board.games ?? BySide(both: 0)
            sets = board.completedSets.map(\.games)
                + (live && (current.total > 0 || board.completedSets.isEmpty) ? [current] : [])
            pointInPlay = live && (!board.points.a.isZero || !board.points.b.isZero) ? board.primary : nil
            points = nil
            bar = Bar(parts: status.line, left: status.line.total == 0 ? 1 : 0)
        } else {
            sets = nil
            pointInPlay = nil
            let engine = tournament.pointEngine
            let target = engine.rules.target
            let line = match.state.points
            switch engine.rules.targetKind {
            case .totalPointsPlayed: points = Points(played: line.total, target: target)
            case .firstToTarget: points = Points(played: max(line.a, line.b), target: target)
            }
            bar = Bar(parts: line, left: match.isConfirmed ? 0 : engine.pointsRemaining(match.state))
        }
    }

    public var progress: Progress {
        if status.awaitsDecider { return .decidingPoint }
        if isConfirmed || status.isFinished { return .settled }
        return status.wasPlayed ? .inPlay : .toPlay
    }

    /// "14 of 16", for a court played in points that is not settled yet.
    public var progressText: String? {
        guard progress == .inPlay || progress == .toPlay, let points else { return nil }
        return "\(points.played) of \(points.target)"
    }

    public func names(_ side: TeamSide) -> String {
        teams[side].map(\.name).joined(separator: " & ")
    }

    /// The pair as VoiceOver reads them, and who of them serves.
    public func spokenNames(_ side: TeamSide) -> String {
        let line = teams[side].map(\.name).joined(separator: " and ")
        guard let serving = teams[side].first(where: { $0.id == server }) else { return line }
        return "\(line), \(serving.name) serving"
    }
}
