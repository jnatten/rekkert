import Foundation
import RekkertCore
import Testing
@testable import RekkertSync

/// Spec 010: a pick reaches every device, races settle the same everywhere, and a point scored
/// without the pick wins.
@Suite("Picked teams across devices", .serialized)
@MainActor
struct FriendlyPickSyncTests {
    @discardableResult
    private func repick(on device: CourtHarness.Device, in court: CourtHarness) -> RoundPlacement? {
        guard let draft = court.friendly(on: device)?.lineupDraft() else { return nil }
        let picked = draft.swapping(draft.teams.a[0], draft.teams.b[0])
        device.store.pickTeams(picked)
        return picked.placement
    }

    private func teams(on device: CourtHarness.Device, in court: CourtHarness) -> BySide<[PlayerID]>? {
        court.friendly(on: device)?.currentRound?.teams
    }

    private func startWarmingUp(_ court: CourtHarness) {
        let players = ["Ada", "Bob", "Cy", "Dan"].map { RekkertCore.Player(name: $0) }
        court.host.phone.store.configure(.friendly(FriendlySession(name: "Friendly", players: players)), warmup: true)
        court.host.phone.store.nextRound()
    }

    @Test func aHostPickReachesItsWatchAndTwoGuests() async {
        let court = CourtHarness(guests: 2, withWatches: true)
        court.startFriendly()
        court.share()
        court.joinAll()
        #expect(await court.until(within: .seconds(60)) { court.allInStep() })

        let picked = repick(on: court.host.phone, in: court)
        #expect(picked != nil)
        #expect(await court.until(within: .seconds(30)) { court.allInStep() })
        for device in court.devices {
            #expect(teams(on: device, in: court) == picked?.courts.first, "\(device.name)")
        }
    }

    @Test func aPickDuringWarmUpTakes() async {
        let court = CourtHarness(guests: 0, withWatches: true)
        startWarmingUp(court)
        #expect(court.host.phone.store.state?.warmingUpSince != nil)
        #expect(court.host.phone.store.canPickTeams)
        let picked = repick(on: court.host.phone, in: court)
        #expect(await court.until(within: .seconds(10)) { court.allInStep() })
        #expect(teams(on: court.host.watch!, in: court) == picked?.courts.first)
        #expect(court.host.phone.store.state?.warmingUpSince != nil, "the warm-up carries on")
    }

    @Test func aPickFirstTakesThePoint() async {
        let court = CourtHarness(guests: 0, withWatches: true)
        court.startFriendly()
        #expect(await court.until(within: .seconds(10)) { court.allInStep() })
        let picked = repick(on: court.host.phone, in: court)
        #expect(await court.until(within: .seconds(10)) { court.allInStep() })
        court.score(on: court.host.watch!)
        #expect(await court.until(within: .seconds(10)) { court.allInStep() })

        let round = court.friendly(on: court.host.phone)?.currentRound
        #expect(round?.teams == picked?.courts.first)
        #expect(round?.picks == 1)
        #expect(round?.score.points.a == 1)
        #expect(court.host.phone.store.refusedPick == nil)
    }

    @Test func aWatchOutOfReachCancelsThePick() async {
        let court = CourtHarness(guests: 0, withWatches: true)
        court.startFriendly()
        #expect(await court.until(within: .seconds(10)) { court.allInStep() })
        let drawn = teams(on: court.host.phone, in: court)

        court.separate(court.host)
        repick(on: court.host.phone, in: court)
        court.score(on: court.host.watch!)
        await court.run(for: .seconds(2))
        court.reunite(court.host)
        #expect(await court.until(within: .seconds(15)) { court.allInStep() })

        for device in [court.host.phone, court.host.watch!] {
            let round = court.friendly(on: device)?.currentRound
            #expect(round?.teams == drawn, "the teams the watch was scoring, on \(device.name)")
            #expect(round?.picks == 0)
            #expect(round?.score.points.a == 1)
        }
        #expect(court.host.phone.store.refusedPick?.refusal == .roundStarted)
        #expect(court.host.watch!.store.refusedPick == nil)
    }

    @Test func undoTakesBackAPickEverywhere() async {
        let court = CourtHarness(guests: 1, withWatches: true)
        court.startFriendly()
        court.share()
        court.joinAll()
        #expect(await court.until(within: .seconds(60)) { court.allInStep() })
        let drawn = teams(on: court.host.phone, in: court)

        repick(on: court.host.phone, in: court)
        #expect(await court.until(within: .seconds(30)) { court.allInStep() })
        #expect(court.host.phone.store.canUndo)
        court.host.phone.store.undoLast()
        #expect(await court.until(within: .seconds(30)) { court.allInStep() })
        for device in court.devices {
            #expect(teams(on: device, in: court) == drawn, "\(device.name)")
        }
    }

