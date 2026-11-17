import Foundation
import Testing
@testable import RekkertCore

@Suite("Picking who sits out")
struct SitOutPickTests {
    @Test func aBenchOfOneIsReplacedByTheNextPick() throws {
        let t = try drawingRound(courtsTournament(players: 9))
        let (first, second) = (t.players[0].id, t.players[1].id)
        var pick = SitOutPick()
        pick.toggle(first, in: t)
        #expect(pick.chosen == [first])
        #expect(!pick.isClosed(second, in: t), "a bench of one is never closed")
        pick.toggle(second, in: t)
        #expect(pick.chosen == [second])
        pick.toggle(second, in: t)
        #expect(pick.chosen.isEmpty)
    }

    @Test func aFullBenchClosesTheRest() throws {
        let t = try drawingRound(courtsTournament(players: 10))
        var pick = SitOutPick()
        pick.toggle(t.players[0].id, in: t)
        #expect(!pick.isClosed(t.players[2].id, in: t))
        pick.toggle(t.players[1].id, in: t)
        #expect(pick.isClosed(t.players[2].id, in: t))
        #expect(!pick.isClosed(t.players[1].id, in: t), "a pick can always be taken back")
        pick.toggle(t.players[2].id, in: t)
        #expect(pick.chosen == [t.players[0].id, t.players[1].id])
    }

    @Test func aFixedPairSitsOutTogether() throws {
        let t = try TournamentEngine.appendingRound(to: makeLadder(players: 10, courts: 2))
        var pick = SitOutPick()
        pick.toggle(t.players[3].id, in: t)
        #expect(pick.chosen == [t.players[2].id, t.players[3].id])
        pick.toggle(t.players[2].id, in: t)
        #expect(pick.chosen.isEmpty)
    }

    @Test func theRoundIsRedrawnOnlyForADifferentBench() throws {
        let t = try drawingRound(courtsTournament(players: 9))
        let drawn = try #require(t.currentRound?.sitOuts.first)
        let other = try #require(t.players.first { $0.id != drawn }?.id)

        #expect(SitOutPick().preview(in: t) == nil)
        #expect(SitOutPick(chosen: [drawn]).redrawn(in: t) == nil, "that is the bench it has")
        #expect(SitOutPick(chosen: [other]).redrawn(in: t) == [other])
        #expect(SitOutPick(chosen: [other]).redrawn(in: scoring(t, courts: [0])) == nil, "play has started")
    }

    @Test func eachRowSaysHowOftenTheyHaveSatOut() throws {
        var t = try drawingRound(courtsTournament(players: 9))
        let drawn = try #require(t.currentRound?.sitOuts.first)
        var notes = SitOutPick.notes(in: t)
        #expect(notes == [drawn: "Drawn to sit out"], "before anything counts, only the draw is worth saying")

        t = try drawingRound(scoring(t))
        let benched = try #require(t.currentRound?.sitOuts.first)
        notes = SitOutPick.notes(in: t)
        #expect(notes[drawn]?.hasPrefix(benched == drawn ? "Drawn to sit out · " : "") == true)
        #expect(notes[drawn]?.hasSuffix("Sat out last round (1× in all)") == true)
        let fresh = try #require(t.players.first { $0.id != drawn && $0.id != benched }?.id)
        #expect(notes[fresh] == "Hasn't sat out yet")
    }

    @Test func theFooterSaysHowTheRestAreChosen() throws {
        #expect(SitOutPick.footer(for: courtsTournament(players: 9)) == "One player sits out. The courts are drawn again around whoever you pick.")
        #expect(SitOutPick.footer(for: courtsTournament(players: 10)).hasPrefix("2 sit out. Any you leave open are chosen fairly"))
    }
}
