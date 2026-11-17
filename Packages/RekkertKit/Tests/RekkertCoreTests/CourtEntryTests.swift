import Foundation
import Testing
@testable import RekkertCore

@Suite("Setting a court's score by hand")
struct CourtEntryTests {
    @Test func aCourtPlayedToATotalOffersEveryResult() {
        let results = CourtEntry.results(in: courtsTournament())
        #expect(results.count == 17)
        #expect(results.first == BySide(a: 16, b: 0))
        #expect(results.last == BySide(a: 0, b: 16))
        #expect(results.allSatisfy { $0.total == 16 })
    }

    @Test func noResultsWhenTheScoresNeedNotAddUp() {
        #expect(CourtEntry.results(in: courtsTournament(targetKind: .firstToTarget)).isEmpty)
        #expect(CourtEntry.results(in: makeLadder(players: 8, courts: 2)).isEmpty)
    }

    @Test func onlyATimedLaddersRoundInPlayHasGamesTypedIn() throws {
        let timed = try #require(ladder(ladderLog()))
        #expect(CourtEntry.setsGames(in: timed, round: 0))
        #expect(!CourtEntry.setsGames(in: timed, round: 1), "no such round")
        #expect(!CourtEntry.setsGames(in: try #require(ladder(ladderLog(minutes: nil))), round: 0))
        #expect(!CourtEntry.setsGames(in: try drawingRound(courtsTournament()), round: 0))

        var cancelled = timed
        cancelled.rounds[0].isCancelled = true
        #expect(!CourtEntry.setsGames(in: cancelled, round: 0))
    }

    @Test func theFieldsStartFromTheCourtsScore() throws {
        let t = scoring(try drawingRound(courtsTournament()), BySide(a: 9, b: 5), courts: [1])
        #expect(CourtEntry.entered(in: t, round: 0, court: 1) == BySide(a: 9, b: 5))
        #expect(CourtEntry.entered(in: t, round: 0, court: 0) == BySide(both: 0))
        #expect(CourtEntry.entered(in: t, round: 3, court: 0) == BySide(both: 0))

        var log = ladderLog()
        score(&log, court: 0, repeated([.b], 8))
        #expect(CourtEntry.entered(in: try #require(ladder(log)), round: 0, court: 0) == BySide(a: 0, b: 2))
    }

    @Test func aScoreIsNeverBelowNothing() {
        #expect(CourtEntry.clamped(-3) == 0)
        #expect(CourtEntry.clamped(12) == 12)
        #expect(CourtEntry.range == 0 ... 999)
    }
}