    @Test func onlyScoreIsNotOfferedUndoOfAPick() async {
        let court = CourtHarness(guests: 1, withWatches: false)
        court.startFriendly()
        court.share()
        court.joinAll()
        #expect(await court.until(within: .seconds(60)) { court.allInStep(includingWatches: false) })
        let guest = court.guests.first!
        court.host.phone.store.setAccess(.score, for: guest.phone.store.device)
        #expect(await court.until(within: .seconds(15)) { !guest.phone.store.canRunRounds })
        #expect(!guest.phone.store.canPickTeams)

        repick(on: court.host.phone, in: court)
        #expect(await court.until(within: .seconds(30)) { court.allInStep(includingWatches: false) })
        #expect(!guest.phone.store.canUndo, "Only score may take back points, not a pick")
        #expect(court.host.phone.store.canUndo)
    }

    @Test func aWatchPicksAmongThreeWithFour() async {
        let court = CourtHarness(guests: 0, withWatches: true)
        court.startFriendly()
        #expect(await court.until(within: .seconds(10)) { court.allInStep() })
        let watch = court.host.watch!
        // The watch learns its phone's protocol from the phone's hello, which can come after
        // the logs are in step.
        #expect(await court.until(within: .seconds(10)) { watch.store.canPickTeams })
        let option = court.friendly(on: watch)?.pairingOptions().first { !$0.isCurrent }
        #expect(option != nil)
        if let option { watch.store.pickTeams(option) }
        #expect(await court.until(within: .seconds(10)) { court.allInStep() })
        #expect(teams(on: court.host.phone, in: court) == option?.teams)
    }

    @Test func aWatchDoesNotPickWithFive() async {
        let court = CourtHarness(guests: 0, withWatches: true)
        court.startFriendly(players: ["Ada", "Bob", "Cy", "Dan", "Eve"])
        #expect(await court.until(within: .seconds(10)) { court.allInStep() })
        #expect(court.host.phone.store.canPickTeams)
        #expect(!court.host.watch!.store.canPickTeams)
    }

    // MARK: - Later in the evening (User Story 3)

    @Test func aPickAtUpNextAndAWatchNextRoundRaceToThePick() async {
        let court = CourtHarness(guests: 0, withWatches: true)
        court.startFriendly()
        let phone = court.host.phone
        let watch = court.host.watch!
        phone.store.tap(round: 0, court: 0, team: .a)
        phone.store.endRound()
        #expect(await court.until(within: .seconds(10)) { court.allInStep() })
        #expect(court.friendly(on: phone)?.pickableRound == .next(index: 1))

        court.separate(court.host)
        let picked = repick(on: phone, in: court)
        watch.store.nextRound()
        await court.run(for: .seconds(1))
        court.reunite(court.host)
        #expect(await court.until(within: .seconds(15)) { court.allInStep() })

        for device in [phone, watch] {
            #expect(court.friendly(on: device)?.rounds.count == 2)
            #expect(teams(on: device, in: court) == picked?.courts.first, "\(device.name)")
        }
    }

    @Test func aLaterRoundPickCountsInTheNextDraw() async throws {
        let court = CourtHarness(guests: 1, withWatches: false)
        court.startFriendly(players: ["Ada", "Bob", "Cy", "Dan", "Eve"])
        court.share()
        court.joinAll()
        #expect(await court.until(within: .seconds(60)) { court.allInStep(includingWatches: false) })
        for _ in 0 ..< 3 { court.playFriendlyRound(on: court.host.phone) }
        #expect(await court.until(within: .seconds(30)) { court.allInStep(includingWatches: false) })
        #expect(court.friendly(on: court.host.phone)?.pickableRound == .inPlay(index: 3))

        repick(on: court.host.phone, in: court)
        court.playFriendlyRound(on: court.host.phone)
        #expect(await court.until(within: .seconds(30)) { court.allInStep(includingWatches: false) })

        let session = try #require(court.friendly(on: court.guests.first!.phone))
        #expect(session.rounds[3].isPicked)
        var asDrawn = session
        asDrawn.rounds.removeLast()
        asDrawn.rounds[3].picks = 0
        asDrawn.rounds[3].earlierLineups = []
        let expected = try FriendlyScheduler.nextRound(for: asDrawn)
        #expect(session.rounds[4].teams == expected.teams)
        #expect(session.rounds[4].sitOuts == expected.sitOuts)
    }

    @Test func severalPicksInOneEvening() async {
        let court = CourtHarness(guests: 1, withWatches: true)
        court.startFriendly()
        court.share()
        court.joinAll()
        #expect(await court.until(within: .seconds(60)) { court.allInStep() })
        for round in 1 ... 6 {
            if [1, 3, 6].contains(round) {
                repick(on: court.host.phone, in: court)
                #expect(await court.until(within: .seconds(30)) { court.allInStep() })
            }
            court.playFriendlyRound(on: court.host.phone)
            #expect(await court.until(within: .seconds(30)) { court.allInStep() })
        }
        let rounds = court.friendly(on: court.host.phone)?.rounds ?? []
        #expect(rounds.filter(\.isPicked).map(\.index) == [0, 2, 5])
        for device in court.devices {
            #expect(court.friendly(on: device)?.rounds.map(\.teams) == rounds.map(\.teams), "\(device.name)")
        }
    }
}
