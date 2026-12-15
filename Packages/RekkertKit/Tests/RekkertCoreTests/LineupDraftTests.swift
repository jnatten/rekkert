import Foundation
import Testing
@testable import RekkertCore

private func session(players count: Int, teams: (([PlayerID]) -> BySide<[PlayerID]>)? = nil, stopped: Bool = false) throws -> FriendlySession {
    var session = try draw(makeFriendly(players: count), rounds: 1)
    if let teams {
        let ids = session.players.map(\.id)
        let on = teams(ids)
        session.rounds[0].teams = on
        session.rounds[0].sitOuts = ids.filter { !(on.a + on.b).contains($0) }
    }
    session.rounds[0].isStopped = stopped
    return session
}

private func isWhole(_ draft: LineupDraft, in session: FriendlySession) -> Bool {
    let placed = draft.teams.a + draft.teams.b + draft.sitOuts
    return placed.count == session.players.count
        && Set(placed) == Set(session.players.map(\.id))
        && draft.teams.a.count == session.teamSize
        && draft.teams.b.count == session.teamSize
        && draft.sitOuts.count == session.sitOutCount
}

@Suite("Picking by swapping")
struct LineupDraftTests {
    @Test(arguments: 3 ... 8)
    func everySwapKeepsTheLineUpWhole(players: Int) throws {
        let session = try session(players: players)
        let start = try #require(session.lineupDraft())
        let ids = session.players.map(\.id)
        for one in ids {
            for other in ids {
                let once = start.swapping(one, other)
                #expect(isWhole(once, in: session))
                for third in ids {
                    #expect(isWhole(once.swapping(other, third), in: session))
                }
            }
        }
    }

    @Test func swappingAcrossTheSidesRePartners() throws {
        let session = try session(players: 4) { BySide(a: [$0[0], $0[1]], b: [$0[2], $0[3]]) }
        let p = session.players.map(\.id)
        let draft = try #require(session.lineupDraft()).swapping(p[0], p[2])
        #expect(draft.teams == BySide(a: [p[2], p[1]], b: [p[0], p[3]]))
        #expect(!draft.isUnchanged)
        #expect(draft.pickable == .inPlay(index: 0))
        #expect(draft.round == 0)
    }

    @Test func noOpSwaps() throws {
        let session = try session(players: 6) { BySide(a: [$0[0], $0[1]], b: [$0[2], $0[3]]) }
        let p = session.players.map(\.id)
        let start = try #require(session.lineupDraft())
        #expect(start.swapping(p[0], p[1]) == start, "two partners")
        #expect(start.swapping(p[4], p[5]) == start, "two players sitting out")
        #expect(start.swapping(p[0], PlayerID()) == start, "somebody who is not in the friendly")
        #expect(start.swapping(p[0], p[0]) == start)
    }

    @Test func swappingWithTheBench() throws {
        let session = try session(players: 5) { BySide(a: [$0[0], $0[1]], b: [$0[2], $0[3]]) }
        let p = session.players.map(\.id)
        let draft = try #require(session.lineupDraft()).swapping(p[0], p[4])
        #expect(draft.teams == BySide(a: [p[4], p[1]], b: [p[2], p[3]]))
        #expect(draft.sitOuts == [p[0]])
    }

    @Test func isUnchangedAfterSwappingBack() throws {
        let session = try session(players: 5)
        let p = session.players.map(\.id)
        let start = try #require(session.lineupDraft())
        #expect(start.isUnchanged)
        let there = start.swapping(p[0], p[3])
        let back = there.swapping(p[3], p[0])
        #expect(back.isUnchanged)
    }

    @Test func placementIsWhatItShows() throws {
        let session = try session(players: 6)
        let p = session.players.map(\.id)
        let draft = try #require(session.lineupDraft()).swapping(p[1], p[5])
        #expect(draft.placement == RoundPlacement(courts: [draft.teams], sitOuts: draft.sitOuts))
    }

    @Test func aNextRoundDraftStartsFromTheOffer() throws {
        let session = try session(players: 5, stopped: true)
        let offer = try #require(session.nextDraw())
        let draft = try #require(session.lineupDraft())
        #expect(draft.pickable == .next(index: 1))
        #expect(draft.teams == offer.teams)
        #expect(draft.sitOuts == offer.sitOuts)
        #expect(draft.isUnchanged)
    }

    @Test func unkeptPreviewsTheRules() throws {
        var session = try session(players: 4) { BySide(a: [$0[0], $0[1]], b: [$0[2], $0[3]]) }
        let p = session.players.map(\.id)
        session.pairingRules = [PairingRule(kind: .apart, players: [p[0], p[2]])]
        let start = try #require(session.lineupDraft())
        #expect(start.unkept(in: session).isEmpty)
        let together = start.swapping(p[1], p[2])
        #expect(together.unkept(in: session).count == 1)
    }

    @Test func singlesWithThree() throws {
        let session = try session(players: 3)
        let start = try #require(session.lineupDraft())
        #expect(start.teams.a.count == 1)
        #expect(start.teams.b.count == 1)
        #expect(start.sitOuts.count == 1)
        let out = start.sitOuts[0]
        let swapped = start.swapping(out, start.teams.a[0])
        #expect(swapped.teams.a == [out])
        #expect(swapped.sitOuts == [start.teams.a[0]])
    }

    @Test func nothingToDraftOnceScored() throws {
        var session = try session(players: 4)
        session.rounds[0].score = session.engine.scoringPoint(.a, in: session.rounds[0].score)
        #expect(session.lineupDraft() == nil)
    }
}
