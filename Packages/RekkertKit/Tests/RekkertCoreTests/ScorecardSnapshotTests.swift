import Foundation
import Testing
@testable import RekkertCore

private let device = DeviceID()

private func snapshot(_ setup: SessionSetup) -> ScoreboardSnapshot? {
    var log = MatchLog()
    log.append(.configure(setup), from: device)
    return SessionReducer.state(of: log).flatMap { ScoreboardSnapshot.make(from: $0) }
}

@Suite("What a scorecard needs to know about the match")
struct ScorecardSnapshotTests {
    @Test(arguments: [(1, 1), (2, 3), (3, 5)])
    func aMatchSaysHowManySetsItCanTake(setsToWin: Int, sets: Int) throws {
        let board = try #require(snapshot(.traditional(
            rules: TraditionalRules(setsToWin: setsToWin, deuceRule: .starPoint),
            teams: BySide(a: .home, b: .away)
        )))
        #expect(board.setsInMatch == sets)
        #expect(board.deuceRule == .starPoint)
    }

    @Test func aWinnerCourtSaysItsRuleButHasNoSets() throws {
        let board = try #require(snapshot(.winnerCourt(rules: WinnerCourtRules(deuceRule: .goldenPoint), teams: BySide(a: .home, b: .away))))
        #expect(board.setsInMatch == nil)
        #expect(board.deuceRule == .goldenPoint)
    }

    @Test func aLadderMatchRoundSaysHowManySetsItCanTake() throws {
        let log = ladderLog(minutes: nil, rules: TraditionalRules(setsToWin: 2, gamesPerSet: 4, deuceRule: .goldenPoint))
        let court = try #require(board(log, court: 0))
        #expect(court.setsInMatch == 3)
        #expect(court.deuceRule == .goldenPoint)
    }

    @Test func aTimedLadderRoundHasNoSets() throws {
        let court = try #require(board(ladderLog(), court: 0))
        #expect(court.setsInMatch == nil)
    }
}
