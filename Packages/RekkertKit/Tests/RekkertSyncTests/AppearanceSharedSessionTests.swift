import Foundation
import RekkertCore
import Testing
@testable import RekkertSync

@Suite("Each phone on a shared match draws its own look", .serialized)
@MainActor
struct AppearanceSharedSessionTests {
    private func sharedMatch() async -> CourtHarness {
        let court = CourtHarness(guests: 1, withWatches: true)
        court.startMatch()
        court.share()
        court.joinAll()
        await court.until(within: .seconds(60)) { court.allInStep() }
        return court
    }

    @Test func aGuestNeverGetsTheHostsLook() async throws {
        let court = await sharedMatch()
        let host = court.host
        let guest = try #require(court.guests.first)

        host.phone.store.setAppearance(.refreshed)
        #expect(await court.until(within: .seconds(10)) { host.watch?.store.appearance.look == .refreshed })
        await court.run(for: .seconds(10))

        #expect(guest.phone.store.appearance.revision == 0, "somebody else's phone keeps its own look")
        #expect(guest.watch?.store.appearance.revision == 0, "and so does their watch")
    }

    @Test func differentLooksScoreTheSameMatch() async throws {
        let court = await sharedMatch()
        let host = court.host
        let guest = try #require(court.guests.first)
        host.phone.store.setAppearance(.refreshed)
        guest.phone.store.setAppearance(.classic)

        _ = court.score(on: guest.phone, team: .a)
        _ = court.score(on: host.phone, team: .b)
        #expect(await court.until(within: .seconds(10)) { court.allInStep() })

        #expect(host.phone.store.appearance.effectiveLook == .refreshed)
        #expect(guest.phone.store.appearance.effectiveLook == .classic)
    }

    @Test func aRelaunchedWatchKeepsTheLookItHad() async throws {
        let court = CourtHarness(guests: 0, withWatches: true)
        let host = court.host
        let watch = try #require(host.watch)
        await court.run(for: .seconds(2))

        host.phone.store.setAppearance(.refreshed)
        #expect(await court.until(within: .seconds(10)) { watch.store.appearance.look == .refreshed })

        court.endApp(host.phone)
        court.endApp(watch)
        court.relaunch(watch)
        await court.run(for: .seconds(2))
        #expect(watch.store.appearance.look == .refreshed, "kept on disk, with its phone nowhere")
    }
}
