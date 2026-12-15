import Foundation
import RekkertCore
import Testing
@testable import RekkertSync

/// Spec 010, FR-013: no device that would keep the drawn teams ever holds a friendly with a pick.
@Suite("Older builds stay off a friendly with picked teams", .serialized)
@MainActor
struct PickAdmissionTests {
    private func hasPick(_ device: CourtHarness.Device, in court: CourtHarness) -> Bool {
        court.friendly(on: device)?.hasPickedRound ?? false
    }

    private func pick(on device: CourtHarness.Device, in court: CourtHarness) {
        guard let draft = court.friendly(on: device)?.lineupDraft() else { return }
        device.store.pickTeams(draft.swapping(draft.teams.a[0], draft.teams.b[0]))
    }

    @Test func aProtocolFourGuestStaysUntilTheFirstPick() async {
        let court = CourtHarness(guests: 1, withWatches: false)
        let guest = court.guests.first!
        guest.phone.store.speaksProtocol = 4
        court.startFriendly()
        court.share()
        court.join(guest)
        #expect(await court.until(within: .seconds(30)) { court.allInStep(includingWatches: false) })
        #expect(court.host.phone.store.olderPeersTurnedAway(ifNeeding: MatchStore.pickProtocol) == 1)

        pick(on: court.host.phone, in: court)
        #expect(hasPick(court.host.phone, in: court))
        #expect(await court.until(within: .seconds(15)) { guest.phone.sharing.phase == .failed(.needsUpdate) })
        #expect(!hasPick(guest.phone, in: court))
    }

    @Test func aOneOneGuestIsToldTheMatchIsFull() async {
        let court = CourtHarness(guests: 1, withWatches: false)
        let guest = court.guests.first!
        guest.phone.store.actsAsOlderBuild = true
        court.startFriendly()
        pick(on: court.host.phone, in: court)
        court.share()
        court.join(guest)
        #expect(await court.until(within: .seconds(15)) { guest.phone.sharing.phase == .failed(.noRoom) })
        #expect(!hasPick(guest.phone, in: court))
    }

    @Test func anOlderOwnWatchIsHeldBack() async {
        let court = CourtHarness(guests: 0, withWatches: true)
        let phone = court.host.phone
        let watch = court.host.watch!
        watch.store.speaksProtocol = 4
        await court.run(for: .seconds(2))
        court.startFriendly()
        await court.run(for: .seconds(2))
        #expect(!phone.store.pairNeedsUpdate, "a friendly nobody has picked in still reaches it")

        pick(on: phone, in: court)
        #expect(await court.until(within: .seconds(5)) { phone.store.pairNeedsUpdate })
        await court.run(for: .seconds(3))
        #expect(!hasPick(watch, in: court))
    }

    @Test func aGuestOffersPickingOnlyToAProtocolFiveHost() async {
        let older = CourtHarness(guests: 1, withWatches: false)
        older.host.phone.store.speaksProtocol = 4
        older.startFriendly()
        older.share()
        older.joinAll()
        #expect(await older.until(within: .seconds(60)) { older.allInStep(includingWatches: false) })
        #expect(!older.guests.first!.phone.store.canPickTeams)

        let current = CourtHarness(guests: 1, withWatches: false)
        current.startFriendly()
        current.share()
        current.joinAll()
        #expect(await current.until(within: .seconds(60)) { current.allInStep(includingWatches: false) })
        #expect(current.host.phone.store.canPickTeams)
        #expect(current.guests.first!.phone.store.canPickTeams)
    }

    @Test func aGuestsWatchNeedsTheHostOnFive() async {
        let older = CourtHarness(guests: 1, withWatches: true)
        older.host.phone.store.speaksProtocol = 4
        older.startFriendly()
        older.share()
        older.joinAll()
        #expect(await older.until(within: .seconds(60)) { older.allInStep() })
        let olderWatch = older.guests.first!.watch!
        #expect(olderWatch.store.canRunRounds)
        #expect(!olderWatch.store.canPickTeams)

        let current = CourtHarness(guests: 1, withWatches: true)
        current.startFriendly()
        current.share()
        current.joinAll()
        #expect(await current.until(within: .seconds(60)) { current.allInStep() })
        #expect(current.guests.first!.watch!.store.canPickTeams)
        #expect(current.host.watch!.store.canPickTeams)
    }
}
