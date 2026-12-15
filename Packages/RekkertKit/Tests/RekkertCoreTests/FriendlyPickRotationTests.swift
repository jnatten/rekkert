import Foundation
import Testing
@testable import RekkertCore

/// A friendly folded event by event, as every device folds it, without replaying the whole log
/// for each round.
private struct Evening {
    private(set) var state: SessionState?

    init(players: Int, rules: ([PlayerID]) -> [PairingRule] = { _ in [] }) {
        var session = makeFriendly(players: players)
        session.pairingRules = rules(session.players.map(\.id))
        apply(.configure(.friendly(session)))
    }

    var session: FriendlySession {
        guard case .friendly(let session)? = state else { fatalError("not a friendly") }
        return session
    }

    var ids: [PlayerID] { session.players.map(\.id) }

    mutating func apply(_ kind: EventKind) {
        SessionReducer.apply(kind, to: &state)
    }

    mutating func draw() {
        let current = session
        apply(.nextRound(after: current.rounds.count - 1, placed: current.nextDraw().map(RoundPlacement.init)))
    }

    mutating func pick(_ teams: BySide<[PlayerID]>, sittingOut sitOuts: [PlayerID] = []) {
        apply(.pickRound(round: session.rounds.count - 1, placed: RoundPlacement(courts: [teams], sitOuts: sitOuts)))
    }

    /// One point, stamped with the line-up as the store stamps it, and the round called there.
    mutating func finish() {
        let current = session
        guard let round = current.currentRound else { return }
        apply(.point(round: round.index, court: 0, team: .a, lineup: round.picks > 0 ? round.picks : nil))
        apply(.endRound(round: round.index))
    }

    mutating func play(rounds count: Int) {
        for _ in 0 ..< count {
            draw()
            finish()
        }
    }
}

private func counts(_ rounds: some Sequence<FriendlyRound>) -> [Set<Set<PlayerID>>: Int] {
    rounds.reduce(into: [:]) { $0[partition($1), default: 0] += 1 }
}

/// The three ways four can pair up, each in both orientations.
private func orientedLineUps(_ p: [PlayerID]) -> [BySide<[PlayerID]>] {
    let three = [
        BySide(a: [p[0], p[1]], b: [p[2], p[3]]),
        BySide(a: [p[0], p[2]], b: [p[1], p[3]]),
        BySide(a: [p[0], p[3]], b: [p[1], p[2]]),
    ]
    return three + three.map { BySide(a: $0.b, b: $0.a) }
}

private func combinations(of ids: [PlayerID], choosing count: Int) -> [[PlayerID]] {
    guard count > 0 else { return [[]] }
    guard ids.count >= count else { return [] }
    let first = ids[0]
    let rest = Array(ids.dropFirst())
    return combinations(of: rest, choosing: count - 1).map { [first] + $0 } + combinations(of: rest, choosing: count)
}

/// The drawn teams with the newly benched replaced, in list order, by those coming on.
private func teams(around round: FriendlyRound, benching bench: [PlayerID], of ids: [PlayerID]) -> BySide<[PlayerID]> {
    let benched = Set(bench)
    var coming = ids.filter { !benched.contains($0) && !(round.teams.a + round.teams.b).contains($0) }.makeIterator()
    let fill: ([PlayerID]) -> [PlayerID] = { side in side.map { benched.contains($0) ? coming.next()! : $0 } }
    return BySide(a: fill(round.teams.a), b: fill(round.teams.b))
}

private struct FixedSeed: RandomNumberGenerator {
    var inner: SeededGenerator
    mutating func next() -> UInt64 { inner.next() }
}

private func spread(_ session: FriendlySession) -> Int {
    let sat = benchCounts(session).values
    return (sat.max() ?? 0) - (sat.min() ?? 0)
}

private func greatestCommonDivisor(_ one: Int, _ two: Int) -> Int {
    two == 0 ? one : greatestCommonDivisor(two, one % two)
}

@Suite("The rotation after a pick")
struct FriendlyPickRotationTests {
    // MARK: - Four players (User Story 2)

