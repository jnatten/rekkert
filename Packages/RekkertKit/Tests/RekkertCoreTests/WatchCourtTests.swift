import Foundation
import Testing
@testable import RekkertCore

private func notice(
    trouble: String? = nil,
    elsewhere: Bool = false,
    host: String? = nil,
    canEndSession: Bool = true,
    hosting: HostingStatus? = nil
) -> String? {
    WatchCourt.notice(
        linkTrouble: trouble,
        isPhoneOnAnotherMatch: elsewhere,
        phonesHostName: host,
        canEndSession: canEndSession,
        hosting: hosting
    )
}

private func sharing(_ count: Int, limit: Int? = nil, isSharing: Bool = true) -> HostingStatus {
    HostingStatus(
        isSharing: isSharing,
        participants: (0 ..< count).map { _ in ParticipantSummary(id: DeviceID(UUID()), name: nil, state: .inStep) },
        canShare: true,
        limit: limit
    )
}

@Suite("A court on the wrist")
struct WatchCourtTests {
    @Test func onlyATournamentCourtIsOneOfSeveral() throws {
        #expect(WatchCourt.isOneOfSeveralCourts(in: .tournament(try drawingRound(courtsTournament()))))
        #expect(!WatchCourt.isOneOfSeveralCourts(in: .friendly(try draw(makeFriendly(players: 4), rounds: 1))))
        #expect(!WatchCourt.isOneOfSeveralCourts(in: nil))
    }

    @Test func anAmericanoCourtCanBePutRightUntilItIsSettled() throws {
        var t = try drawingRound(courtsTournament())
        let state = SessionState.tournament(t)
        let snapshot = try #require(ScoreboardSnapshot.make(from: state, round: 0, court: 0))
        #expect(WatchCourt.canCorrect(snapshot, in: state, canScore: true))
        #expect(!WatchCourt.canCorrect(snapshot, in: state, canScore: false))

        t.rounds[0].matches[0].isConfirmed = true
        let settled = SessionState.tournament(t)
        #expect(!WatchCourt.canCorrect(try #require(ScoreboardSnapshot.make(from: settled, round: 0, court: 0)), in: settled, canScore: true))
    }

    @Test func aLadderOrAMatchIsNotCorrectedFromTheWrist() throws {
        let ladderState = SessionState.tournament(try #require(ladder(ladderLog())))
        #expect(!WatchCourt.canCorrect(try #require(ScoreboardSnapshot.make(from: ladderState, round: 0, court: 0)), in: ladderState, canScore: true))

        let match = SessionState.traditional(TraditionalSession(rules: TraditionalRules(), teams: BySide(a: .home, b: .away)))
        #expect(!WatchCourt.canCorrect(try #require(ScoreboardSnapshot.make(from: match)), in: match, canScore: true))
    }

    @Test func theLinkComesFirst() {
        #expect(notice(trouble: "Looking for the match…", elsewhere: true, hosting: sharing(2)) == "Looking for the match…")
    }

    @Test func aPhoneOnAnotherMatchIsSaid() {
        #expect(notice(elsewhere: true, host: "Kari", hosting: sharing(2)) == "Your iPhone is on Kari's match")
        #expect(notice(elsewhere: true) == "Your iPhone is on a shared match")
        #expect(WatchCourt.phonesMatch(host: nil) == "Your iPhone is on a shared match")
    }

    @Test func theHostSeesWhoIsOn() {
        #expect(notice(hosting: sharing(2, limit: 4)) == "Sharing · 2 of 4")
        #expect(notice(hosting: sharing(3)) == "Sharing · 3 on")
        #expect(notice(hosting: sharing(2, isSharing: false)) == nil)
        #expect(notice(canEndSession: false, hosting: sharing(2)) == nil, "a guest's wrist says nothing of the host's sharing")
        #expect(notice() == nil, "in step, nothing is said at all")
    }

    @Test func theNewLookWarnsOfTroubleOnly() {
        #expect(WatchCourt.linkTrouble(linkTrouble: "Looking for the match…", isPhoneOnAnotherMatch: true, phonesHostName: "Kari") == "Looking for the match…")
        #expect(WatchCourt.linkTrouble(linkTrouble: nil, isPhoneOnAnotherMatch: true, phonesHostName: "Kari") == "Your iPhone is on Kari's match")
        #expect(WatchCourt.linkTrouble(linkTrouble: nil, isPhoneOnAnotherMatch: true, phonesHostName: nil) == "Your iPhone is on a shared match")
        #expect(WatchCourt.linkTrouble(linkTrouble: nil, isPhoneOnAnotherMatch: false, phonesHostName: nil) == nil)
    }

    @Test func theNewLookNeverSaysWhoIsOn() {
        #expect(notice(hosting: sharing(2, limit: 4)) == "Sharing · 2 of 4", "the classic look still does")
        #expect(WatchCourt.linkTrouble(linkTrouble: nil, isPhoneOnAnotherMatch: false, phonesHostName: nil) == nil, "hosting is no trouble")
    }
}
