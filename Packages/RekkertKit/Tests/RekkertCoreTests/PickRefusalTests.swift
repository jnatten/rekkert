import Foundation
import Testing
@testable import RekkertCore

private let early = DeviceID(UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000011")!)
private let late = DeviceID(UUID(uuidString: "CCCCCCCC-0000-0000-0000-000000000011")!)

private func friendlyLog(players: Int = 4) -> MatchLog {
    var log = MatchLog(sessionID: UUID(uuidString: "55555555-0000-0000-0000-000000000011")!)
    log.append(.configure(.friendly(makeFriendly(players: players))), from: late)
    log.drawFriendlyRound(from: late)
    return log
}

private func friendly(_ log: MatchLog) -> FriendlySession? {
    guard case .friendly(let session)? = SessionReducer.state(of: log) else { return nil }
    return session
}

private func repicked(_ log: MatchLog) -> RoundPlacement? {
    guard let draft = friendly(log)?.lineupDraft() else { return nil }
    return draft.swapping(draft.teams.a[0], draft.teams.b[0]).placement
}

private func merged(_ one: MatchLog, _ other: MatchLog) -> MatchLog {
    var result = one
    result.merge(Array(other.events.values))
    return result
}

@Suite("A pick that did not take")
struct PickRefusalTests {
    @Test func aPointSortedFirstIsRoundStarted() throws {
        let base = friendlyLog()
        let picked = try #require(repicked(base))
        var phone = base
        var watch = base
        watch.append(.point(round: 0, court: 0, team: .a), from: early)
        phone.append(.pickRound(round: 0, placed: picked), from: late)
        #expect(phone.refusedPick(by: late) == nil, "on its own the pick took")
        #expect(merged(phone, watch).refusedPick(by: late) == .roundStarted)
    }

    @Test func aPointScoredWithoutThePickIsRoundStarted() throws {
        let base = friendlyLog()
        let picked = try #require(repicked(base))
        var phone = base
        var watch = base
        phone.append(.pickRound(round: 0, placed: picked), from: early)
        watch.append(.point(round: 0, court: 0, team: .a), from: late)
        let log = merged(phone, watch)
        #expect(friendly(log)?.currentRound?.picks == 0, "the pick folded, then the point cancelled it")
        #expect(log.refusedPick(by: early) == .roundStarted)
    }

    @Test func aListChangeIsListChanged() throws {
        let base = friendlyLog(players: 5)
        let picked = try #require(repicked(base))
        var phone = base
        var other = base
        var shorter = try #require(friendly(base))
        shorter.players.removeLast()
        other.append(.configure(.friendly(shorter)), from: early)
        phone.append(.pickRound(round: 0, placed: picked), from: late)
        #expect(merged(phone, other).refusedPick(by: late) == .listChanged)
    }

    @Test func anIdenticalPickFromAnotherDeviceIsNotRefused() throws {
        let base = friendlyLog()
        let picked = try #require(repicked(base))
        var one = base
        var other = base
        one.append(.pickRound(round: 0, placed: picked), from: early)
        other.append(.pickRound(round: 0, placed: picked), from: late)
        let log = merged(one, other)
        #expect(log.refusedPick(by: early) == nil)
        #expect(log.refusedPick(by: late) == nil)
    }

    @Test func aLaterPickByAnotherDeviceIsNotRefused() throws {
        var log = friendlyLog()
        let first = try #require(repicked(log))
        log.append(.pickRound(round: 0, placed: first), from: early)
        let second = try #require(repicked(log))
        log.append(.pickRound(round: 0, placed: second), from: late)
        #expect(log.refusedPick(by: early) == nil)
        #expect(log.refusedPick(by: late) == nil)
    }

    @Test func anUndonePickIsNotRefused() throws {
        let base = friendlyLog()
        let picked = try #require(repicked(base))
        var phone = base
        var watch = base
        watch.append(.point(round: 0, court: 0, team: .a), from: early)
        let pick = phone.append(.pickRound(round: 0, placed: picked), from: late)
        var log = merged(phone, watch)
        log.append(.undo(pick.id), from: late)
        #expect(log.refusedPick(by: late) == nil)
    }

    @Test func onlyThePickersOwnPickCounts() throws {
        let base = friendlyLog()
        let picked = try #require(repicked(base))
        var phone = base
        var watch = base
        watch.append(.point(round: 0, court: 0, team: .a), from: early)
        phone.append(.pickRound(round: 0, placed: picked), from: late)
        #expect(merged(phone, watch).refusedPick(by: early) == nil)
    }

    @Test func theRefusalNamesItsEvent() throws {
        let base = friendlyLog()
        let picked = try #require(repicked(base))
        var phone = base
        var watch = base
        watch.append(.point(round: 0, court: 0, team: .a), from: early)
        let pick = phone.append(.pickRound(round: 0, placed: picked), from: late)
        let refused = try #require(merged(phone, watch).lastRefusedPick(by: late))
        #expect(refused.event == pick.id)
        #expect(refused.refusal == .roundStarted)
        #expect(refused.round == 0)
    }
}
