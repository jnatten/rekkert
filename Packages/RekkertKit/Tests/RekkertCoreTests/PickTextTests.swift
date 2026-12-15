import Foundation
import Testing
@testable import RekkertCore

@Suite("Pick wording")
struct PickTextTests {
    private let players = ["Ada", "Bob", "Cy", "Dan"].map { Player(name: $0) }
    private var ids: [PlayerID] { players.map(\.id) }

    private var session: FriendlySession {
        FriendlySession(
            players: players,
            rounds: [FriendlyRound(index: 0, teams: BySide(a: [ids[0], ids[1]], b: [ids[2], ids[3]]))]
        )
    }

    @Test func theButton() {
        #expect(PickText.pickTeams == "Pick teams")
        #expect(PickText.undoPick == "Undo pick")
    }

    @Test func theSheet() {
        #expect(PickText.sheetTitle(.inPlay(index: 0)) == "Teams for round 1")
        #expect(PickText.sheetTitle(.next(index: 3)) == "Teams for round 4")
        #expect(PickText.hint == "Tap two players to swap them.")
        #expect(PickText.confirm(.inPlay(index: 0)) == "Use these teams")
        #expect(PickText.confirm(.next(index: 3)) == "Start round 4")
    }

    @Test func turningAwayOlderPhones() {
        #expect(PickText.turnsAway(0) == nil)
        #expect(PickText.turnsAway(1) == "Picking turns away 1 phone on an older Rekkert.")
        #expect(PickText.turnsAway(3) == "Picking turns away 3 phones on an older Rekkert.")
    }

    @Test func aPickThatDidNotTake() {
        #expect(PickText.refused(.roundStarted, round: 2) == "Round 3 had already started, so your teams weren't used.")
        #expect(PickText.refused(.listChanged, round: 2) == "The players changed, so your teams weren't used. Pick again.")
    }

    @Test func theWatchsPairings() {
        let option = PairingOption(teams: BySide(a: [ids[0], ids[3]], b: [ids[1], ids[2]]), isCurrent: false)
        #expect(PickText.option(option, in: session) == "Ada & Dan vs Bob & Cy")
    }

    @Test func theWarmUpLineUp() throws {
        let round = try #require(session.currentRound)
        #expect(PickText.warmupLineup(round, in: session) == "Round 1 · Ada & Bob vs Cy & Dan")
    }

    @Test func aSwapIsAnnounced() {
        #expect(PickText.swapped(ids[0], ids[2], in: session) == "Ada and Cy swapped")
    }

    @Test func somebodyNoLongerListed() {
        let option = PairingOption(teams: BySide(a: [ids[0], PlayerID()], b: [ids[1], ids[2]]), isCurrent: false)
        #expect(PickText.option(option, in: session) == "Ada & — vs Bob & Cy")
    }
}
