import Foundation
import Testing
@testable import RekkertCore

private let host = CourtsList.Role(canScore: true, canRunRounds: true, canEndSession: true)
private let fullGuest = CourtsList.Role(canScore: true, canRunRounds: true, canEndSession: false)
private let watcher = CourtsList.Role(canScore: false, canRunRounds: false, canEndSession: false)

func courtsTournament(
    _ format: TournamentFormat = .americano,
    players: Int = 8,
    courts: Int = 2,
    length: TournamentLength? = nil,
    compensation: SitOutCompensation = .half,
    targetKind: TargetKind = .totalPointsPlayed
) -> Tournament {
    Tournament(
        id: TournamentID(UUID(uuidString: "00000000-0000-0000-0000-0000000000C1")!),
        name: "Courts",
        format: format,
        players: (0 ..< players).map { Player(name: "P\($0)") },
        config: TournamentConfig(
            pointRules: PointCountRules(target: 16, targetKind: targetKind),
            courtCount: courts,
            sitOutCompensation: compensation,
            length: length
        )
    )
}

func drawingRound(_ tournament: Tournament) throws -> Tournament {
    try TournamentEngine.appendingRound(to: tournament)
}

func scoring(_ tournament: Tournament, _ points: BySide<Int> = BySide(a: 9, b: 7), courts: [Int]? = nil) -> Tournament {
    var current = tournament
    let round = current.rounds.count - 1
    for index in current.rounds[round].matches.indices where courts?.contains(index) ?? true {
        current.rounds[round].matches[index].state.points = points
    }
    return current
}

private func list(_ tournament: Tournament, browsing: Int? = nil, role: CourtsList.Role = host) -> CourtsList {
    CourtsList(
        tournament: tournament,
        browsing: browsing,
        role: role,
        hasResults: SessionState.tournament(tournament).hasResults
    )
}

@Suite("The list of courts")
struct CourtsListTests {
    @Test func anUnplayedRoundCanOnlyBeCancelledOrDiscarded() throws {
        let page = list(try drawingRound(courtsTournament()))
        #expect(page.actions == [.finishRound(index: 0, isReached: false, isEnabled: false), .cancelRound])
        #expect(page.actions.first?.title == "Finish round and draw the next")
        #expect(page.ending == .discard)
        #expect(page.ending?.title == "Discard tournament")
    }

    @Test func aRoundIsFinishedOnceEveryCourtIs() throws {
        let t = try drawingRound(courtsTournament())
        #expect(list(scoring(t, courts: [0])).actions.first?.isEnabled == false)
        let page = list(scoring(t))
        #expect(page.actions.first?.isEnabled == true)
        #expect(page.ending == .finish)
    }

