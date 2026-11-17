import Foundation
import Testing
@testable import RekkertCore

private func summary(_ tournament: Tournament, court: Int = 0, round: Int? = nil) throws -> CourtSummary {
    let round = try #require(round.map { tournament.rounds[$0] } ?? tournament.currentRound)
    let match = try #require(round.matches.first { $0.courtIndex == court })
    return CourtSummary(tournament: tournament, round: round, match: match)
}

@Suite("A court in the list of courts")
struct CourtSummaryTests {
    @Test func aCourtInPointsSaysHowFarItHasGot() throws {
        let t = try drawingRound(courtsTournament())
        var court = try summary(t)
        #expect(court.progress == .toPlay)
        #expect(court.progressText == "0 of 16")
        #expect(court.bar == CourtSummary.Bar(parts: BySide(both: 0), left: 16))
        #expect(court.sets == nil)

        court = try summary(scoring(t, BySide(a: 9, b: 5)))
        #expect(court.progress == .inPlay)
        #expect(court.progressText == "14 of 16")
        #expect(court.bar == CourtSummary.Bar(parts: BySide(a: 9, b: 5), left: 2))
    }

    @Test func aPlayedOutCourtIsSettledAndNobodyServes() throws {
        let t = scoring(try drawingRound(courtsTournament()), BySide(a: 12, b: 4))
        let court = try summary(t)
        #expect(court.progress == .settled)
        #expect(court.progressText == nil)
        #expect(court.server == nil)
        #expect(court.bar.left == 0)
    }

    @Test func aConfirmedCourtIsSettledWhateverItsScore() throws {
        var t = scoring(try drawingRound(courtsTournament()), BySide(a: 3, b: 2))
        t.rounds[0].matches[0].isConfirmed = true
        let court = try summary(t)
        #expect(court.isConfirmed)
        #expect(court.progress == .settled)
        #expect(court.bar.left == 0)
        #expect(court.server == nil)
    }

    @Test func firstToTheTargetCountsTheLeader() throws {
        let t = scoring(try drawingRound(courtsTournament(targetKind: .firstToTarget)), BySide(a: 9, b: 5))
        let court = try summary(t)
        #expect(court.progressText == "9 of 16")
        #expect(court.bar == CourtSummary.Bar(parts: BySide(a: 9, b: 5), left: 7))
    }

    @Test func theServerIsNamedAndSpoken() throws {
        let t = try drawingRound(courtsTournament())
        let court = try summary(t)
        let server = try #require(court.server)
        let side = try #require(TeamSide.allCases.first { court.teams[$0].contains { $0.id == server } })
        let name = try #require(t.player(server)?.name)
        #expect(court.spokenNames(side).hasSuffix(", \(name) serving"))
        #expect(!court.spokenNames(side.other).contains("serving"))
        #expect(court.names(side) == court.teams[side].map(\.name).joined(separator: " & "))
    }

    @Test func aLadderCourtShowsItsGamesAndThePointInPlay() throws {
        var log = ladderLog()
        score(&log, court: 1, [.a, .b, .a])
        var court = try summary(try #require(ladder(log)), court: 1)
        #expect(court.sets == [BySide(both: 0)])
        #expect(court.pointInPlay == BySide(a: "30", b: "15"))
        #expect(court.points == nil)
        #expect(court.progressText == nil)
        #expect(court.progress == .inPlay)

        score(&log, court: 1, [.a, .a])
        court = try summary(try #require(ladder(log)), court: 1)
        #expect(court.sets == [BySide(a: 1, b: 0)])
        #expect(court.pointInPlay == nil, "a new game has no point in it yet")
        #expect(court.bar == CourtSummary.Bar(parts: BySide(a: 1, b: 0), left: 0))
    }

    @Test func aLadderCourtLevelAtTheWhistleAwaitsItsDecider() throws {
        var log = ladderLog()
        score(&log, court: 0, repeated([.a], 4))
        log.append(.endRound(round: 0), from: DeviceID(UUID()))
        let t = try #require(ladder(log))
        #expect(try summary(t, court: 1).progress == .decidingPoint)
        let won = try summary(t, court: 0)
        #expect(won.progress == .settled)
        #expect(won.status.winner == .a)
        #expect(won.pointInPlay == nil)
    }
}
