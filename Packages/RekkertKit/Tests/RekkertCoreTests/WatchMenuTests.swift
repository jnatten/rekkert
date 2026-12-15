import Foundation
import Testing
@testable import RekkertCore

private func menu(_ state: SessionState?, canRunRounds: Bool = true, canEndSession: Bool = true, canPickTeams: Bool = false) -> WatchMenu {
    WatchMenu(state: state, canRunRounds: canRunRounds, canEndSession: canEndSession, canPickTeams: canPickTeams)
}

private func traditional(points: Int = 0, warmingUp: Bool = false) -> SessionState {
    var session = TraditionalSession(rules: TraditionalRules(), teams: BySide(a: .home, b: .away))
    session.score.points.a = points
    if warmingUp { session.warmupStartedAt = Date(timeIntervalSince1970: 0) }
    return .traditional(session)
}

@Suite("The watch's menu")
struct WatchMenuTests {
    @Test func aMatchWithNothingPlayedIsCalledOff() {
        let page = menu(traditional())
        #expect(page.roundActions.isEmpty)
        #expect(page.endings == [.callOff])
        #expect(page.endings.map(\.title) == ["Call it off"])
        #expect(page.endings.first?.confirmation == .discard)
        #expect(page.endings.first?.id == menu(traditional(points: 1)).endings.last?.id, "the first point turns calling it off into discarding")
        #expect(page.offersSharing)
        #expect(page.offersUndo)
    }

    @Test func aPlayedMatchIsFinishedOrDiscarded() {
        let page = menu(traditional(points: 1))
        #expect(page.endings == [.finish, .discard])
        #expect(page.endings.map(\.title) == ["Finish & save", "Discard"])
        #expect(page.endings.map(\.confirmation) == [.finish, .discard])
    }

    @Test func somebodyElsesMatchIsLeftRatherThanEnded() {
        let page = menu(traditional(points: 1), canEndSession: false)
        #expect(page.endings == [.leave])
        #expect(page.endings.first?.confirmation == nil)
        #expect(!page.offersSharing)
    }

    @Test func aWarmUpHasNothingToUndoOrKeep() {
        let page = menu(traditional(points: 1, warmingUp: true))
        #expect(!page.offersUndo)
        #expect(page.endings == [.callOff], "nothing counts until the warm-up is over")
    }

    @Test func onlyEndingTheSessionIsDestructive() {
        #expect(WatchMenu.Confirmation.finish.endsSession)
        #expect(WatchMenu.Confirmation.discard.endsSession)
        #expect(!WatchMenu.Confirmation.endRound.endsSession)
        #expect(!WatchMenu.Confirmation.nextRound.endsSession)
        #expect([WatchMenu.Confirmation.endRound, .nextRound, .finish, .discard].map(\.confirmLabel) == ["End round", "Next round", "Finish", "Discard"])
    }

    @Test func aMatchAsksThePlainQuestions() {
        let page = menu(traditional(points: 1))
        #expect(page.question(.finish) == "Finish and save?")
        #expect(page.question(.discard) == "Call this off without saving?")
        #expect(page.question(.endRound) == "End this round?")
        #expect(page.question(.nextRound) == "Finish the round and draw the next?")
    }

    @Test func aWinnerCourtEndsItsRound() {
        let state = SessionState.winnerCourt(WinnerCourtSession(rules: WinnerCourtRules(), teams: BySide(a: .home, b: .away)))
        #expect(menu(state).roundActions == [.endRound(isEnabled: true)])
        #expect(menu(state, canRunRounds: false).roundActions.isEmpty)
    }

    @Test func anAmericanoDrawsTheNextRoundAndSettlesThisOne() throws {
        let t = try drawingRound(courtsTournament())
        let page = menu(.tournament(t))
        #expect(page.roundActions == [.nextRound(isAnother: false, isEnabled: true)])
        #expect(page.roundActions.first?.confirmation == .nextRound)
        #expect(page.roundSettledByNext == 0)
        #expect(page.question(.nextRound) == "Finish the round and draw the next?")
        #expect(menu(.tournament(t), canRunRounds: false).roundActions.isEmpty)
    }

    @Test func aPlayedOutPlanOffersToFinishFirst() throws {
        let t = scoring(try drawingRound(courtsTournament(length: .rounds(1))))
        let page = menu(.tournament(t))
        #expect(page.roundActions == [.finish, .nextRound(isAnother: true, isEnabled: true)])
        #expect(page.roundActions.map(\.title) == ["Finish & save", "Another round"])
        #expect(page.endings == [.discard], "finishing is already offered among the rounds")
        #expect(page.question(.nextRound) == "The planned rounds are played. Play another?")

        let guest = menu(.tournament(t), canEndSession: false)
        #expect(guest.roundActions == [.nextRound(isAnother: true, isEnabled: true)])
        #expect(guest.endings == [.leave])
    }