    @Test func aPlayedOutPlanOffersToFinishFirst() throws {
        let t = scoring(try drawingRound(courtsTournament(length: .rounds(1))))
        let page = list(t)
        #expect(page.actions == [
            .finishTournament,
            .finishRound(index: 0, isReached: true, isEnabled: true),
            .cancelRound,
        ])
        #expect(page.actions[1].title == "Play another round")
        #expect(page.ending == nil, "finishing is already at the top")
        #expect(page.progress == "The planned round is played")
    }

    @Test func onlyWhoeverStartedItFinishesIt() throws {
        let t = scoring(try drawingRound(courtsTournament(length: .rounds(1))))
        let page = list(t, role: fullGuest)
        #expect(page.actions.first == .finishRound(index: 0, isReached: true, isEnabled: true))
        #expect(page.ending == .leave)
        #expect(page.ending?.title == "Leave")
    }

    @Test func aWatcherCanOnlyFindTheirWayBack() throws {
        var t = try drawingRound(courtsTournament())
        t = try drawingRound(scoring(t))
        #expect(list(t, role: watcher).actions.isEmpty)
        let earlier = list(t, browsing: 0, role: watcher)
        #expect(earlier.actions == [.backToCurrentRound])
        #expect(earlier.viewed == 0)
        #expect(!earlier.isLatest)
    }

    @Test func anEarlierRoundSaysWhatChangingItDoes() throws {
        var t = try drawingRound(courtsTournament())
        t = try drawingRound(scoring(t))
        let earlier = list(t, browsing: 0)
        #expect(earlier.actions == [.backToCurrentRound])
        #expect(earlier.progress == nil)
        #expect(earlier.footer?.hasPrefix("You are looking at an earlier round. Later rounds") == true)
        #expect(list(t, browsing: 7).viewed == 1, "browsing past the end shows the newest")
    }

    @Test func aFinishedRoundIsReopenedFromTheList() throws {
        var t = scoring(try drawingRound(courtsTournament()))
        for index in t.rounds[0].matches.indices { t.rounds[0].matches[index].isConfirmed = true }
        let page = list(t)
        #expect(page.actions == [.drawAfterClosedRound(index: 0, isReached: false), .reopenRound(index: 0)])
        #expect(page.roundNote == "This round is finished. Reopen it to change a score.")
    }

    @Test func aRoundWithOneCourtClosedIsNotFinished() throws {
        var t = scoring(try drawingRound(courtsTournament()))
        t.rounds[0].matches[0].isConfirmed = true
        let page = list(t)
        #expect(page.actions.first == .finishRound(index: 0, isReached: false, isEnabled: true))
        #expect(page.roundNote != "This round is finished. Reopen it to change a score.")
    }

    @Test func whoIsHereIsOfferedToWhoeverMayMarkSomebodyGone() throws {
        let t = try drawingRound(courtsTournament())
        let marker = CourtsList.Role(canScore: true, canRunRounds: true, canEndSession: true, canMarkAway: true)
        #expect(CourtsList(tournament: t, browsing: nil, role: marker, hasResults: false).actions.last == .whosHere)
        #expect(!list(t).actions.contains(.whosHere))
    }

    @Test func somebodyGoneIsNamedUnderTheList() throws {
        var t = try drawingRound(courtsTournament())
        t = TournamentEngine.settingAway(t.players[0].id, isAway: true, after: 0, placed: nil, in: t)
        #expect(list(t).awayNote == "P0 has left. The draw leaves P0 out.")
        #expect(!list(t).showsWatchNeedsUpdate)
        let behind = CourtsList.Role(canScore: true, canRunRounds: true, canEndSession: true, pairNeedsUpdate: true)
        #expect(CourtsList(tournament: t, browsing: nil, role: behind, hasResults: false).showsWatchNeedsUpdate)
    }

    @Test func belowFourHereOnlyFinishingIsOffered() throws {
        var t = scoring(try drawingRound(courtsTournament(players: 4, courts: 1)))
        for index in t.rounds[0].matches.indices { t.rounds[0].matches[index].isConfirmed = true }
        t = TournamentEngine.settingAway(t.players[0].id, isAway: true, after: 0, placed: nil, in: t)
        #expect(t.isShortOfPlayers)
        let page = list(t)
        #expect(page.actions == [.finishTournament, .reopenRound(index: 0)])
        #expect(page.ending == nil)
        #expect(page.footer == AwayText.shortOfPlayers)
    }

    @Test func aCancelledRoundCanBeRestoredOrPassedOver() throws {
        var t = try drawingRound(courtsTournament())
        t.rounds[0].isCancelled = true
        let page = list(t)
        #expect(page.actions == [.drawNextRound, .restoreRound(index: 0)])
        #expect(page.roundNote == "This round was cancelled. Nothing in it counts.")
        #expect(!page.canChangeSitOuts)
    }

    @Test func theFirstRoundNeedsFourPlayers() {
        #expect(list(courtsTournament()).actions == [.drawFirstRound(isEnabled: true)])
        let short = list(courtsTournament(players: 3))
        #expect(short.actions == [.drawFirstRound(isEnabled: false)])
        #expect(short.footer == "A court needs four players — this tournament has 3.")
        #expect(short.round == nil)
        #expect(short.roundNote == nil)
    }

    @Test func whatTappingACourtDoesDependsOnTheRole() throws {
        let t = try drawingRound(courtsTournament())
        #expect(list(t).roundNote == "Tap a court to set its score, or open the scoreboard to count point by point.")
        #expect(list(t, role: watcher).roundNote == "Tap a court to follow its score.")
    }

    @Test func theBenchCanBeChangedBeforeTheFirstPoint() throws {
        let t = try drawingRound(courtsTournament(players: 9))
        #expect(list(t).canChangeSitOuts)
        #expect(list(t).sitOutNote?.hasPrefix("Somebody late?") == true)
        #expect(!list(t, role: watcher).canChangeSitOuts)
        #expect(!list(scoring(t, courts: [0])).canChangeSitOuts)
        #expect(list(scoring(t, courts: [0])).sitOutNote == nil)
    }

    @Test func aLadderRoundEndsOnTheWhistle() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let phone = DeviceID(UUID())
        var log = MatchLog(sessionID: UUID())
        log.append(.configure(.tournament(makeLadder(players: 8, courts: 2)), at: now), from: phone)
        log.drawRound(from: phone, at: now)
        var page = list(try #require(ladder(log)))
        #expect(page.actions == [
            .endRound(index: 0),
            .drawLadderRound(index: 0, isEnabled: false),
            .cancelRound,
        ])
        #expect(page.actions.map(\.title) == ["End round 1", "Draw round 2", "Cancel this round"])
        #expect(page.roundNote == "Tap a court to score it point by point, or to set its games.")
        #expect(page.countdown != nil)

        score(&log, court: 0, repeated([.a], 4))
        score(&log, court: 1, repeated([.b], 4))
        log.append(.endRound(round: 0), from: phone)
        page = list(try #require(ladder(log)))
        #expect(page.actions.first == .drawLadderRound(index: 0, isEnabled: true))
        #expect(page.countdown == nil, "the clock stops with the whistle")
        #expect(page.roundNote == "Every court is settled. Winners go up a court, losers go down. Tap a court to correct its games.")
    }

    @Test func aLadderCourtLevelAtTheWhistlePlaysADecider() throws {
        var log = ladderLog(minutes: nil)
        score(&log, court: 0, repeated([.a], 4))
        log.append(.endRound(round: 0), from: DeviceID(UUID()))
        let page = list(try #require(ladder(log)))
        #expect(page.roundNote == "Courts still level play one deciding point. Tap the court, then the side that wins it.")
        #expect(page.actions.first == .drawLadderRound(index: 0, isEnabled: false))
    }

    @Test func pointsToPlayAddUpOverTheCourtsStillOpen() throws {
        let t = try drawingRound(courtsTournament())
        let round = try #require(t.currentRound)
        #expect(CourtsList.pointsToPlay(in: round, of: t) == 32)
        let played = scoring(t, BySide(a: 9, b: 5), courts: [0])
        #expect(CourtsList.pointsToPlay(in: try #require(played.currentRound), of: played) == 18)
        let done = scoring(t)
        #expect(CourtsList.pointsToPlay(in: try #require(done.currentRound), of: done) == nil)
        #expect(CourtsList.pointsToPlay(in: try #require(ladder(ladderLog())?.currentRound), of: try #require(ladder(ladderLog()))) == nil)
    }

    @Test func aBenchIsPaidWhatTheRulesSay() {
        #expect(CourtsList.sitOutPoints(in: courtsTournament()) == 8)
        #expect(CourtsList.sitOutPoints(in: courtsTournament(compensation: .none)) == nil)
        #expect(CourtsList.sitOutPoints(in: makeLadder(players: 8, courts: 2)) == nil)
    }

    @Test func theFinishOfferComesWithTheLastPlannedRound() throws {
        var t = try drawingRound(courtsTournament(length: .rounds(2)))
        #expect(FinishOffer(t) == nil)
        t = try drawingRound(scoring(t))
        #expect(FinishOffer(t) == nil, "drawn but not played")
        t = scoring(t)
        #expect(FinishOffer(t) == FinishOffer(tournament: t.id, round: 1))
        #expect(FinishOffer.title(for: t) == "That's the 2 planned rounds")
        #expect(FinishOffer.title(for: courtsTournament(length: .rounds(1))) == "That's the planned round")
        #expect(FinishOffer.title(for: courtsTournament(length: .fullRotation)) == "Everyone has partnered everyone")
        #expect(FinishOffer.title(for: nil) == "Finish the tournament?")
    }

    @Test func anUnfinishedRoundAfterOthersCanBeLeftOut() throws {
        var t = try drawingRound(courtsTournament())
        #expect(t.unfinishedRound == nil, "the first round has nothing before it to keep")
        t = try drawingRound(scoring(t))
        #expect(t.unfinishedRound?.index == 1)
        #expect(scoring(t).unfinishedRound == nil)
        t.rounds[1].isCancelled = true
        #expect(t.unfinishedRound == nil)
    }
}
