import Foundation
import RekkertCore
import Testing
@testable import RekkertSync

private let setup = SessionSetup.traditional(
    rules: TraditionalRules(),
    teams: BySide(a: .home, b: .away)
)

private struct Pair {
    let phone: MatchStore
    let watch: MatchStore
    let phoneLink: LoopbackTransport
    let watchLink: LoopbackTransport

    init(retryInterval: Duration = .seconds(4)) {
        let (one, two) = LoopbackTransport.pair()
        phoneLink = one
        watchLink = two
        let session = ActiveSession(log: MatchLog(sessionID: UUID(uuidString: "33333333-0000-0000-0000-000000000000")!))
        phone = MatchStore(
            device: DeviceID(), transport: one, session: session, snapshotInterval: 0, retryInterval: retryInterval
        )
        watch = MatchStore(
            device: DeviceID(), transport: two, session: session, snapshotInterval: 0, retryInterval: retryInterval
        )
    }

    func run() -> [Task<Void, Never>] {
        [Task { await phone.run() }, Task { await watch.run() }]
    }
}

private func points(_ store: MatchStore) -> BySide<Int>? {
    guard case .traditional(let session) = store.state else { return nil }
    return session.score.points
}

@Suite("Watch and phone sync", .serialized)
@MainActor
struct SyncTests {
    @Test func aTapOnThePhoneReachesTheWatch() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        // Both ends have to be consuming before either says anything. In the app the run
        // loops start at launch; here they start a microsecond before the first tap.
        await quietPeriod()

        pair.phone.configure(setup)
        pair.phone.tap(team: .a)
        await eventually { points(pair.watch) == BySide(a: 1, b: 0) && pair.watch.state == pair.phone.state }