    @Test func theUsersExample() throws {
        var evening = Evening(players: 4)
        let p = evening.ids
        let picked = BySide(a: [p[2], p[1]], b: [p[0], p[3]])
        evening.draw()
        evening.pick(picked)
        evening.finish()
        evening.play(rounds: 11)

        let rounds = evening.session.rounds
        #expect(rounds.count == 12)
        #expect(rounds[0].teams == picked, "C & B vs A & D")
        let others = Set(orientedLineUps(p).prefix(3).map { [Set($0.a), Set($0.b)] as Set }).subtracting([partition(rounds[0])])
        #expect([partition(rounds[1]), partition(rounds[2])] as Set == others, "the other two come next, in either order")
        for index in [3, 6, 9] {
            #expect(rounds[index].teams == picked, "round \(index + 1) is C & B vs A & D again, on the same sides")
        }
        #expect(counts(rounds).values.sorted() == [4, 4, 4])
    }

    @Test func aReplacedDrawCountsForNothing() throws {
        var evening = Evening(players: 4)
        evening.draw()
        let drawn = try #require(evening.session.currentRound)
        let picked = BySide(a: [drawn.teams.b[0], drawn.teams.a[1]], b: [drawn.teams.a[0], drawn.teams.b[1]])
        evening.pick(picked)
        evening.finish()
        evening.play(rounds: 2)

        let rounds = evening.session.rounds
        #expect(partition(rounds[0]) != partition(drawn))
        #expect(Set([partition(rounds[1]), partition(rounds[2])]).contains(partition(drawn)), "the line-up drawn and replaced is still to come")
        #expect(Set(rounds.map(partition)).count == 3)
    }

    @Test func aRepeatPickAtRoundFour() throws {
        var evening = Evening(players: 4)
        evening.play(rounds: 3)
        let first = evening.session.rounds.map(\.teams)
        evening.draw()
        #expect(evening.session.currentRound?.teams == first[0], "round 4 would have been round 1's line-up")
        evening.pick(first[1])
        evening.finish()
        evening.play(rounds: 2)

        let rounds = evening.session.rounds
        #expect(rounds[4].teams == first[0])
        #expect(rounds[5].teams == first[2])
        #expect(counts(rounds).values.sorted() == [2, 2, 2])
    }

    @Test(arguments: 0 ..< 10)
    func fourPlayerSweep(pickedAt index: Int) throws {
        for which in 0 ..< 6 {
            var evening = Evening(players: 4)
            evening.play(rounds: index)
            evening.draw()
            let picked = orientedLineUps(evening.ids)[which]
            evening.pick(picked)
            evening.finish()
            for _ in index + 1 ..< 30 {
                evening.draw()
                evening.finish()
                let played = evening.session.rounds
                guard played.count >= index + 3 else { continue }
                let tally = counts(played).values
                let spread = (tally.max() ?? 0) - (Set(played.map(partition)).count == 3 ? (tally.min() ?? 0) : 0)
                #expect(spread <= 1, "picked \(picked) at round \(index + 1); after round \(played.count): \(tally.sorted())")
            }
        }
    }

    @Test func aRuleBreakingPickIsSaidAndNeverReplayed() throws {
        var evening = Evening(players: 4) { [PairingRule(kind: .apart, players: [$0[0], $0[1]])] }
        let p = evening.ids
        evening.draw()
        evening.pick(BySide(a: [p[0], p[1]], b: [p[2], p[3]]))
        let picked = try #require(evening.session.currentRound)
        #expect(picked.unkept.count == 1, "the round says it breaks the rule")
        evening.finish()
        evening.play(rounds: 19)

        let later = evening.session.rounds.dropFirst()
        #expect(!later.contains { partition($0).contains([p[0], p[1]]) })
        #expect(Set(later.map(partition)).count == 2)
        for (one, next) in zip(later, later.dropFirst()) {
            #expect(partition(one) != partition(next), "the two allowed line-ups take turns")
        }
    }

