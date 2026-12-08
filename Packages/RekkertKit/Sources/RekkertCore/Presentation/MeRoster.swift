import Foundation

/// Who the wearer is in the match on the wrist: one of its players, where it plays from a
/// roster, or one of its two teams, where the teams are fixed. A named player on a fixed team
/// keeps the name, so the other devices can be told who is on.
public enum MeChoice: Sendable, Hashable {
    case player(PlayerID)
    case side(TeamSide, name: String?)
}

/// What Me can be in each kind of match, and what each answer means for a court. The watch
/// lists and reads these; it decides none of them.
public enum MeRoster {
    public struct Option: Sendable, Hashable, Identifiable {
        /// Nil is "Nobody", which clears Me.
        public var choice: MeChoice?
        public var title: String
        /// The team a fixed-team option stands for, so it can carry the team's colour.
        public var side: TeamSide?

        public var id: String {
            switch choice {
            case nil: "nobody"
            case .player(let id)?: id.raw.uuidString
            case .side(let side, let name)?: "\(side.rawValue):\(name ?? "")"
            }
        }
    }

    /// Players where the match has a roster; otherwise each named player, then each team that
    /// names nobody, as the team. "Nobody" always comes first.
    public static func options(in state: SessionState) -> [Option] {
        let nobody = Option(choice: nil, title: "Nobody", side: nil)
        if let roster = roster(in: state) {
            return [nobody] + roster.map { Option(choice: .player($0.id), title: shown($0, in: state), side: nil) }
        }
        guard let teams = teams(in: state) else { return [nobody] }
        var named: [Option] = []
        var unnamed: [Option] = []
        for side in [TeamSide.a, .b] {
            let players = names(teams[side])
            if players.isEmpty {
                unnamed.append(Option(choice: .side(side, name: nil), title: teams[side].name, side: side))
            } else {
                named += players.map { Option(choice: .side(side, name: $0), title: $0, side: side) }
            }
        }
        return [nobody] + named + unnamed
    }

    /// The wearer's team on this board, or nil where they are not on it: sitting out, on
    /// another court, or an answer that does not belong to this kind of match.
    public static func side(of choice: MeChoice, in state: SessionState, round: Int, court: Int) -> TeamSide? {
        switch (choice, state) {
        case (.player(let id), .tournament(let tournament)):
            return tournament.side(of: id, round: round, court: court)
        case (.player(let id), .friendly(let friendly)):
            guard let teams = friendly.rounds.first(where: { $0.index == round })?.teams else { return nil }
            if teams.a.contains(id) { return .a }
            if teams.b.contains(id) { return .b }
            return nil
        case (.side(let side, _), _) where teams(in: state) != nil:
            return side
        default:
            return nil
        }
    }

    /// The team a point counts as the wearer's when the watch buzzes for it, or nil for no
    /// buzz at all. A tournament only buzzes the wearer's own court; everything else falls
    /// back to the team the board puts at the near end.
    public static func buzzSide(round: Int, court: Int, me: MeChoice?, in state: SessionState, fallback: TeamSide) -> TeamSide? {
        guard let me else { return fallback }
        if case .tournament = state, case .player = me {
            return side(of: me, in: state, round: round, court: court)
        }
        return side(of: me, in: state, round: round, court: court) ?? fallback
    }

    public static func title(_ choice: MeChoice?, in state: SessionState) -> String {
        guard let choice, let shown = shownName(choice, in: state) else { return "Me: Not set" }
        return "Me: \(shown)"
    }

    /// The name the wearer goes by on a shared match: a player's, never a team's.
    public static func name(_ choice: MeChoice, in state: SessionState) -> String? {
        switch choice {
        case .player(let id): roster(in: state)?.first { $0.id == id }?.name
        case .side(_, let name): name
        }
    }

    /// The answer a name typed on joining stands for, in any kind of match.
    public static func choice(named name: String, in state: SessionState) -> MeChoice? {
        if let roster = roster(in: state) {
            return roster.first { $0.name == name }.map { .player($0.id) }
        }
        guard let teams = teams(in: state) else { return nil }
        for side in [TeamSide.a, .b] where names(teams[side]).contains(name) {
            return .side(side, name: name)
        }
        return nil
    }

    private static func shownName(_ choice: MeChoice, in state: SessionState) -> String? {
        switch choice {
        case .player(let id): roster(in: state)?.first { $0.id == id }.map { shown($0, in: state) }
        case .side(let side, let name): name ?? teams(in: state)?[side].name
        }
    }

    /// A tournament player who has gone home is still who they were, and says so (spec 008).
    private static func shown(_ player: Player, in state: SessionState) -> String {
        if case .tournament(let tournament) = state, tournament.isAway(player.id) { return "\(player.name) · left" }
        return player.name
    }

    private static func roster(in state: SessionState) -> [Player]? {
        switch state {
        case .tournament(let tournament): tournament.players
        case .friendly(let friendly): friendly.players
        case .traditional, .winnerCourt, .pointCount: nil
        }
    }

    private static func teams(in state: SessionState) -> BySide<TeamInfo>? {
        switch state {
        case .traditional(let session): session.teams
        case .winnerCourt(let session): session.teams
        case .pointCount(let session): session.teams
        case .tournament, .friendly: nil
        }
    }

    private static func names(_ team: TeamInfo) -> [String] {
        team.players.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }
}
