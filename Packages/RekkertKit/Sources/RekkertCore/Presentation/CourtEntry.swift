/// Setting a tournament court's score by hand, rather than point by point.
public enum CourtEntry {
    /// What the steppers run over.
    public static let range = 0 ... 999

    public static func clamped(_ value: Int) -> Int { max(0, value) }

    /// What the court's fields start from: its points, or a ladder court's games.
    public static func entered(in tournament: Tournament, round: Int, court: Int) -> BySide<Int> {
        tournament.status(round: round, court: court)?.line ?? BySide(both: 0)
    }

    /// A timed ladder court's games can be set by hand, for a court nobody kept: after the
    /// whistle too, settled or not, until the next round is drawn from it. A match court is
    /// only ever scored point by point.
    public static func setsGames(in tournament: Tournament, round: Int) -> Bool {
        tournament.ladder?.isTimed == true && round == tournament.latestRoundIndex
            && tournament.round(at: round)?.isCancelled == false
    }

    /// Every result a court can end on, when both scores add up to the target, so one tap
    /// sets a whole court. Empty when they do not.
    public static func results(in tournament: Tournament) -> [BySide<Int>] {
        guard !tournament.isLadder else { return [] }
        let rules = tournament.config.pointRules
        guard rules.targetKind == .totalPointsPlayed else { return [] }
        return (0 ... rules.target).map { BySide(a: rules.target - $0, b: $0) }
    }
}