    @Test func theForecastCountsAPickedRound() throws {
        var evening = Evening(players: 4) { [PairingRule(kind: .apart, players: [$0[0], $0[1]])] }
        let p = evening.ids
        evening.draw()
        evening.pick(BySide(a: [p[0], p[1]], b: [p[2], p[3]]))
        evening.finish()
        let forecast = try #require(evening.session.forecast())
        var ahead = evening
        ahead.play(rounds: forecast.rounds)
        let drawn = ahead.session.rounds.suffix(forecast.rounds)
        #expect(forecast.breaking == drawn.filter { !$0.unkept.isEmpty }.count)
        #expect(forecast.breaking == 0)
    }

    // MARK: - More players than seats (User Story 4)

    @Test func sixPlayersAPickedBench() throws {
        var evening = Evening(players: 6)
        evening.draw()
        let drawn = try #require(evening.session.currentRound)
        let coming = drawn.sitOuts[0]
        let going = drawn.teams.a[0]
        evening.pick(
            BySide(a: [coming, drawn.teams.a[1]], b: drawn.teams.b),
            sittingOut: [going] + drawn.sitOuts.dropFirst()
        )
        evening.finish()
        evening.play(rounds: 5)

        #expect(benchCounts(evening.session).values.allSatisfy { $0 == 2 }, "\(benchCounts(evening.session))")
    }

    @Test(arguments: 5 ... 8)
    func aPickedRoundIsDrawnAroundAsIfDrawn(players: Int) throws {
        var evening = Evening(players: players)
        evening.play(rounds: 2)
        evening.draw()
        let drawn = try #require(evening.session.currentRound)
        let bench = Array(evening.ids.reversed().prefix(players - 4))
        let picked = teams(around: drawn, benching: bench, of: evening.ids)
        evening.pick(picked, sittingOut: evening.ids.filter(bench.contains))
        evening.finish()

        var asDrawn = evening.session
        asDrawn.rounds[2].picks = 0
        asDrawn.rounds[2].earlierLineups = []
        asDrawn = try draw(asDrawn, rounds: 6)
        evening.play(rounds: 6)

        let picks = evening.session.rounds.dropFirst(3).map { [$0.teams.a, $0.teams.b, $0.sitOuts] }
        let draws = asDrawn.rounds.dropFirst(3).map { [$0.teams.a, $0.teams.b, $0.sitOuts] }
        #expect(picks == draws, "partners, opponents and bench count exactly as a drawn round's")
    }

    @Test(arguments: 5 ... 12)
    func benchSweep(players: Int) throws {
        let rotation = players / greatestCommonDivisor(players, 4)
        var generator = FixedSeed(inner: SeededGenerator(seed: UInt64(players) * 7_919))
        for index in 0 ..< 6 {
            var before = Evening(players: players)
            before.play(rounds: index)
            before.draw()
            let ids = before.ids
            let benches = players <= 8
                ? combinations(of: ids, choosing: players - 4)
                : (0 ..< 50).map { _ in Array(ids.shuffled(using: &generator).prefix(players - 4)) }
            let drawn = try #require(before.session.currentRound)
            for bench in benches {
                var evening = before
                evening.pick(teams(around: drawn, benching: bench, of: ids), sittingOut: ids.filter(bench.contains))
                evening.finish()
                evening.play(rounds: rotation)
                #expect(spread(evening.session) <= 1, "\(players) players, bench \(bench) picked at round \(index + 1): \(benchCounts(evening.session))")
            }
        }
    }

    @Test func threePlayerSingles() throws {
        var evening = Evening(players: 3)
        evening.draw()
        let drawn = try #require(evening.session.currentRound)
        let out = drawn.sitOuts[0]
        let benched = drawn.teams.a[0]
        evening.pick(BySide(a: [out], b: drawn.teams.b), sittingOut: [benched])
        #expect(evening.session.currentRound?.sitOuts == [benched])
        evening.finish()
        evening.draw()
        #expect(evening.session.currentRound?.sitOuts != [benched], "whoever has sat out least sits out next")
    }
}
