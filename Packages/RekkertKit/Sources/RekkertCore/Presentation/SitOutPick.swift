/// Who sits the round in play out, picked by hand, for when the draw benched somebody who is
/// here and not somebody who is late. The round is drawn again around the pick.
public struct SitOutPick: Sendable, Hashable {
    public private(set) var chosen: Set<PlayerID>

    public init(chosen: Set<PlayerID> = []) {
        self.chosen = chosen
    }

    /// A fixed pair on a ladder sits out together, so a tap picks both of them.
    public mutating func toggle(_ id: PlayerID, in tournament: Tournament) {
        let unit = Self.unit(of: id, in: tournament)
        if chosen.contains(id) {
            chosen.subtract(unit)
        } else if chosen.count + unit.count <= tournament.benchSize {
            chosen.formUnion(unit)
        } else if tournament.benchSize == unit.count {
            chosen = Set(unit)
        }
    }

    /// A full bench closes the rest, unless the bench is one pick, which a tap replaces.
    public func isClosed(_ id: PlayerID, in tournament: Tournament) -> Bool {
        let size = Self.unitSize(tournament)
        let isFull = chosen.count + size > tournament.benchSize
        return isFull && !chosen.contains(id) && tournament.benchSize > size
    }

    /// The bench the round would be drawn around, or nil before anybody is picked.
    public func preview(in tournament: Tournament) -> [PlayerID]? {
        guard !chosen.isEmpty else { return nil }
        let picked = tournament.players.map(\.id).filter(chosen.contains)
        return TournamentEngine.bench(for: tournament, picked: picked, redrawing: true)
    }

    /// The bench to redraw around, or nil when there is nothing to do: nobody picked, play
    /// has started, or the pick is the bench the round already has.
    public func redrawn(in tournament: Tournament) -> [PlayerID]? {
        guard tournament.canRedrawCurrentRound, let current = tournament.currentRound,
              let bench = preview(in: tournament), Set(bench) != Set(current.sitOuts) else { return nil }
        return bench
    }

    /// What each player's row says about their turns on the bench so far.
    public static func notes(in tournament: Tournament) -> [PlayerID: String] {
        let before = earlier(tournament)
        let tallies = Dictionary(uniqueKeysWithValues: Leaderboard.standings(for: before).map { ($0.player.id, $0.sitOuts) })
        let lastBench = Set(before.rounds.last { !$0.isCancelled }?.sitOuts ?? [])
        let hasHistory = before.rounds.contains { !$0.isCancelled }
        let drawn = Set(tournament.currentRound?.sitOuts ?? [])
        var notes: [PlayerID: String] = [:]
        for player in tournament.players {
            let note = note(
                hasHistory ? tallies[player.id] ?? 0 : nil,
                satOutLast: lastBench.contains(player.id),
                drawn: drawn.contains(player.id)
            )
            if !note.isEmpty { notes[player.id] = note }
        }
        return notes
    }

    public static func footer(for tournament: Tournament) -> String {
        let count = tournament.benchSize
        return count == 1
            ? "One player sits out. The courts are drawn again around whoever you pick."
            : "\(count) sit out. Any you leave open are chosen fairly: whoever has sat out least, never anyone two rounds running where it can be helped, and in Americano so nobody gets a partner twice. The courts are drawn again around them."
    }

    public static let tooLate = "Play has started in this round, so it can't be drawn again."

    /// `tally` is nil before any round has counted, when nobody has sat out and saying so on
    /// every row says nothing.
    private static func note(_ tally: Int?, satOutLast: Bool, drawn: Bool) -> String {
        var parts: [String] = []
        if drawn { parts.append("Drawn to sit out") }
        switch tally {
        case nil: break
        case 0: parts.append("Hasn't sat out yet")
        case let tally?: parts.append(satOutLast ? "Sat out last round (\(tally)× in all)" : "Sat out \(tally)×")
        }
        return parts.joined(separator: " · ")
    }

    private static func unitSize(_ tournament: Tournament) -> Int {
        tournament.ladder?.partners == .fixed ? 2 : 1
    }

    private static func unit(of id: PlayerID, in tournament: Tournament) -> [PlayerID] {
        guard unitSize(tournament) == 2, let index = tournament.players.firstIndex(where: { $0.id == id }) else { return [id] }
        let first = index - index % 2
        return tournament.players[first ..< min(first + 2, tournament.players.count)].map(\.id)
    }

    /// The tournament as it stood before the round in play was drawn, which is what the
    /// redraw is drawn from and what the tallies are counted over.
    private static func earlier(_ tournament: Tournament) -> Tournament {
        var before = tournament
        _ = before.rounds.popLast()
        return before
    }
}