    @Test func aFullRotationSaysEveryoneHasPartnered() throws {
        let t = scoring(try drawingRound(courtsTournament(players: 4, courts: 1, length: .fullRotation)))
        var played = t
        while played.plan?.isReached != true {
            played = scoring(try drawingRound(played))
        }
        #expect(menu(.tournament(played)).question(.nextRound) == "Everyone has partnered everyone. Play another round?")
    }

    @Test func aLadderRunsItsClockAndWhistlesEveryCourt() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let phone = DeviceID(UUID())
        var log = MatchLog(sessionID: UUID())
        log.append(.configure(.tournament(makeLadder(players: 8, courts: 2)), at: now), from: phone)
        log.drawRound(from: phone, at: now)
        var t = try #require(ladder(log))
        var page = menu(.tournament(t))
        #expect(page.roundActions == [.pause, .addTime(minutes: 2), .endRound(isEnabled: true), .nextRound(isAnother: false, isEnabled: false)])
        #expect(page.roundActions.map(\.title) == ["Pause", "Add 2 min", "End round", "Next round"])
        #expect(page.roundActions.map(\.confirmation) == [nil, nil, .endRound, .nextRound])
        #expect(page.roundSettledByNext == nil, "a ladder settles on the whistle")
        #expect(page.question(.endRound) == "End the round on every court?")
        #expect(page.question(.nextRound) == "Draw the next round?")

        t.rounds[0].clock = t.rounds[0].clock?.pausing(at: now)
        #expect(menu(.tournament(t)).roundActions.first == .resume)
        #expect(WatchMenu.RoundAction.resume.id == WatchMenu.RoundAction.pause.id, "pausing changes the row rather than replacing it")