        #expect(points(pair.watch) == BySide(a: 1, b: 0))
        #expect(pair.watch.state == pair.phone.state)
    }

    @Test func aPointArrivesWithTheTimeItWasScored() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        let before = Date()
        pair.phone.configure(setup)
        pair.phone.tap(team: .a)
        await eventually { inStep(pair.phone, pair.watch) }

        let scored = try #require(pair.phone.log.effectiveEvents.last)
        let at = try #require(scored.at)
        #expect(abs(at.timeIntervalSince(before)) < 5)
        #expect(pair.watch.log.effectiveEvents.last?.at == at)
    }

    @Test func aTapOnTheWatchReachesThePhone() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }

        pair.phone.configure(setup)
        await eventually { inStep(pair.phone, pair.watch) }
        pair.watch.tap(team: .b)
        await eventually { points(pair.phone) == BySide(a: 0, b: 1) }

        #expect(points(pair.phone) == BySide(a: 0, b: 1))
    }

    @Test func simultaneousTapsOnBothDevicesBothCount() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }

        pair.phone.configure(setup)
        await eventually { inStep(pair.phone, pair.watch) }

        pair.phoneLink.setDroppingOutgoing(true)
        pair.watchLink.setDroppingOutgoing(true)
        pair.phone.tap(team: .a)
        pair.watch.tap(team: .a)
        await quietPeriod()

        pair.phoneLink.setDroppingOutgoing(false)
        pair.watchLink.setDroppingOutgoing(false)
        await eventually { points(pair.phone) == BySide(a: 2, b: 0) && pair.phone.state == pair.watch.state }

        #expect(points(pair.phone) == BySide(a: 2, b: 0), "neither tap was lost")
        #expect(pair.phone.state == pair.watch.state)
    }

    @Test func tapsMadeWhileDisconnectedArriveOnReconnect() async throws {
        let pair = Pair(retryInterval: .milliseconds(50))
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }

        pair.phone.configure(setup)
        await eventually { inStep(pair.phone, pair.watch) }

        pair.phoneLink.setDroppingOutgoing(true)
        pair.watchLink.setDroppingOutgoing(true)
        // What cannot go live goes on the durable queue instead, and a dropped link still lets
        // that through. Held, the reconnect is the only way across.
        pair.phoneLink.setHoldingQueue(true)
        pair.watchLink.setHoldingQueue(true)
        await waitOutAnswers(pair.phoneLink, pair.watchLink)
        for _ in 0 ..< 3 { pair.phone.tap(team: .a) }
        await quietPeriod()
        #expect(points(pair.watch) == BySide(a: 0, b: 0), "watch is still in the dark")

        pair.phoneLink.setDroppingOutgoing(false)
        pair.watchLink.setDroppingOutgoing(false)
        await eventually { points(pair.watch) == BySide(a: 3, b: 0) && pair.phone.state == pair.watch.state }
        #expect(points(pair.watch) == BySide(a: 3, b: 0))
        #expect(pair.phone.state == pair.watch.state)
    }

    @Test func undoOnTheWatchReachesThePhone() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }

        pair.phone.configure(setup)
        pair.phone.tap(team: .a)
        pair.phone.tap(team: .a)
        await eventually { inStep(pair.phone, pair.watch) }

        pair.watch.undoLast()
        await eventually { points(pair.phone) == BySide(a: 1, b: 0) && pair.phone.state == pair.watch.state }

        #expect(points(pair.phone) == BySide(a: 1, b: 0))
        #expect(pair.phone.state == pair.watch.state)
    }

    @Test func aColdWatchPicksUpTheSessionFromASnapshot() async throws {
        let (phoneLink, watchLink) = LoopbackTransport.pair()
        let phone = MatchStore(device: DeviceID(), transport: phoneLink, snapshotInterval: 0)
        let watch = MatchStore(device: DeviceID(), transport: watchLink, snapshotInterval: 0)
        let tasks = [Task { await phone.run() }, Task { await watch.run() }]
        defer { tasks.forEach { $0.cancel() } }

        phone.configure(setup)
        phone.tap(team: .b)
        phone.tap(team: .b)
        await eventually { watch.log.sessionID == phone.log.sessionID && points(watch) == BySide(a: 0, b: 2) }

        #expect(watch.log.sessionID == phone.log.sessionID, "the empty watch adopted the phone's session")
        #expect(points(watch) == BySide(a: 0, b: 2))
    }

    @Test func anEmptyPeerIsNotAConflict() async throws {
        let (phoneLink, watchLink) = LoopbackTransport.pair()
        let phone = MatchStore(device: DeviceID(), transport: phoneLink, snapshotInterval: 0)
        let watch = MatchStore(device: DeviceID(), transport: watchLink, snapshotInterval: 0)

        phone.configure(setup)
        phone.tap(team: .a)

        let tasks = [Task { await phone.run() }, Task { await watch.run() }]
        defer { tasks.forEach { $0.cancel() } }
        await eventually { watch.log.sessionID == phone.log.sessionID && points(watch) == BySide(a: 1, b: 0) }
        // The watch's empty answer to the phone's hello can still be on its way.
        await quietPeriod()

        #expect(phone.replacedSessionTitle == nil, "a watch with no session displaces nothing")
        #expect(watch.replacedSessionTitle == nil)
        #expect(watch.log.sessionID == phone.log.sessionID)
        #expect(points(watch) == BySide(a: 1, b: 0))
    }

    @Test func theMoreRecentlyStartedSessionWins() async throws {
        let (phoneLink, watchLink) = LoopbackTransport.pair()
        let old = ActiveSession(log: MatchLog(createdAt: .now.addingTimeInterval(-3600)))
        let watch = MatchStore(device: DeviceID(), transport: watchLink, session: old, snapshotInterval: 0)
        watch.configure(setup)
        watch.tap(team: .a)

        let phone = MatchStore(device: DeviceID(), transport: phoneLink, snapshotInterval: 0)
        phone.configure(setup)
        phone.tap(team: .b)
        phone.tap(team: .b)

        let tasks = [Task { await phone.run() }, Task { await watch.run() }]
        defer { tasks.forEach { $0.cancel() } }
        await eventually {
            watch.log.sessionID == phone.log.sessionID
                && points(watch) == BySide(a: 0, b: 2) && points(phone) == BySide(a: 0, b: 2)
        }

        #expect(watch.log.sessionID == phone.log.sessionID, "the stale watch session gives way")
        #expect(points(watch) == BySide(a: 0, b: 2))
        #expect(points(phone) == BySide(a: 0, b: 2))
    }

    @Test func aReplacedSessionIsArchivedNotLost() async throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appending(path: "rekkert-tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let sessionStore = SessionStore(directory: directory)

        let (phoneLink, watchLink) = LoopbackTransport.pair()
        let old = ActiveSession(log: MatchLog(createdAt: .now.addingTimeInterval(-3600)))
        let watch = MatchStore(device: DeviceID(), transport: watchLink, store: sessionStore, session: old, snapshotInterval: 0)
        watch.configure(setup)
        watch.tap(team: .a)

        let phone = MatchStore(device: DeviceID(), transport: phoneLink, snapshotInterval: 0)
        phone.configure(setup)
        phone.tap(team: .b)

        let tasks = [Task { await phone.run() }, Task { await watch.run() }]
        defer { tasks.forEach { $0.cancel() } }
        await eventually { watch.replacedSessionTitle == "Us vs Them" && (try? sessionStore.history().count) == 1 }

        #expect(watch.replacedSessionTitle == "Us vs Them")
        #expect(try sessionStore.history().count == 1, "the discarded match went to history")
    }

    /// The same, with a real watch, which keeps no history of its own. The phone's newer match
    /// won, the watch dropped its own for it, and neither device filed what had been played there.
    @Test func aMatchPlayedOnTheWatchAloneReachesThePhonesHistory() async throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appending(path: "rekkert-tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let sessionStore = SessionStore(directory: directory)

        let (phoneLink, watchLink) = LoopbackTransport.pair()
        let old = ActiveSession(log: MatchLog(createdAt: .now.addingTimeInterval(-3600)))
        let watch = MatchStore(
            device: DeviceID(), transport: watchLink, session: old, snapshotInterval: 0, keepsHistory: false
        )
        watch.configure(setup)
        watch.tap(team: .a)
        let played = watch.log.sessionID

        let phoneLinks = FanOutTransport()
        phoneLinks.attach(phoneLink, as: .pairedDevice)
        let phone = MatchStore(device: DeviceID(), transport: phoneLinks, store: sessionStore, snapshotInterval: 0)
        phone.configure(setup)
        phone.tap(team: .b)

        let tasks = [Task { await phone.run() }, Task { await watch.run() }]
        defer { tasks.forEach { $0.cancel() } }
        await eventually { watch.log.sessionID == phone.log.sessionID && sessionStore.historyRecord(played) != nil }

        #expect(watch.log.sessionID == phone.log.sessionID, "the newer match wins")
        #expect(sessionStore.historyRecord(played) != nil, "and what was played on the watch is in History")
        #expect(phone.state != nil, "without disturbing the match on the phone")
    }

    /// A match the watch played to the end with the phone away reaches the phone only through the
    /// queue, and can arrive after the watch's next one has already been taken up. Refused as the
    /// older, its result was never filed anywhere.
    @Test func aMatchTheWatchFinishedIsFiledEvenBehindANewerOne() async throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appending(path: "rekkert-tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let sessionStore = SessionStore(directory: directory)

        let (phoneLink, watchLink) = LoopbackTransport.pair()
        let phoneLinks = FanOutTransport()
        phoneLinks.attach(phoneLink, as: .pairedDevice)
        let phone = MatchStore(device: DeviceID(), transport: phoneLinks, store: sessionStore, snapshotInterval: 0)
        let running = Task { await phone.run() }
        defer { running.cancel() }
        phone.configure(setup)
        phone.tap(team: .b)

        let watchDevice = DeviceID()
        var finished = MatchLog(createdAt: .now.addingTimeInterval(-3600))
        finished.append(.configure(setup), from: watchDevice)
        finished.append(.point(round: 0, court: 0, team: .a), from: watchDevice)
        finished.append(.finish(archive: true), from: watchDevice)
        watchLink.queue(try Wire.snapshot(finished).encoded())
        await eventually { sessionStore.historyRecord(finished.sessionID) != nil }

        #expect(sessionStore.historyRecord(finished.sessionID) != nil, "the watch's finished match is filed")
        #expect(phone.state != nil, "and the phone stays on its own")
    }

    /// Two courts of one americano, a phone on each. Undo on court 2's screen took back whatever
    /// had last been scored anywhere, court 1's point included.
    @Test func undoOnACourtsOwnScreenTakesBackThatCourtsPoint() async throws {
        let tournament = Tournament(
            name: "Thursday",
            format: .americano,
            players: (0 ..< 8).map { Player(name: "P\($0)") },
            config: TournamentConfig(courtCount: 2)
        )
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        pair.phone.configure(.tournament(tournament))
        pair.phone.nextRound()
        await eventually { pair.watch.state == pair.phone.state && pair.watch.state != nil }

        pair.phone.tap(round: 0, court: 1, team: .a)
        await eventually { pair.watch.state == pair.phone.state }
        pair.watch.tap(round: 0, court: 0, team: .b)
        await eventually { pair.watch.state == pair.phone.state }

        pair.phone.undoLast(round: 0, court: 1)
        await eventually { pair.watch.state == pair.phone.state }
        guard case .tournament(let played) = pair.phone.state, let round = played.rounds.first else {
            Issue.record("no tournament")
            return
        }
        #expect(round.matches.first { $0.courtIndex == 1 }?.state.points == BySide(a: 0, b: 0), "this court's point went")
        #expect(round.matches.first { $0.courtIndex == 0 }?.state.points == BySide(a: 0, b: 1), "the other court's stayed")
    }

    @Test func tournamentCourtsSyncIndependently() async throws {
        let tournament = Tournament(
            name: "Thursday",
            format: .americano,
            players: (0 ..< 8).map { Player(name: "P\($0)") },
            config: TournamentConfig(courtCount: 2)
        )
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }

        pair.phone.configure(.tournament(tournament))
        pair.phone.nextRound()
        await eventually { pair.watch.state != nil && pair.watch.state == pair.phone.state }

        pair.watch.tap(court: 1, team: .a)
        pair.phone.setScore(court: 0, points: BySide(a: 9, b: 7))
        await eventually { pair.watch.state == pair.phone.state }

        guard case .tournament(let synced) = pair.watch.state else {
            Issue.record("watch has no tournament")
            return
        }
        #expect(synced.rounds[0].matches[0].state.points == BySide(a: 9, b: 7))
        #expect(synced.rounds[0].matches[1].state.points == BySide(a: 1, b: 0))
        #expect(pair.phone.state == pair.watch.state)
    }

    @Test func aBenchPickedOnThePhoneRedrawsTheWatchsRoundToo() async throws {
        let tournament = Tournament(
            name: "Thursday",
            format: .americano,
            players: (0 ..< 9).map { Player(name: "P\($0)") },
            config: TournamentConfig(courtCount: 2)
        )
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }

        pair.phone.configure(.tournament(tournament))
        pair.phone.nextRound()
        await eventually { pair.watch.state != nil && pair.watch.state == pair.phone.state }

        guard case .tournament(let drawn) = pair.watch.state else {
            Issue.record("watch has no tournament")
            return
        }
        let late = try #require(drawn.players.map(\.id).first { !drawn.rounds[0].sitOuts.contains($0) })
        pair.phone.redrawRound(sittingOut: [late])
        await eventually { pair.watch.state == pair.phone.state }

        guard case .tournament(let synced) = pair.watch.state else {
            Issue.record("watch has no tournament")
            return
        }
        #expect(synced.rounds.count == 1)
        #expect(synced.rounds[0].sitOuts == [late])
        #expect(pair.phone.state == pair.watch.state)
    }

    /// Ten players on two courts, drawn on the phone and now and then on the watch: the bench
    /// each draw carries lands on both, nobody partners anybody twice in the eleven rounds of a
    /// turn, and nobody sits out two rounds running.
    @Test func theBenchADrawCarriesLandsOnBothDevices() async throws {
        let tournament = Tournament(
            name: "Thursday",
            format: .americano,
            players: (0 ..< 10).map { Player(name: "P\($0)") },
            config: TournamentConfig(courtCount: 2)
        )
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }

        pair.phone.configure(.tournament(tournament))
        for round in 0 ..< 15 {
            (round % 3 == 2 ? pair.watch : pair.phone).nextRound()
            await eventually {
                guard case .tournament(let synced) = pair.watch.state else { return false }
                return synced.rounds.count == round + 1 && pair.watch.state == pair.phone.state
            }
        }

        guard case .tournament(let played) = pair.watch.state else {
            Issue.record("watch has no tournament")
            return
        }
        #expect(played.rounds.count == 15)
        #expect(pair.phone.state == pair.watch.state)
        let partners = played.rounds.prefix(11).flatMap { round in round.matches.flatMap { [Set($0.teams.a), Set($0.teams.b)] } }
        #expect(Set(partners).count == partners.count, "no partners twice in the turn")
        #expect(zip(played.rounds.dropFirst(), played.rounds).allSatisfy { Set($0.sitOuts).isDisjoint(with: $1.sitOuts) })
    }

    /// The phone confirms the round and draws straight after: the round it carries is drawn
    /// from the table with the confirmed round in it.
    @Test func aMexicanoDrawCarriesTheRoundTheConfirmedTableMakes() async throws {
        let tournament = Tournament(
            name: "Thursday", format: .mexicano,
            players: (0 ..< 8).map { Player(name: "P\($0)") },
            config: TournamentConfig(courtCount: 2)
        )
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }

        pair.phone.configure(.tournament(tournament))
        pair.phone.nextRound()
        pair.phone.setScore(round: 0, court: 0, points: BySide(a: 12, b: 4))
        pair.phone.setScore(round: 0, court: 1, points: BySide(a: 3, b: 13))
        guard case .tournament(let unconfirmed) = pair.phone.state else {
            Issue.record("phone has no tournament")
            return
        }
        pair.phone.setRoundConfirmed(0, true)
        guard case .tournament(let confirmed) = pair.phone.state else {
            Issue.record("phone has no tournament")
            return
        }
        let expected = try TournamentEngine.appendingRound(to: confirmed).currentRound.map(RoundPlacement.init)
        #expect(try TournamentEngine.appendingRound(to: unconfirmed).currentRound.map(RoundPlacement.init) != expected)

        pair.phone.nextRound()
        await eventually { pair.watch.state != nil && pair.watch.state == pair.phone.state }
        guard case .nextRound(_, _, _, let placed)? = pair.watch.log.ordered.last?.kind else {
            Issue.record("the draw is the last thing in the log")
            return
        }
        #expect(placed == expected)
    }

    @Test func aSessionFromAnOlderBuildIsSetAsideRatherThanCrashing() throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appending(path: "rekkert-tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        // The shape events had before rounds were addressed explicitly.
        let legacy = #"{"log":{"sessionID":"x","events":[{"kind":{"point":{"court":0}}}]},"outbox":{"pending":[]}}"#
        try Data(legacy.utf8).write(to: directory.appending(path: "active.json"))

        let store = SessionStore(directory: directory)
        #expect(try store.loadActive() == nil)
        #expect(FileManager.default.fileExists(atPath: directory.appending(path: "active-unreadable.json").path))
        #expect(!FileManager.default.fileExists(atPath: directory.appending(path: "active.json").path))
        #expect(try store.loadActive() == nil, "and the next launch is clean")
    }

    @Test func correctingAnOldRoundOnThePhoneDoesNotDisturbTheWatchsCurrentRound() async throws {
        let tournament = Tournament(
            name: "Thursday", format: .americano,
            players: (0 ..< 8).map { Player(name: "P\($0)") },
            config: TournamentConfig(courtCount: 2)
        )
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }

        pair.phone.configure(.tournament(tournament))
        pair.phone.nextRound()
        pair.phone.setScore(round: 0, court: 0, points: BySide(a: 9, b: 7))
        pair.phone.setRoundConfirmed(0, true)
        pair.phone.nextRound()
        await eventually { pair.watch.state != nil && pair.watch.state == pair.phone.state }

        // The watch scores the live round while the phone fixes a typo in the old one.
        pair.watch.tap(round: 1, court: 0, team: .a)
        pair.phone.setRoundConfirmed(0, false)
        pair.phone.setScore(round: 0, court: 0, points: BySide(a: 12, b: 4))
        await eventually { pair.watch.state == pair.phone.state }

        guard case .tournament(let synced) = pair.watch.state else {
            Issue.record("watch has no tournament")
            return
        }
        #expect(synced.rounds[0].matches[0].state.points == BySide(a: 12, b: 4), "correction landed")
        #expect(synced.rounds[1].matches[0].state.points == BySide(a: 1, b: 0), "live round intact")
        #expect(pair.phone.state == pair.watch.state)
    }

    @Test func presetsSavedOnThePhoneReachTheWatch() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        let preset = Preset(name: "Thursday", configuration: .winnerCourt(
            rules: WinnerCourtRules(deuceRule: .goldenPoint),
            teams: BySide(a: TeamInfo(name: "Us"), b: TeamInfo(name: "Them"))
        ))
        pair.phone.savePreset(preset)
        await eventually { pair.watch.presets.presets.map(\.name) == ["Thursday"] }

        #expect(pair.watch.presets.presets.map(\.name) == ["Thursday"])

        pair.phone.removePreset(preset.id)
        await eventually { pair.watch.presets.isEmpty }
        #expect(pair.watch.presets.isEmpty, "and a deletion travels too")
    }

    @Test func editsAndReordersOnThePhoneReachTheWatch() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        let teams = BySide(a: TeamInfo(name: "Us"), b: TeamInfo(name: "Them"))
        let thursday = Preset(name: "Thursday", configuration: .winnerCourt(rules: WinnerCourtRules(), teams: teams))
        pair.phone.savePreset(thursday)
        pair.phone.savePreset(Preset(name: "Friday", configuration: .traditional(rules: TraditionalRules(), teams: teams)))
        await eventually { pair.watch.presets.presets.map(\.name) == ["Friday", "Thursday"] }
        #expect(pair.watch.presets.presets.map(\.name) == ["Friday", "Thursday"])

        pair.phone.updatePreset(thursday.id) {
            $0.name = "Torsdag"
            $0.configuration = .pointCount(rules: PointCountRules(target: 21), teams: teams)
        }
        pair.phone.movePresets(fromOffsets: [1], toOffset: 0)
        await eventually { pair.watch.presets == pair.phone.presets }

        #expect(pair.watch.presets.presets.map(\.name) == ["Torsdag", "Friday"], "renamed and moved up")
        #expect(pair.watch.presets.presets.first?.configuration == .pointCount(rules: PointCountRules(target: 21), teams: teams))
        #expect(pair.watch.presets == pair.phone.presets)
    }

    @Test func aSessionStartedFromAPresetOnTheWatchShowsOnThePhone() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }

        let preset = Preset(name: "Thursday", configuration: .tournament(
            format: .americano,
            name: "Thursday",
            players: (0 ..< 4).map { Player(name: "P\($0)") },
            config: TournamentConfig(courtCount: 1)
        ))
        pair.phone.savePreset(preset)
        await eventually { !pair.watch.presets.isEmpty }

        let onTheWatch = try #require(pair.watch.presets.presets.first)
        pair.watch.start(onTheWatch)
        await eventually {
            pair.phone.state != nil && pair.phone.state == pair.watch.state
                && pair.phone.presets.presets.first?.useCount == 1
        }

        guard case .tournament(let tournament)? = pair.phone.state else {
            Issue.record("the phone did not pick up the session")
            return
        }
        #expect(tournament.rounds.count == 1, "the first round was drawn without touching the phone")
        #expect(pair.phone.state == pair.watch.state)
        #expect(pair.phone.presets.presets.first?.useCount == 1, "and the phone sees it was used")
    }

    @Test func theWatchFlipsThePhonesScoreboard() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        #expect(pair.phone.display.isMirrored == false)

        pair.watch.toggleScoreboardMirrored()
        await eventually { pair.phone.display.isMirrored }

        #expect(pair.phone.display.isMirrored, "pressed on the wrist, applied on the phone")

        // And from the phone itself.
        pair.phone.toggleScoreboardMirrored()
        await eventually { !pair.phone.display.isMirrored && !pair.watch.display.isMirrored }
        #expect(pair.phone.display.isMirrored == false)
        #expect(pair.watch.display.isMirrored == false, "the watch follows so its next press is right")
    }

    @Test func swappingTheColoursReachesBothDevices() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.watch.toggleTeamColors()
        await eventually { pair.phone.display.areColorsSwapped && pair.watch.display.areColorsSwapped }

        #expect(pair.phone.display.areColorsSwapped, "which side is blue is not about where you stand")
        #expect(pair.watch.display.areColorsSwapped, "so unlike mirroring, the watch follows it too")

        pair.phone.toggleTeamColors()
        await eventually { !pair.phone.display.areColorsSwapped && !pair.watch.display.areColorsSwapped }
        #expect(pair.phone.display.areColorsSwapped == false)
        #expect(pair.watch.display.areColorsSwapped == false)
    }

    @Test func aNewMatchStartsUsBlueOnTheLeftAgain() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.configure(setup)
        pair.phone.toggleScoreboardMirrored()
        await eventually { pair.watch.display.isMirrored }
        pair.watch.toggleTeamColors()
        await eventually { pair.phone.display.isMirrored && pair.phone.display.areColorsSwapped }
        #expect(pair.phone.display.isMirrored)
        #expect(pair.phone.display.areColorsSwapped)

        pair.phone.startNewSession()
        pair.phone.configure(setup)
        await eventually { pair.phone.display.isDefault && pair.watch.display.isDefault }

        #expect(pair.phone.display.isDefault, "the flips belonged to the match that is over")
        #expect(pair.watch.display.isDefault, "and the watch reads the new one the same way")
    }

    @Test func changingTheEndsRuleMidMatchKeepsTheScoreAndTheFlip() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.configure(setup)
        for _ in 0 ..< 4 { pair.phone.tap(team: .a) }
        pair.phone.setScoreboardMirrored(true)
        pair.phone.setChangeEnds(.oddGames)
        await eventually { pair.watch.state?.changeEnds == .oddGames && inStep(pair.phone, pair.watch) }

        guard case .traditional(let session) = pair.watch.state else {
            Issue.record("the match is still on")
            return
        }
        #expect(session.rules.changeEnds == .oddGames)
        #expect(session.score.games == BySide(a: 1, b: 0), "the game played stays played")
        #expect(pair.phone.display.isMirrored, "and the flip is not reset like a new match")
    }

    // MARK: - Look

    @Test func theWatchFollowsItsPhonesLook() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.setAppearance(.refreshed)
        await eventually { pair.watch.appearance.look == .refreshed }
        #expect(pair.watch.appearance == pair.phone.appearance, "the wrist draws what its phone draws")

        pair.phone.setAppearance(.classic)
        await eventually { pair.watch.appearance.look == .classic }
        #expect(pair.watch.appearance.revision == 2)
    }

    @Test func aLookChosenOutOfReachArrivesLater() async throws {
        let pair = Pair()
        let phoneTask = Task { await pair.phone.run() }
        defer { phoneTask.cancel() }
        await quietPeriod()

        pair.phone.setAppearance(.refreshed)
        await quietPeriod()
        #expect(pair.watch.appearance.revision == 0, "nothing has reached a watch that is not running")

        let watchTask = Task { await pair.watch.run() }
        defer { watchTask.cancel() }
        await eventually { pair.watch.appearance.look == .refreshed }
        #expect(pair.watch.appearance == pair.phone.appearance, "the queued choice lands when the watch is back")
    }

    @Test func aNewMatchLeavesTheLookAlone() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.configure(setup)
        pair.phone.setAppearance(.refreshed)
        await eventually { pair.watch.appearance.look == .refreshed }
        let chosen = pair.phone.appearance

        pair.phone.startNewSession()
        pair.phone.configure(setup)
        await eventually { inStep(pair.phone, pair.watch) }

        #expect(pair.phone.appearance == chosen, "a new match is no reason to change how the app looks")
        #expect(pair.watch.appearance == chosen)
    }

    @Test func choosingTheLookAlreadyDrawnChangesNothing() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.setAppearance(Look.default)
        await quietPeriod()
        #expect(pair.phone.appearance.revision == 0)
        #expect(pair.watch.appearance.revision == 0)
    }

    // MARK: - Buzzing

    @Test func howTheWatchBuzzesCanBeSetFromEitherDevice() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.setHaptics(mode: .byTeam, strength: .strong)
        await eventually { pair.watch.haptics.mode == .byTeam && pair.watch.haptics.strength == .strong }
        #expect(pair.watch.haptics.mode == .byTeam, "the phone sets the wrist's buzz")
        #expect(pair.watch.haptics.strength == .strong)

        pair.watch.setHaptics(onlyWhenSomeoneElseScores: false)
        await eventually { pair.phone.haptics.onlyWhenSomeoneElseScores == false && pair.phone.haptics.mode == .byTeam }
        #expect(pair.phone.haptics.onlyWhenSomeoneElseScores == false, "and the wrist answers back")
        #expect(pair.phone.haptics.mode == .byTeam, "without losing what the phone said")
    }

    /// How hard somebody likes their wrist tapped is not a thing about today's match, so a
    /// new one leaves it exactly where it was. The deliberate opposite of the flips above.
    @Test func theBuzzOutlivesTheMatchItWasSetIn() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.configure(setup)
        pair.phone.setHaptics(mode: .byTeam, strength: .light)
        await eventually { pair.watch.haptics.mode == .byTeam && pair.watch.haptics.strength == .light }

        pair.phone.startNewSession()
        pair.phone.configure(setup)
        await eventually { inStep(pair.phone, pair.watch) }

        #expect(pair.phone.haptics.mode == .byTeam, "still set for the next match")
        #expect(pair.phone.haptics.strength == .light)
        #expect(pair.watch.haptics.mode == .byTeam, "and the watch still agrees")
    }

    @Test func tappingAnywhereIsSetOnThePhoneAndReachesTheWatch() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.setHaptics(mode: .byTeam)
        pair.phone.setHaptics(tapAnywhere: true)
        await eventually { pair.watch.haptics.tapAnywhere && pair.watch.haptics.mode == .byTeam }
        #expect(pair.watch.haptics.tapAnywhere, "the watch scores from the whole page")
        #expect(pair.watch.haptics.mode == .byTeam, "and keeps the buzz it was given")

        pair.phone.setHaptics(tapAnywhere: false)
        await eventually { !pair.watch.haptics.tapAnywhere }
        #expect(pair.watch.haptics.tapAnywhere == false, "and goes back to the buttons")
    }

    @Test func theWorkoutCuesAreSetOnThePhoneAndReachTheWatch() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.setHaptics(tapAnywhere: true)
        pair.phone.setHaptics(workoutOnMatchStart: .ask, workoutOnMatchEnd: .automatic)
        await eventually { pair.watch.haptics.workoutOnMatchEnd == .automatic }
        #expect(pair.watch.haptics.workoutOnMatchStart == .ask)
        #expect(pair.watch.haptics.workoutOnMatchEnd == .automatic, "the watch is the one that stops it")
        #expect(pair.watch.haptics.tapAnywhere, "and keeps what it was given before")

        pair.phone.setHaptics(workoutOnMatchEnd: .off)
        await eventually { pair.watch.haptics.workoutOnMatchEnd == .off }
        #expect(pair.watch.haptics.workoutOnMatchEnd == .off)
        #expect(pair.watch.haptics.workoutOnMatchStart == .ask)
    }

    @Test func aRepeatedBuzzInstructionDoesNotUndoItself() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.setHaptics(mode: .everyPoint)
        await eventually { pair.watch.haptics.mode == .everyPoint }
        #expect(pair.watch.haptics.mode == .everyPoint)

        // The durable queue can deliver the same payload again; an absolute value survives
        // that where a step would walk past it.
        pair.phone.setHaptics(mode: .everyPoint)
        await pair.phone.synchronise()
        await pair.watch.synchronise()
        await quietPeriod()

        #expect(pair.watch.haptics.mode == .everyPoint, "still on rather than back off")
    }

    /// The store says a point was played only when one really was. Everything below is a way
    /// the board can change without that being true.
    @Test func onlyAPointThatMovedTheBoardIsAnnounced() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        var announced: [ScoredPoint] = []
        pair.watch.onPoint = { announced.append($0) }

        pair.phone.configure(setup)
        // Each change has to have landed for the silence after it to mean anything.
        await eventually { inStep(pair.phone, pair.watch) }
        #expect(announced.isEmpty, "setting a match up is not a point")

        pair.phone.tap(team: .a)
        await eventually { announced.count == 1 && announced.last?.team == .a }
        #expect(announced.count == 1, "a point is")
        #expect(announced.last?.team == .a)

        pair.phone.undoLast()
        await eventually { inStep(pair.phone, pair.watch) }
        #expect(announced.count == 1, "and taking it back is not another one")

        pair.phone.setScore(round: 0, court: 0, points: BySide(a: 3, b: 1))
        await eventually { inStep(pair.phone, pair.watch) }
        #expect(announced.count == 1, "nor is putting the score right by hand")

        pair.phone.swapServingTeam()
        await eventually { inStep(pair.phone, pair.watch) }
        #expect(announced.count == 1, "nor is correcting the serve")
    }

    /// A watch that has been away is handed everything it missed at once. Those points are
    /// old news, and counting them out on somebody's wrist would be an alarm.
    @Test func aCatchUpOfSeveralPointsIsNotAnnouncedAtAll() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.configure(setup)
        await eventually { inStep(pair.phone, pair.watch) }

        var announced: [ScoredPoint] = []
        pair.watch.onPoint = { announced.append($0) }

        // Scored while nothing is carrying them across, then delivered in one go.
        pair.phoneLink.setReachable(false)
        pair.watchLink.setReachable(false)
        await waitOutAnswers(pair.phoneLink, pair.watchLink)
        for _ in 0 ..< 5 { pair.phone.tap(team: .b) }
        await quietPeriod()
        #expect(announced.isEmpty, "nothing arrived yet")

        pair.phoneLink.setReachable(true)
        pair.watchLink.setReachable(true)
        await pair.phone.synchronise()
        await pair.watch.synchronise()
        await eventually { inStep(pair.phone, pair.watch) }

        #expect(pair.watch.state != nil, "the points did arrive")
        #expect(announced.isEmpty, "but five at once is a catch-up, not five points")
    }

    @Test func aPointCarriesWhoEnteredIt() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.configure(setup)
        await eventually { inStep(pair.phone, pair.watch) }

        var announced: [ScoredPoint] = []
        pair.watch.onPoint = { announced.append($0) }

        pair.phone.tap(team: .a)
        await eventually { announced.last?.scoredBy == pair.phone.device }
        #expect(announced.last?.scoredBy == pair.phone.device, "and it is the phone's, not the watch's")
        #expect(pair.watch.isOurs(pair.watch.device), "its own work is always its own")
    }

    /// Across days, not just across matches: `Pair()` keeps nothing on disk, so surviving a
    /// new session in memory says nothing about surviving the app being closed.
    @Test func theBuzzIsStillSetAfterARelaunch() throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appending(path: "rekkert-tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = SessionStore(directory: directory)
        let device = DeviceID()

        let first = MatchStore(device: device, transport: LoopbackTransport(), store: store)
        first.setHaptics(mode: .byTeam, onlyWhenSomeoneElseScores: false, strength: .strong)
        #expect(first.haptics.mode == .byTeam)

        // A fresh store over the same directory, the way a relaunch reads what was left.
        let second = MatchStore(device: device, transport: LoopbackTransport(), store: store)
        #expect(second.haptics.mode == .byTeam, "still set a day later")
        #expect(second.haptics.strength == .strong)
        #expect(second.haptics.onlyWhenSomeoneElseScores == false)
        #expect(second.haptics.hasBeenSet, "and worth telling the watch about again")
    }

    @Test func theTwoDisplayPreferencesDoNotDisturbEachOther() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.toggleScoreboardMirrored()
        // The watch's toggle sends the whole display, so it has to have heard of the flip.
        await eventually { pair.watch.display.isMirrored }
        pair.watch.toggleTeamColors()
        await eventually { pair.phone.display.isMirrored && pair.phone.display.areColorsSwapped }

        #expect(pair.phone.display.isMirrored, "still flipped")
        #expect(pair.phone.display.areColorsSwapped, "and swapped")
    }

    @Test func aRepeatedFlipInstructionDoesNotUndoItself() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.watch.setScoreboardMirrored(true)
        await eventually { pair.phone.display.isMirrored }
        #expect(pair.phone.display.isMirrored)

        // The durable queue can deliver the same payload again; an absolute value survives
        // that where a toggle would cancel itself out.
        pair.watch.setScoreboardMirrored(true)
        await pair.watch.synchronise()
        await pair.phone.synchronise()
        await quietPeriod()

        #expect(pair.phone.display.isMirrored, "still mirrored, not flipped back")
    }

    @Test func aFlipIsNotLostToATrailingClock() async throws {
        // The phone flips, then the watch flips a moment later with a clock that reads
        // slightly earlier. Ordering by revision rather than by the clock keeps the second
        // press from being discarded as stale.
        let phone = DisplayPreferences().setting(mirrored: true, at: Date(timeIntervalSince1970: 1_000))
        let watch = phone.setting(mirrored: false, at: Date(timeIntervalSince1970: 995))

        #expect(phone.adopting(watch).isMirrored == false, "the later press wins despite the earlier stamp")
        #expect(phone.adopting(watch).revision == 2)
    }

    @Test func swappingOneCourtReachesThePhoneAndLeavesTheOthers() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.watch.toggleCourtColors(1)
        await eventually { pair.phone.display.isSwapped(court: 1) }
        #expect(pair.phone.display.isSwapped(court: 1))
        #expect(!pair.phone.display.isSwapped(court: 0), "only the court it was pressed on")
        #expect(!pair.watch.display.isSwapped(court: 0))
        #expect(!pair.phone.display.areColorsSwapped)
    }

    @Test func aRepeatedCourtSwapDoesNotUndoItself() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.watch.setCourtColorsSwapped(1, true)
        await eventually { pair.phone.display.isSwapped(court: 1) }
        pair.watch.setCourtColorsSwapped(1, true)
        await pair.watch.synchronise()
        await pair.phone.synchronise()
        await quietPeriod()

        #expect(pair.phone.display.isSwapped(court: 1), "still swapped, not swapped back")
    }

    @Test func swappingCourtsOnBothAtOnceSettlesTheSame() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phoneLink.setReachable(false)
        pair.watchLink.setReachable(false)
        await waitOutAnswers(pair.phoneLink, pair.watchLink)
        pair.phone.toggleCourtColors(1)
        pair.watch.toggleCourtColors(2)

        pair.phoneLink.setReachable(true)
        pair.watchLink.setReachable(true)
        await pair.phone.synchronise()
        await pair.watch.synchronise()
        await eventually { pair.phone.display == pair.watch.display }
        #expect(pair.phone.display == pair.watch.display, "one answer on both, whichever it is")
    }

    @Test func aCourtsOwnColoursOutlastTheRound() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        let players = ["Ada", "Bob", "Cy", "Di", "Eve"].map { Player(name: $0) }
        pair.phone.configure(.friendly(FriendlySession(name: "Thursday", players: players)))
        pair.phone.nextRound()
        await eventually { inStep(pair.phone, pair.watch) }

        pair.watch.toggleCourtColors(0)
        await eventually { pair.phone.display.isSwapped(court: 0) }

        pair.phone.tap(round: 0, court: 0, team: .a)
        pair.phone.endRound()
        pair.phone.nextRound()
        await eventually {
            guard case .friendly(let session)? = pair.watch.state else { return false }
            return session.rounds.count == 2 && inStep(pair.phone, pair.watch)
        }
        #expect(pair.phone.display.isSwapped(court: 0), "a new round is the same match, and the same court")
        #expect(pair.watch.display.isSwapped(court: 0))
    }

    @Test func meAsATeamReachesThePhone() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.configure(setup)
        await eventually { inStep(pair.phone, pair.watch) }
        pair.watch.setMe(.side(.b, name: nil))
        await eventually { pair.phone.meChoice == .side(.b, name: nil) }
        #expect(pair.phone.meChoice == .side(.b, name: nil))
        #expect(pair.phone.me == nil, "a team is not a player")
    }

    @Test func meIsForgottenWhenTheNextMatchStarts() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        pair.phone.configure(setup)
        await eventually { inStep(pair.phone, pair.watch) }
        pair.watch.setMe(.side(.b, name: nil))
        await eventually { pair.phone.meChoice != nil }

        pair.phone.startNewSession()
        pair.phone.configure(setup)
        await eventually { inStep(pair.phone, pair.watch) }
        #expect(pair.phone.meChoice == nil)
        #expect(pair.watch.meChoice == nil)
    }

    @Test func playingAsOnThePhoneSetsMeInAFriendly() async throws {
        let pair = Pair()
        let tasks = pair.run()
        defer { tasks.forEach { $0.cancel() } }
        await quietPeriod()

        let players = ["Ada", "Bob", "Cy", "Di"].map { Player(name: $0) }
        pair.phone.configure(.friendly(FriendlySession(name: "Thursday", players: players)))
        await eventually { inStep(pair.phone, pair.watch) }
        pair.phone.identify(as: "Cy")
        await eventually { pair.watch.meChoice == .player(players[2].id) }
        #expect(pair.watch.meChoice == .player(players[2].id))
    }

    @Test func stateSurvivesARestartFromDisk() async throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appending(path: "rekkert-tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = SessionStore(directory: directory)

        let device = DeviceID()
        let first = MatchStore(device: device, transport: LoopbackTransport(reachable: false), store: store)
        first.configure(setup)
        first.tap(team: .a)
        first.tap(team: .b)
        first.tap(team: .a)

        let reloaded = try #require(try store.loadActive())
        let second = MatchStore(device: device, transport: LoopbackTransport(reachable: false), session: reloaded)

        #expect(points(second) == BySide(a: 2, b: 1))
        #expect(second.log.ordered == first.log.ordered)
        #expect(reloaded.outbox.pending.count == 4, "nothing was acknowledged while offline")
    }
}
