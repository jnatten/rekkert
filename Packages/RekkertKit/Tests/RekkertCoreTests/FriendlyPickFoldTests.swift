import Foundation
import Testing
@testable import RekkertCore

private let early = DeviceID(UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000010")!)
private let late = DeviceID(UUID(uuidString: "CCCCCCCC-0000-0000-0000-000000000010")!)
private let drawnAt = Date(timeIntervalSince1970: 1_000)
private let pickedAt = Date(timeIntervalSince1970: 2_000)

private func friendlyLog(players: Int = 4, rules: ([PlayerID]) -> [PairingRule] = { _ in [] }) -> MatchLog {
    var session = makeFriendly(players: players)
    session.pairingRules = rules(session.players.map(\.id))
    var log = MatchLog(sessionID: UUID(uuidString: "44444444-0000-0000-0000-000000000010")!)
    log.append(.configure(.friendly(session)), from: late)
    log.drawFriendlyRound(from: late, at: drawnAt)
    return log
}

private func friendly(_ log: MatchLog) -> FriendlySession? {
    guard case .friendly(let session)? = SessionReducer.state(of: log) else { return nil }
    return session
}

private func swapped(_ teams: BySide<[PlayerID]>) -> BySide<[PlayerID]> {
    var a = teams.a
    var b = teams.b
    (a[0], b[0]) = (b[0], a[0])
    return BySide(a: a, b: b)
}

private func repicked(_ round: FriendlyRound) -> RoundPlacement {
    RoundPlacement(courts: [swapped(round.teams)], sitOuts: round.sitOuts)
}

private func finishRound(_ log: inout MatchLog, from device: DeviceID) {
    guard let session = friendly(log) else { return }
    log.append(.point(round: session.currentIndex, court: 0, team: .a), from: device)
    log.append(.endRound(round: session.currentIndex), from: device)
}

private func merged(_ one: MatchLog, _ other: MatchLog) -> MatchLog {
    var result = one
    result.merge(Array(other.events.values))
    return result
}

@Suite("A pick folds into a friendly")
struct FriendlyPickFoldTests {
    @Test func replacesAnUnplayedRoundInPlay() throws {
        var log = friendlyLog()
        let drawn = try #require(friendly(log)?.currentRound)
        let picked = repicked(drawn)
        log.append(.pickRound(round: 0, at: pickedAt, placed: picked), from: late)

        let session = try #require(friendly(log))
        #expect(session.rounds.count == 1)
        let round = try #require(session.currentRound)
        #expect(round.teams == picked.courts[0])
        #expect(round.picks == 1)
        #expect(round.isPicked)
        #expect(round.earlierLineups == [RoundPlacement(drawn)])
        #expect(round.startedAt == drawnAt, "a pick corrects who is playing, not when the round began")
    }

    @Test func appendsTheNextRoundOnceTheRoundIsOver() throws {
        var log = friendlyLog()
        finishRound(&log, from: late)
        let offered = try #require(friendly(log)?.nextDraw())
        let picked = repicked(offered)
        log.append(.pickRound(round: 1, at: pickedAt, placed: picked), from: late)

        let session = try #require(friendly(log))
        #expect(session.rounds.count == 2)
        #expect(session.rounds[1].teams == picked.courts[0])
        #expect(session.rounds[1].startedAt == pickedAt)
        #expect(session.rounds[1].picks == 1)
        #expect(session.rounds[1].earlierLineups == [RoundPlacement(offered)], "what the draw would have made here")
    }

    @Test func turnedAwayOncePlayed() throws {
        var log = friendlyLog()
        let picked = repicked(try #require(friendly(log)?.currentRound))
        log.append(.point(round: 0, court: 0, team: .a), from: late)
        let before = SessionReducer.state(of: log)
        log.append(.pickRound(round: 0, at: pickedAt, placed: picked), from: late)
        #expect(SessionReducer.state(of: log) == before)
    }

    @Test func turnedAwayForAStaleIndex() throws {
        var fresh = friendlyLog()
        let picked = repicked(try #require(friendly(fresh)?.currentRound))
        let untouched = SessionReducer.state(of: fresh)
        fresh.append(.pickRound(round: 5, at: pickedAt, placed: picked), from: late)
        #expect(SessionReducer.state(of: fresh) == untouched)

        var moved = friendlyLog()
        finishRound(&moved, from: late)
        moved.drawFriendlyRound(from: late, at: drawnAt)
        let before = SessionReducer.state(of: moved)
        moved.append(.pickRound(round: 0, at: pickedAt, placed: picked), from: late)
        #expect(SessionReducer.state(of: moved) == before, "round 1 is over and behind the round in play")
    }

    @Test func turnedAwayOnAFinishedFriendly() throws {
        var log = friendlyLog()
        let picked = repicked(try #require(friendly(log)?.currentRound))
        log.append(.finish(archive: true), from: late)
        let before = SessionReducer.state(of: log)
        log.append(.pickRound(round: 0, at: pickedAt, placed: picked), from: late)
        #expect(SessionReducer.state(of: log) == before)
    }

    @Test func turnedAwayByOtherFormats() throws {
        var log = MatchLog()
        log.append(.configure(.traditional(rules: TraditionalRules(), teams: BySide(a: .home, b: .away))), from: late)
        let before = SessionReducer.state(of: log)
        let p = (0 ..< 4).map { _ in PlayerID() }
        log.append(.pickRound(round: 0, placed: RoundPlacement(courts: [BySide(a: [p[0], p[1]], b: [p[2], p[3]])], sitOuts: [])), from: late)
        #expect(SessionReducer.state(of: log) == before)
    }

    @Test func turnedAwayWhenThePlacementDoesNotFit() throws {
        let log = friendlyLog(players: 5)
        let session = try #require(friendly(log))
        let p = session.players.map(\.id)
        let misfits = [
            RoundPlacement(courts: [BySide(a: [p[0], p[0]], b: [p[2], p[3]])], sitOuts: [p[4]]),
            RoundPlacement(courts: [BySide(a: [p[0], PlayerID()], b: [p[2], p[3]])], sitOuts: [p[4]]),
            RoundPlacement(courts: [BySide(a: [p[0], p[1], p[4]], b: [p[2], p[3]])], sitOuts: []),
            RoundPlacement(courts: [BySide(a: [p[0], p[1]], b: [p[2], p[3]])], sitOuts: []),
            RoundPlacement(courts: [BySide(a: [p[0]], b: [p[2]])], sitOuts: [p[1], p[3], p[4]]),
            RoundPlacement(
                courts: [BySide(a: [p[0], p[1]], b: [p[2], p[3]]), BySide(a: [p[4]], b: [])],
                sitOuts: []
            ),
        ]
        for misfit in misfits {
            var placed = log
            placed.append(.pickRound(round: 0, at: pickedAt, placed: misfit), from: late)
            #expect(SessionReducer.state(of: placed) == SessionReducer.state(of: log))
        }
    }

    @Test func unkeptIsJudgedAtTheFold() throws {
        var log = friendlyLog { [PairingRule(kind: .apart, players: [$0[0], $0[1]])] }
        let session = try #require(friendly(log))
        let p = session.players.map(\.id)
        let partnered = RoundPlacement(courts: [BySide(a: [p[0], p[1]], b: [p[2], p[3]])], sitOuts: [])
        log.append(.pickRound(round: 0, at: pickedAt, placed: partnered), from: late)
        let round = try #require(friendly(log)?.currentRound)
        #expect(round.teams == partnered.courts[0], "the pick stands")
        #expect(round.unkept.count == 1)
        #expect(Set(round.unkept.first?.players ?? []) == [p[0], p[1]])
    }

    @Test func theScoreStartsAfresh() throws {
        var log = friendlyLog()
        let drawn = try #require(friendly(log)?.currentRound)
        log.append(.setFirstServer(round: 0, court: 0, index: 2), from: late)
        #expect(friendly(log)?.currentRound?.score.firstServerIndex == 2)
        log.append(.pickRound(round: 0, at: pickedAt, placed: repicked(drawn)), from: late)
        #expect(friendly(log)?.currentRound?.score.firstServerIndex == 0, "a serve set for the old pairs is not carried over")
    }

    // MARK: - Races between a pick and a point

    @Test func aPointSortedBeforeThePickWins() throws {
        let base = friendlyLog()
        let drawn = try #require(friendly(base)?.currentRound)
        var phone = base
        var watch = base
        watch.append(.point(round: 0, court: 0, team: .a), from: early)
        phone.append(.pickRound(round: 0, at: pickedAt, placed: repicked(drawn)), from: late)

        for log in [merged(phone, watch), merged(watch, phone)] {
            let round = try #require(friendly(log)?.currentRound)
            #expect(round.teams == drawn.teams)
            #expect(round.picks == 0)
            #expect(round.score.points.a == 1)
        }
    }

    @Test func aPointThatSawThePickLandsOnIt() throws {
        let base = friendlyLog()
        let drawn = try #require(friendly(base)?.currentRound)
        let picked = repicked(drawn)
        var phone = base
        var watch = base
        phone.append(.pickRound(round: 0, at: pickedAt, placed: picked), from: late)
        watch.merge(Array(phone.events.values))
        watch.append(.point(round: 0, court: 0, team: .a, lineup: 1), from: early)

        let round = try #require(friendly(merged(phone, watch))?.currentRound)
        #expect(round.teams == picked.courts[0])
        #expect(round.picks == 1)
        #expect(round.score.points.a == 1)
    }

    @Test func aPointScoredWithoutThePickCancelsIt() throws {
        let base = friendlyLog()
        let drawn = try #require(friendly(base)?.currentRound)
        var phone = base
        var watch = base
        // Same Lamport stamp, and the phone's id sorts first: the pick folds before the point.
        phone.append(.pickRound(round: 0, at: pickedAt, placed: repicked(drawn)), from: early)
        watch.append(.point(round: 0, court: 0, team: .a), from: late)

        let one = merged(phone, watch)
        let other = merged(watch, phone)
        #expect(SessionReducer.state(of: one) == SessionReducer.state(of: other))
        let round = try #require(friendly(one)?.currentRound)
        #expect(round.teams == drawn.teams, "the teams the watch was scoring come back")
        #expect(round.sitOuts == drawn.sitOuts)
        #expect(round.picks == 0)
        #expect(round.earlierLineups.isEmpty)
        #expect(round.score.points.a == 1, "and the point counts for them")
    }

    @Test func onlyTheFirstPointDecides() throws {
        let base = friendlyLog()
        let drawn = try #require(friendly(base)?.currentRound)
        let picked = repicked(drawn)
        var phone = base
        var watch = base
        phone.append(.pickRound(round: 0, at: pickedAt, placed: picked), from: early)
        phone.append(.point(round: 0, court: 0, team: .a, lineup: 1), from: early)
        watch.append(.setFirstServer(round: 0, court: 0, index: 1), from: late)
        watch.append(.point(round: 0, court: 0, team: .b), from: late)

        let round = try #require(friendly(merged(phone, watch))?.currentRound)
        #expect(round.teams == picked.courts[0], "a round played under the picked teams is not re-partnered")
        #expect(round.picks == 1)
        #expect(round.score.points == BySide(a: 1, b: 1))
    }

    @Test func aPointThatSawOnlyTheFirstOfTwoPicksCancelsTheSecond() throws {
        let base = friendlyLog()
        let drawn = try #require(friendly(base)?.currentRound)
        let first = repicked(drawn)
        var phone = base
        var watch = base
        phone.append(.pickRound(round: 0, at: pickedAt, placed: first), from: early)
        watch.merge(Array(phone.events.values))
        let afterFirst = try #require(friendly(phone)?.currentRound)
        let second = RoundPlacement(courts: [BySide(a: [afterFirst.teams.a[0], afterFirst.teams.b[1]], b: [afterFirst.teams.b[0], afterFirst.teams.a[1]])], sitOuts: [])
        phone.append(.pickRound(round: 0, at: pickedAt, placed: second), from: early)
        watch.append(.point(round: 0, court: 0, team: .b, lineup: 1), from: late)

        let round = try #require(friendly(merged(phone, watch))?.currentRound)
        #expect(round.teams == first.courts[0])
        #expect(round.picks == 1)
        #expect(round.earlierLineups == [RoundPlacement(drawn)])
        #expect(round.score.points.b == 1)
    }

    @Test func aWatchThatDrewAndScoredTheNextRoundItselfKeepsIt() throws {
        var base = friendlyLog()
        finishRound(&base, from: late)
        let offered = try #require(friendly(base)?.nextDraw())
        var phone = base
        var watch = base
        phone.append(.pickRound(round: 1, at: pickedAt, placed: repicked(offered)), from: early)
        watch.drawFriendlyRound(from: late, at: drawnAt)
        watch.append(.point(round: 1, court: 0, team: .a), from: late)

        let session = try #require(friendly(merged(phone, watch)))
        #expect(session.rounds.count == 2)
        #expect(session.rounds[1].teams == offered.teams)
        #expect(session.rounds[1].picks == 0)
        #expect(session.rounds[1].score.points.a == 1)
    }

    @Test func aPickAndANextRoundEitherWayGiveThePick() throws {
        var base = friendlyLog()
        finishRound(&base, from: late)
        let picked = repicked(try #require(friendly(base)?.nextDraw()))
        for (picker, drawer) in [(early, late), (late, early)] {
            var phone = base
            var watch = base
            phone.append(.pickRound(round: 1, at: pickedAt, placed: picked), from: picker)
            watch.drawFriendlyRound(from: drawer, at: drawnAt)
            let session = try #require(friendly(merged(phone, watch)))
            #expect(session.rounds.count == 2)
            #expect(session.rounds[1].teams == picked.courts[0])
        }
    }

    @Test func twoPicksTheLaterStays() throws {
        var log = friendlyLog()
        let drawn = try #require(friendly(log)?.currentRound)
        let first = repicked(drawn)
        log.append(.pickRound(round: 0, at: pickedAt, placed: first), from: late)
        let second = RoundPlacement(courts: [BySide(a: [drawn.teams.a[0], drawn.teams.b[1]], b: [drawn.teams.b[0], drawn.teams.a[1]])], sitOuts: [])
        log.append(.pickRound(round: 0, at: pickedAt, placed: second), from: early)

        let round = try #require(friendly(log)?.currentRound)
        #expect(round.teams == second.courts[0])
        #expect(round.picks == 2)
        #expect(round.earlierLineups == [RoundPlacement(drawn), first])
    }

    @Test func undoOfAnInPlayPickRestoresTheDraw() throws {
        var log = friendlyLog()
        let before = SessionReducer.state(of: log)
        let pick = log.append(.pickRound(round: 0, at: pickedAt, placed: repicked(try #require(friendly(log)?.currentRound))), from: late)
        log.append(.undo(pick.id), from: late)
        #expect(SessionReducer.state(of: log) == before)
    }

    @Test func undoOfANextRoundPickReturnsToTheOffer() throws {
        var log = friendlyLog()
        finishRound(&log, from: late)
        let before = SessionReducer.state(of: log)
        let pick = log.append(.pickRound(round: 1, at: pickedAt, placed: repicked(try #require(friendly(log)?.nextDraw()))), from: late)
        #expect(friendly(log)?.rounds.count == 2)
        log.append(.undo(pick.id), from: late)
        #expect(SessionReducer.state(of: log) == before)
    }
}
