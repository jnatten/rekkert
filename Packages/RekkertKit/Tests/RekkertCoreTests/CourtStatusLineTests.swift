import Foundation
import Testing
@testable import RekkertCore

@Suite("The court status, short")
struct CourtStatusLineTests {
    @Test func theRoundBecomesItsInitial() {
        #expect(ScoreboardSnapshot.compact("Round 3 · 7 to play") == "R3 · 7 to play")
        #expect(ScoreboardSnapshot.compact("Round 3 · Ada & Bob won") == "R3 · Ada & Bob won")
        #expect(ScoreboardSnapshot.compact("Round 2 · stopped") == "R2 · stopped")
        #expect(ScoreboardSnapshot.compact("Round 3 · deciding point") == "R3 · deciding point")
        #expect(ScoreboardSnapshot.compact("Round 12") == "R12")
    }

    @Test func tiebreaksAndSuddenDeathBecomeTheirInitials() {
        #expect(ScoreboardSnapshot.compact("Tiebreak to 7") == "TB 7")
        #expect(ScoreboardSnapshot.compact("Super tiebreak to 10") == "STB 10")
        #expect(ScoreboardSnapshot.compact("Round 2 · tiebreak to 7") == "R2 · TB 7")
        #expect(ScoreboardSnapshot.compact("Round 2 · super tiebreak to 10") == "R2 · STB 10")
        #expect(ScoreboardSnapshot.compact("Set 2 · sudden death") == "Set 2 · SD")
        #expect(ScoreboardSnapshot.compact("Round 4 · sudden death") == "R4 · SD")
    }

    @Test func whatIsAlreadyShortStaysAsItIs() {
        #expect(ScoreboardSnapshot.compact("Set 2") == "Set 2")
        #expect(ScoreboardSnapshot.compact("11 to play") == "11 to play")
        #expect(ScoreboardSnapshot.compact("Us won") == "Us won")
        #expect(ScoreboardSnapshot.compact("All square") == "All square")
        #expect(ScoreboardSnapshot.compact("Round robin") == "Round robin", "only a round number is shortened")
    }

    @Test func anAmericanoCourtReadsShort() throws {
        let state = SessionState.tournament(try drawingRound(courtsTournament()))
        let snapshot = try #require(ScoreboardSnapshot.make(from: state, round: 0, court: 0))
        #expect(snapshot.detail.hasPrefix("Round 1 · "))
        #expect(snapshot.compactDetail.hasPrefix("R1 · "))
        #expect(snapshot.compactDetail.hasSuffix("to play"))
    }

    @Test func aMatchReadsTheSame() throws {
        let state = SessionState.traditional(TraditionalSession(rules: TraditionalRules(), teams: BySide(a: .home, b: .away)))
        let snapshot = try #require(ScoreboardSnapshot.make(from: state))
        #expect(snapshot.detail == "Set 1")
        #expect(snapshot.compactDetail == "Set 1")
    }
}
