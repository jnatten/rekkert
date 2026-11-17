import Foundation
import Testing
@testable import RekkertCore

@Suite("What the standings say")
struct StandingsTextTests {
    private let player = Player(name: "Ada")

    @Test func aPointsTableCountsRoundsBenchAndDifference() {
        let standing = Standing(player: player, pointsFor: 30, pointsAgainst: 34, compensation: 8, roundsPlayed: 3, sitOuts: 1)
        #expect(standing.summary(isLadder: false) == "3 played · 1 sat out (+8) · -4")
        #expect(standing.figure(isLadder: false) == 38)
        let unbenched = Standing(player: player, pointsFor: 20, pointsAgainst: 12, compensation: 0, roundsPlayed: 2, sitOuts: 0)
        #expect(unbenched.summary(isLadder: false) == "2 played · +8")
    }

    @Test func aLadderSaysWhereTheyAreAndWhatTheyWon() {
        var standing = Standing(player: player, pointsFor: 9, pointsAgainst: 9, compensation: 0, roundsPlayed: 3, sitOuts: 0)
        standing.roundsWon = 2
        standing.court = 0
        #expect(standing.summary(isLadder: true) == "Court 1 · 2 of 3 won · +0")
        #expect(standing.figure(isLadder: true) == 2)
        standing.court = nil
        #expect(standing.summary(isLadder: true).hasPrefix("Sat out · "))
    }

    @Test func aFriendlyListsOnlyRoundsThatWerePlayed() throws {
        var session = FriendlySession(players: ["A", "B", "C", "D"].map { Player(name: $0) })
        var score = TraditionalState()
        score.games = BySide(a: 1, b: 0)
        session.rounds = [
            FriendlyRound(index: 0, teams: BySide(a: [], b: []), score: score),
            FriendlyRound(index: 1, teams: BySide(a: [], b: [])),
        ]
        #expect(session.playedRounds.map(\.index) == [0])
    }
}
