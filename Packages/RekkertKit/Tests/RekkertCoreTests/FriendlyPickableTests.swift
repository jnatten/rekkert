import Foundation
import Testing
@testable import RekkertCore

private let device = DeviceID(UUID(uuidString: "BBBBBBBB-0000-0000-0000-000000000010")!)

private func friendly(_ log: MatchLog) -> FriendlySession? {
    guard case .friendly(let session)? = SessionReducer.state(of: log) else { return nil }
    return session
}

private func started(warmingUp: Bool = false) -> MatchLog {
    var log = MatchLog()
    log.append(.configure(.friendly(makeFriendly(players: 4)), at: Date(timeIntervalSince1970: 1_000), warmup: warmingUp), from: device)
    log.drawFriendlyRound(from: device)
    return log
}

@Suite("What can be picked")
struct FriendlyPickableTests {
    @Test func nothingBeforeTheFirstRoundOrAfterTheEnd() {
        #expect(makeFriendly(players: 4).pickableRound == nil)

        var log = started()
        log.append(.finish(archive: true), from: device)
        #expect(friendly(log)?.pickableRound == nil)
    }

    @Test func theRoundInPlayOnceDrawn() {
        #expect(friendly(started())?.pickableRound == .inPlay(index: 0))
    }

    @Test func theRoundInPlayDuringWarmUp() {
        let log = started(warmingUp: true)
        #expect(SessionReducer.state(of: log)?.warmingUpSince != nil)
        #expect(friendly(log)?.pickableRound == .inPlay(index: 0))
    }

    @Test func notOnceAPointIsScoredAndAgainWhenItIsUndone() {
        var log = started()
        let point = log.append(.point(round: 0, court: 0, team: .a), from: device)
        #expect(friendly(log)?.pickableRound == nil)
        log.append(.undo(point.id), from: device)
        #expect(friendly(log)?.pickableRound == .inPlay(index: 0))
    }

    @Test func theNextRoundOnceStopped() {
        var log = started()
        log.append(.point(round: 0, court: 0, team: .a), from: device)
        log.append(.endRound(round: 0), from: device)
        #expect(friendly(log)?.pickableRound == .next(index: 1))
    }

    @Test func theNextRoundOnceWon() throws {
        var log = started()
        for _ in 0 ..< 200 where friendly(log)?.currentRound?.isFinished == false {
            log.append(.point(round: 0, court: 0, team: .a), from: device)
        }
        #expect(friendly(log)?.currentRound?.score.isFinished == true)
        #expect(friendly(log)?.pickableRound == .next(index: 1))
    }
}
