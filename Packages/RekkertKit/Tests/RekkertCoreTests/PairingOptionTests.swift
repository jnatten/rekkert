import Foundation
import Testing
@testable import RekkertCore

private func session(players count: Int) -> FriendlySession {
    var session = makeFriendly(players: count)
    let p = session.players.map(\.id)
    session.rounds = [FriendlyRound(
        index: 0,
        teams: count >= 4 ? BySide(a: [p[0], p[1]], b: [p[2], p[3]]) : BySide(a: [p[0]], b: [p[1]]),
        sitOuts: Array(p.dropFirst(count >= 4 ? 4 : 2))
    )]
    return session
}

@Suite("The watch's three pairings")
struct PairingOptionTests {
    @Test func threeWithFourCurrentFirst() throws {
        let session = session(players: 4)
        let options = session.pairingOptions()
        #expect(options.count == 3)
        #expect(options.map(\.isCurrent) == [true, false, false])
        #expect(options.first?.teams == session.currentRound?.teams)
    }

    @Test func theFirstPlayerOfSideAKeepsTheSide() {
        let session = session(players: 4)
        let p = session.players.map(\.id)
        #expect(session.pairingOptions().map(\.teams) == [
            BySide(a: [p[0], p[1]], b: [p[2], p[3]]),
            BySide(a: [p[0], p[2]], b: [p[1], p[3]]),
            BySide(a: [p[0], p[3]], b: [p[1], p[2]]),
        ])
    }

    @Test func theSidesAreTheRoundsWhicheverWayItWasDrawn() {
        var session = session(players: 4)
        let p = session.players.map(\.id)
        session.rounds[0].teams = BySide(a: [p[3], p[1]], b: [p[2], p[0]])
        #expect(session.pairingOptions().map(\.teams) == [
            BySide(a: [p[3], p[1]], b: [p[2], p[0]]),
            BySide(a: [p[3], p[0]], b: [p[1], p[2]]),
            BySide(a: [p[3], p[2]], b: [p[0], p[1]]),
        ])
    }

    @Test(arguments: [3, 5, 6])
    func noneWithoutExactlyFour(players: Int) {
        #expect(session(players: players).pairingOptions().isEmpty)
    }

    @Test func noneOnceScored() {
        var session = session(players: 4)
        session.rounds[0].score = session.engine.scoringPoint(.a, in: session.rounds[0].score)
        #expect(session.pairingOptions().isEmpty)
    }

    @Test func noneForTheNextRound() {
        var session = session(players: 4)
        session.rounds[0].isStopped = true
        #expect(session.pairingOptions().isEmpty)
    }
}
