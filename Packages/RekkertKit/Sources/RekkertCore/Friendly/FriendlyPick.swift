import Foundation

public enum PickableRound: Sendable, Hashable {
    case inPlay(index: Int)
    case next(index: Int)

    public var index: Int {
        switch self {
        case .inPlay(let index), .next(let index): index
        }
    }
}

/// A line-up being picked on the phone, changed only by swapping two players, so it is whole at
/// every step: every player once, on side A, side B or the bench, the right number a side.
public struct LineupDraft: Sendable, Hashable {
    public let pickable: PickableRound
    public private(set) var teams: BySide<[PlayerID]>
    public private(set) var sitOuts: [PlayerID]
    public let original: RoundPlacement

    init(pickable: PickableRound, teams: BySide<[PlayerID]>, sitOuts: [PlayerID]) {
        self.pickable = pickable
        self.teams = teams
        self.sitOuts = sitOuts
        original = RoundPlacement(courts: [teams], sitOuts: sitOuts)
    }

    public var round: Int { pickable.index }
    public var placement: RoundPlacement { RoundPlacement(courts: [teams], sitOuts: sitOuts) }
    public var isUnchanged: Bool { placement == original }

    public func unkept(in session: FriendlySession) -> [UnkeptRule] {
        session.activeRules.breaks(teams)
    }

    public func swapping(_ one: PlayerID, _ other: PlayerID) -> LineupDraft {
        guard let first = place(of: one), let second = place(of: other), first.slot != second.slot else { return self }
        var next = self
        next.put(other, at: first)
        next.put(one, at: second)
        return next
    }

    private enum Slot: Hashable { case side(TeamSide), bench }

    private func place(of player: PlayerID) -> (slot: Slot, index: Int)? {
        for side in TeamSide.allCases {
            if let index = teams[side].firstIndex(of: player) { return (.side(side), index) }
        }
        return sitOuts.firstIndex(of: player).map { (.bench, $0) }
    }

    private mutating func put(_ player: PlayerID, at place: (slot: Slot, index: Int)) {
        switch place.slot {
        case .side(let side): teams[side][place.index] = player
        case .bench: sitOuts[place.index] = player
        }
    }
}

public struct PairingOption: Sendable, Hashable, Identifiable {
    public let teams: BySide<[PlayerID]>
    public let isCurrent: Bool

    public init(teams: BySide<[PlayerID]>, isCurrent: Bool) {
        self.teams = teams
        self.isCurrent = isCurrent
    }

    public var id: BySide<[PlayerID]> { teams }
}

extension FriendlySession {
    /// The same test the fold makes, so the board never offers a pick the fold would turn away,
    /// save in a race.
    public var pickableRound: PickableRound? {
        guard !isFinished, let round = currentRound else { return nil }
        if round.isFinished { return .next(index: rounds.count) }
        return round.wasPlayed ? nil : .inPlay(index: rounds.count - 1)
    }

    public func lineupDraft() -> LineupDraft? {
        guard let pickable = pickableRound else { return nil }
        let from: FriendlyRound? = switch pickable {
        case .inPlay: currentRound
        case .next: nextDraw()
        }
        guard let from else { return nil }
        return LineupDraft(pickable: pickable, teams: from.teams, sitOuts: from.sitOuts)
    }

    /// With four, the round in play's pairing first, then the other two. The pair holding the
    /// round's first player stays on that player's side.
    public func pairingOptions() -> [PairingOption] {
        guard players.count == 4, case .inPlay? = pickableRound, let round = currentRound,
              round.teams.a.count == 2, round.teams.b.count == 2,
              Set(round.teams.a + round.teams.b) == Set(players.map(\.id)) else { return [] }
        let anchor = round.teams.a[0]
        let others = players.map(\.id).filter { $0 != anchor }
        let current = round.teams.a[1]
        return [PairingOption(teams: round.teams, isCurrent: true)] + others.filter { $0 != current }.map { partner in
            PairingOption(teams: BySide(a: [anchor, partner], b: others.filter { $0 != partner }), isCurrent: false)
        }
    }

    func picking(round index: Int, at: Date?, placed: RoundPlacement) -> FriendlySession? {
        guard !isFinished else { return nil }
        var next = self
        if index == rounds.count, currentRound?.isFinished ?? true {
            guard var round = placed.friendlyRound(for: self) else { return nil }
            round.startedAt = at
            round.picks = 1
            round.earlierLineups = (try? FriendlyScheduler.nextRound(for: self)).map { [RoundPlacement($0)] } ?? []
            next.rounds.append(round)
            return next
        }
        guard index == rounds.count - 1, let old = currentRound, !old.isFinished, !old.wasPlayed,
              RoundPlacement(old) != placed,
              var round = placed.friendlyRound(for: self, index: index) else { return nil }
        round.startedAt = old.startedAt
        round.picks = old.picks + 1
        round.earlierLineups = old.earlierLineups + [RoundPlacement(old)]
        next.rounds[index] = round
        return next
    }

    /// The first point of a round, scored by a device that had not yet received its later picks,
    /// takes the round back to the line-up that device was scoring. Every device folds the same
    /// points, so every device cancels the same picks (research D-12).
    mutating func cancellingPicks(in index: Int, scoredOn lineup: Int?) {
        let seen = lineup ?? 0
        guard !isFinished, rounds.indices.contains(index), seen >= 0 else { return }
        let round = rounds[index]
        guard !round.isFinished, !round.wasPlayed, seen < round.picks,
              round.earlierLineups.indices.contains(seen),
              let teams = round.earlierLineups[seen].courts.first else { return }
        rounds[index].teams = teams
        rounds[index].sitOuts = round.earlierLineups[seen].sitOuts
        rounds[index].earlierLineups = Array(round.earlierLineups.prefix(seen))
        rounds[index].picks = seen
        rounds[index].unkept = activeRules.breaks(teams)
    }
}