        score(&log, court: 0, repeated([.a], 4))
        score(&log, court: 1, repeated([.b], 4))
        log.append(.endRound(round: 0), from: phone)
        page = menu(.tournament(try #require(ladder(log))))
        #expect(page.roundActions == [.nextRound(isAnother: false, isEnabled: true)], "the whistle has gone")
    }

    @Test func aFriendlyEndsARoundUntilItIsOverThenDrawsTheNext() throws {
        var session = try draw(makeFriendly(players: 4), rounds: 1)
        var page = menu(.friendly(session))
        #expect(page.roundActions == [.endRound(isEnabled: false)], "nothing played yet")
        #expect(page.question(.endRound) == "Stop this round where it stands?")
        #expect(page.question(.nextRound) == "Draw the next round?")
        #expect(page.roundSettledByNext == nil)

        session.rounds[0].score.points.a = 1
        #expect(menu(.friendly(session)).roundActions == [.endRound(isEnabled: true)])

        session.rounds[0].isStopped = true
        page = menu(.friendly(session))
        #expect(page.roundActions == [.nextRound(isAnother: false, isEnabled: true)])
        #expect(page.roundActions.first?.title == "Next round")
    }

    @Test func meIsNamedOrNotSet() throws {
        let t = courtsTournament()
        #expect(WatchMenu.me(nil, in: t) == "Me: Not set")
        #expect(WatchMenu.me(t.players[2].id, in: t) == "Me: P2")
    }

    @Test func leavingNamesTheHostWhenItCan() {
        #expect(WatchMenu.leaveQuestion(host: "Kari") == "Leave Kari's sharing? Your iPhone leaves too.")
        #expect(WatchMenu.leaveQuestion(host: nil) == "Leave the host's sharing? Your iPhone leaves too.")
    }

    // MARK: The new look's match actions

    @Test func aMatchOffersOnlyItsEndings() {
        #expect(menu(traditional(points: 1)).actions == [.finish, .discard])
        #expect(menu(traditional()).actions == [.callOff])
        #expect(menu(traditional(points: 1)).actions.map(\.title) == ["Finish & save", "Discard"])
    }

    @Test func aWinnerCourtWhistlesBeforeItEnds() {
        var session = WinnerCourtSession(rules: WinnerCourtRules(), teams: BySide(a: .home, b: .away))
        session.score.points.a = 1
        #expect(menu(.winnerCourt(session)).actions == [.endRound, .finish, .discard])
    }

    @Test func aFriendlyLeavesOutTheRoundItCannotEndYet() throws {
        var session = try draw(makeFriendly(players: 4), rounds: 1)
        #expect(!menu(.friendly(session)).actions.contains(.endRound), "nothing played yet")

        session.rounds[0].score.points.a = 1
        #expect(menu(.friendly(session)).actions == [.endRound, .finish, .discard])

        session.rounds[0].isStopped = true
        #expect(menu(.friendly(session)).actions == [.nextRound(isAnother: false), .finish, .discard])
    }

    @Test func anAmericanoDrawsFirst() throws {
        let t = try drawingRound(courtsTournament())
        #expect(menu(.tournament(t)).actions.first == .nextRound(isAnother: false))
    }

    @Test func aPlayedOutPlanKeepsFinishInItsPlace() throws {
        let t = scoring(try drawingRound(courtsTournament(length: .rounds(1))))
        let page = menu(.tournament(t))
        #expect(page.actions == [.nextRound(isAnother: true), .finish, .discard])
        #expect(page.roundActions.first == .finish, "the classic look still offers finishing first")
        #expect(menu(.tournament(t), canEndSession: false).actions == [.nextRound(isAnother: true), .leave])
    }

    @Test func aLadderMidRoundWhistlesThenRunsItsClock() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let phone = DeviceID(UUID())
        var log = MatchLog(sessionID: UUID())
        log.append(.configure(.tournament(makeLadder(players: 8, courts: 2)), at: now), from: phone)
        log.drawRound(from: phone, at: now)
        let page = menu(.tournament(try #require(ladder(log))))
        #expect(Array(page.actions.prefix(3)) == [.endRound, .pause, .addTime(minutes: 2)])
        #expect(!page.actions.contains(.nextRound(isAnother: false)), "not every court is done")
        #expect(page.actions.map(\.confirmation).prefix(3) == [.endRound, nil, nil])
    }

    @Test func aWarmUpCanOnlyBeCalledOff() {
        #expect(menu(traditional(points: 1, warmingUp: true)).actions == [.callOff])
    }

    @Test func somebodyElsesMatchCanOnlyBeLeft() {
        #expect(menu(traditional(points: 1), canEndSession: false).actions == [.leave])
        #expect(WatchMenu.Action.leave.confirmation == nil)
        #expect(!WatchMenu.Action.leave.endsSession)
        #expect(WatchMenu.Action.finish.endsSession)
        #expect(WatchMenu.Action.callOff.confirmation == .discard)
    }

    @Test func noTwoActionsEverSwapPlaces() throws {
        let rank: (WatchMenu.Action) -> Int = { action in
            switch action {
            case .nextRound: 0
            case .endRound: 1
            case .pickTeams: 2
            case .pause, .resume: 3
            case .addTime: 4
            case .finish: 5
            case .discard, .callOff, .leave: 6
            }
        }
        var friendly = try draw(makeFriendly(players: 4), rounds: 1)
        friendly.rounds[0].score.points.a = 1
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let phone = DeviceID(UUID())
        var log = MatchLog(sessionID: UUID())
        log.append(.configure(.tournament(makeLadder(players: 8, courts: 2)), at: now), from: phone)
        log.drawRound(from: phone, at: now)
        let states: [SessionState] = [
            traditional(), traditional(points: 1), traditional(points: 1, warmingUp: true),
            .winnerCourt(WinnerCourtSession(rules: WinnerCourtRules(), teams: BySide(a: .home, b: .away))),
            .friendly(friendly),
            .tournament(try drawingRound(courtsTournament())),
            .tournament(scoring(try drawingRound(courtsTournament(length: .rounds(1))))),
            .tournament(try #require(ladder(log))),
        ]
        for state in states {
            for (canEndSession, canPickTeams) in [(true, false), (false, false), (true, true)] {
                let actions = menu(state, canEndSession: canEndSession, canPickTeams: canPickTeams).actions
                #expect(actions.map(rank) == actions.map(rank).sorted(), "\(actions)")
                #expect(actions.filter { $0 == .finish }.count <= 1)
            }
        }
    }

    @Test func aFriendlyOffersPickTeamsBeforeThePoint() throws {
        var session = try draw(makeFriendly(players: 4), rounds: 1)
        let page = menu(.friendly(session), canPickTeams: true)
        #expect(page.roundActions == [.endRound(isEnabled: false), .pickTeams])
        #expect(page.actions == [.pickTeams, .callOff])
        #expect(WatchMenu.RoundAction.pickTeams.title == "Pick teams")
        #expect(WatchMenu.RoundAction.pickTeams.confirmation == nil)
        #expect(WatchMenu.Action.pickTeams.confirmation == nil)

        session.rounds[0].score.points.a = 1
        #expect(!menu(.friendly(session), canPickTeams: true).roundActions.contains(.pickTeams), "a point has been scored")
    }

    @Test func pickTeamsIsOfferedDuringWarmUp() throws {
        var session = try draw(makeFriendly(players: 4), rounds: 1)
        session.warmupStartedAt = Date(timeIntervalSince1970: 0)
        let page = menu(.friendly(session), canPickTeams: true)
        #expect(page.roundActions == [.pickTeams], "unlike ending or drawing a round")
        #expect(page.actions.first == .pickTeams)
    }

    @Test func noPickTeamsWithoutCanPickTeams() throws {
        let session = try draw(makeFriendly(players: 4), rounds: 1)
        #expect(!menu(.friendly(session)).roundActions.contains(.pickTeams))
        #expect(!menu(.friendly(session)).actions.contains(.pickTeams))
    }

    @Test func noPickTeamsWithFivePlayers() throws {
        let session = try draw(makeFriendly(players: 5), rounds: 1)
        #expect(!menu(.friendly(session), canPickTeams: true).roundActions.contains(.pickTeams))
    }
}
