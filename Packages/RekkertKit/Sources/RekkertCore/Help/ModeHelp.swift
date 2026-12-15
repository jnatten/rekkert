public struct ModeHelp: Hashable, Sendable {
    public let pickItWhen: String
    public let points: [String]
}

extension GameMode {
    public var help: ModeHelp {
        switch self {
        case .traditional:
            ModeHelp(
                pickItWhen: "For a proper match: 15, 30, 40, games and sets.",
                points: [
                    "At 40–40: advantage, a golden point or star point, chosen when you set it up.",
                    "The badge by the score shows who serves and from which half.",
                    "Singles or doubles, sets to win, tiebreaks and a super tiebreak decider are all settings.",
                ]
            )
        case .pointCount:
            ModeHelp(
                pickItWhen: "For a game of a fixed length: points count 1, 2, 3 to a target.",
                points: [
                    "No games or sets, just the two counts and who serves.",
                    "It ends when the points played reach the target, or when one side does.",
                    "Level when the target is reached counts as a draw.",
                ]
            )
        case .winnerCourt:
            ModeHelp(
                pickItWhen: "For club nights where a whistle moves everyone up or down a court.",
                points: [
                    "Our court keeps just your side: games until the whistle, round after round.",
                    "All courts runs every court: winners move up, losers down, and the table is kept.",
                    "The game the whistle cuts off goes to its leader. On All courts, level plays a point.",
                ]
            )
        case .friendly:
            ModeHelp(
                pickItWhen: "For a group swapping partners: real matches, a fresh draw each round.",
                points: [
                    "Four or more play doubles, two or three singles. Extras sit out in turn.",
                    "No repeat partners while a fresh one is left. Rules can keep players apart or together.",
                    "When a round is won the board waits. Start the next, or pick its teams.",
                ]
            )
        case .americano:
            ModeHelp(
                pickItWhen: "For a tournament where everybody partners everybody, on one court or more.",
                points: [
                    "Rounds play to a target, 16 unless you pick another. Sitting out still scores half.",
                    "Drawn to avoid repeat partners and opponents. Leaving early? Mark it in Who's here…",
                    "Play on, set a number of rounds, or stop once everyone has partnered everyone.",
                ]
            )
        case .mexicano:
            ModeHelp(
                pickItWhen: "For a tournament paired by the table, so the games stay close.",
                points: [
                    "After every round the top four go on court 1, paired 1+4 against 2+3.",
                    "Points to a target, as in Americano. Play on, or set a number of rounds.",
                    "Someone late, or leaving early? Change who sits out, or mark them gone in Who's here…",
                ]
            )
        }
    }
}
