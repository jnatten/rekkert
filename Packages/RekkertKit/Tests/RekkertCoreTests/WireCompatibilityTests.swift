import Foundation
import Testing
@testable import RekkertCore

@Suite("Wire compatibility")
struct WireCompatibilityTests {
    private func roundTrips(_ wire: Wire) throws -> Bool {
        try Wire.decode(wire.encoded()) == wire
    }

    @Test func everyNewMessageRoundTrips() throws {
        let code = SessionCode("482915")!
        let status = HostingStatus(
            isSharing: true, code: code, joinLink: code.joinLink, qr: Data([1, 2, 3]),
            participants: [
                ParticipantSummary(id: DeviceID(), name: "Ada", state: .inStep),
                ParticipantSummary(id: DeviceID(), name: nil, state: .outOfReach(since: Date(timeIntervalSince1970: 1_000))),
            ],
            canShare: true, failure: .noRoom
        )
        #expect(try roundTrips(.sharingStopped(sessionID: UUID())))
        #expect(try roundTrips(.sharing(.hostingStatus(status))))
        #expect(try roundTrips(.sharing(.startHosting)))
        #expect(try roundTrips(.sharing(.stopHosting)))
        #expect(try roundTrips(.sharing(.followPhone)))
        #expect(try roundTrips(.sharing(.state(.failed(.noRoom)))))
        #expect(try roundTrips(.sharing(.standby(SharingStandby(code: code, isThrough: true, share: UUID(), startedAt: Date(timeIntervalSince1970: 2_000))))))
        #expect(try roundTrips(.guestCard(GuestCard(device: DeviceID(), name: "Bob", pairedTo: DeviceID()))))
        #expect(try roundTrips(.snapshot(MatchLog(), role: .guest)))
        #expect(try roundTrips(.snapshot(MatchLog(), role: .guest, access: ShareAccessTable(standard: .score, hostName: "Ada"))))
        #expect(try roundTrips(.sharing(.standby(SharingStandby(code: code, isThrough: true, issuedAt: Date(timeIntervalSince1970: 3_000))))))
        #expect(try roundTrips(.sharingStopped(sessionID: UUID(), reason: .idle)))
        #expect(try roundTrips(.sharing(.hostStoppedSharing(host: "Ada", reason: .idle))))
        #expect(try roundTrips(.sharing(.answered(BetweenMatchesAnswer(session: UUID(), choice: .stay)))))
        #expect(try roundTrips(.sharing(.newMatch(NewMatchNotice(session: UUID(), hostName: "Ada", arrivedAt: Date(timeIntervalSince1970: 4_000))))))
        var ended = status
        ended.endedBy = .idle
        #expect(try roundTrips(.sharing(.hostingStatus(ended))))
    }

    @Test func aCardWithoutLeavingIsAnOrdinaryCard() throws {
        let device = DeviceID()
        let card = try JSONCoding.encoder.encode(Wire.guestCard(GuestCard(device: device, name: "Ada")))
        #expect(!String(decoding: card, as: UTF8.self).contains("leaving"))
        guard case .guestCard(let read) = try Wire.decode(card) else { Issue.record("not a card"); return }
        #expect(read.leaving == nil)
        #expect(try roundTrips(.guestCard(GuestCard(device: device, name: "Ada", leaving: true))))
    }

    @Test func aStopFromAnOlderBuildReadsAsTheHosts() throws {
        let session = UUID()
        let stop = try Wire.sharingStopped(sessionID: session).encoded()
        #expect(!String(decoding: stop, as: UTF8.self).contains("reason"))
        guard case .sharingStopped(let id, let reason) = try Wire.decode(stop) else { Issue.record("not a stop"); return }
        #expect(id == session)
        #expect(reason == nil)
        let told = try Wire.sharing(.hostStoppedSharing(host: "Ada")).encoded()
        guard case .sharing(.hostStoppedSharing(let host, let why)) = try Wire.decode(told) else { Issue.record("not a notice"); return }
        #expect(host == "Ada")
        #expect(why == nil)
        let status = try Wire.sharing(.hostingStatus(HostingStatus(isSharing: false, canShare: true))).encoded()
        #expect(!String(decoding: status, as: UTF8.self).contains("endedBy"))
        guard case .sharing(.hostingStatus(let read)) = try Wire.decode(status) else { Issue.record("not a status"); return }
        #expect(read.endedBy == nil)
    }

    @Test func aCardFromAnOlderBuildStillReads() throws {
        let device = DeviceID()
        let old = try JSONCoding.encoder.encode(Wire.guestCard(GuestCard(device: device, name: "Ada")))
        #expect(!String(decoding: old, as: UTF8.self).contains("pairedTo"))
        guard case .guestCard(let card) = try Wire.decode(old) else { Issue.record("not a card"); return }
        #expect(card.device == device)
        #expect(card.pairedTo == nil)
    }

    @Test func aStandbyFromAnOlderBuildStillReads() throws {
        let code = SessionCode("482915")!
        let old = try JSONCoding.encoder.encode(Wire.sharing(.standby(SharingStandby(code: code, isThrough: false))))
        guard case .sharing(.standby(let standby?)) = try Wire.decode(old) else { Issue.record("not a standby"); return }
        #expect(standby.code == code)
        #expect(standby.share == nil)
        #expect(standby.startedAt == nil)
        #expect(standby.issuedAt == nil)
    }

    @Test func aSnapshotWithoutARoleReadsAsBefore() throws {
        let payload = try Wire.snapshot(MatchLog()).encoded()
        #expect(!String(decoding: payload, as: UTF8.self).contains("role"))
        #expect(!String(decoding: payload, as: UTF8.self).contains("access"))
        guard case .snapshot(_, let role, let access, _) = try Wire.decode(payload) else { Issue.record("not a snapshot"); return }
        #expect(role == nil)
        #expect(access == nil)
    }

    @Test func aSharingSignalFromANewerBuildFailsToReadRatherThanTrapping() {
        let newer = Data(#"{"sharing":{"somethingNewer":{}}}"#.utf8)
        #expect(throws: (any Error).self) { try Wire.decode(newer) }
    }
}

/// Spec 005, contracts/wire-protocol.md: every change is an optional field, so 1.1 reads what
/// this release sends and this release reads what 1.1 sends.
@Suite("The wire stays readable both ways")
struct WireAcrossVersionsTests {
    /// The cases as 1.1 declares them, to decode with the synthesised rules 1.1 itself uses.
    private enum OlderWire: Codable {
        case hello(sessionID: UUID, vector: VersionVector, from: DeviceID? = nil)
        case events(sessionID: UUID, events: [MatchEvent])
        case noRoom(sessionID: UUID)
    }

    private struct OlderHostingStatus: Codable {
        var isSharing: Bool
        var participants: [ParticipantSummary]
        var canShare: Bool
    }

    private struct OlderGuestCard: Codable {
        var device: DeviceID
        var name: String?
        var pairedTo: DeviceID?
        var leaving: Bool?
    }

    private let session = UUID()
    private let device = DeviceID()
    private let clock = Date(timeIntervalSince1970: 1_800_000_000.25)

    @Test func aHelloWithAClockAndProtocolRoundTrips() throws {
        let hello = Wire.hello(sessionID: session, vector: VersionVector(), from: device, clock: clock, protocol: Wire.sharingProtocol)
        #expect(try Wire.decode(hello.encoded()) == hello)
    }

    @Test func olderBuildsReadTheNewHello() throws {
        let hello = Wire.hello(sessionID: session, vector: VersionVector(), from: device, clock: clock, protocol: Wire.sharingProtocol)
        guard case .hello(let id, _, let from) = try JSONCoding.decoder.decode(OlderWire.self, from: hello.encoded()) else {
            Issue.record("not a hello")
            return
        }
        #expect(id == session)
        #expect(from == device)
    }

    @Test func thisBuildReadsAnOlderHello() throws {
        let older = try JSONCoding.encoder.encode(OlderWire.hello(sessionID: session, vector: VersionVector(), from: device))
        #expect(try Wire.decode(older) == .hello(sessionID: session, vector: VersionVector(), from: device))
    }

    @Test func eventsWithOffsetsRoundTripAndOlderBuildsReadThem() throws {
        let offsets = [device: ClockSpan(lower: 100, upper: 140)]
        let events = Wire.events(sessionID: session, events: [], offsets: offsets)
        #expect(try Wire.decode(events.encoded()) == events)
        guard case .events(let id, _) = try JSONCoding.decoder.decode(OlderWire.self, from: events.encoded()) else {
            Issue.record("not events")
            return
        }
        #expect(id == session)
    }

    @Test func thisBuildReadsOlderEvents() throws {
        let older = try JSONCoding.encoder.encode(OlderWire.events(sessionID: session, events: []))
        #expect(try Wire.decode(older) == .events(sessionID: session, events: []))
    }

    @Test func aGuestCardCarriesItsProtocolAndOlderBuildsReadIt() throws {
        let card = GuestCard(device: device, name: "Ada", protocol: Wire.sharingProtocol)
        let data = try JSONCoding.encoder.encode(card)
        #expect(try JSONCoding.decoder.decode(GuestCard.self, from: data) == card)
        #expect(try JSONCoding.decoder.decode(OlderGuestCard.self, from: data).name == "Ada")
        let older = try JSONCoding.encoder.encode(OlderGuestCard(device: device, name: "Ada"))
        #expect(try JSONCoding.decoder.decode(GuestCard.self, from: older).protocol == nil)
    }

    @Test func needsUpdateRoundTrips() throws {
        let wire = Wire.needsUpdate(sessionID: session)
        #expect(try Wire.decode(wire.encoded()) == wire)
    }

    @Test func noRoomSaysHowManyFitAndOlderBuildsReadIt() throws {
        let wire = Wire.noRoom(sessionID: session, limit: 9)
        #expect(try Wire.decode(wire.encoded()) == wire)
        guard case .noRoom(let id) = try JSONCoding.decoder.decode(OlderWire.self, from: wire.encoded()) else {
            Issue.record("not noRoom")
            return
        }
        #expect(id == session)
        let older = try JSONCoding.encoder.encode(OlderWire.noRoom(sessionID: session))
        #expect(try Wire.decode(older) == .noRoom(sessionID: session))
    }

    @Test func theHostsWatchHearsTheLimitAndOlderBuildsReadIt() throws {
        let status = HostingStatus(isSharing: true, canShare: true, limit: 9)
        let data = try JSONCoding.encoder.encode(status)
        #expect(try JSONCoding.decoder.decode(HostingStatus.self, from: data) == status)
        #expect(try JSONCoding.decoder.decode(OlderHostingStatus.self, from: data).isSharing)
        let older = try JSONCoding.encoder.encode(OlderHostingStatus(isSharing: true, participants: [], canShare: true))
        #expect(try JSONCoding.decoder.decode(HostingStatus.self, from: older).limit == nil)
    }

    @Test func aClockQuestionAndAnswerRoundTrip() throws {
        #expect(try Wire.decode(Wire.clock().encoded()) == .clock())
        #expect(try Wire.decode(Wire.clock(reading: clock).encoded()) == .clock(reading: clock))
    }

    /// One radio chunk each way is the point of it: Bluetooth's smallest carries 20 bytes, a
    /// negotiated one 180 and more.
    @Test func aClockQuestionAndAnswerAreSmall() throws {
        #expect(try Wire.clock().encoded().count <= 40)
        #expect(try Wire.clock(reading: Date()).encoded().count <= 60)
    }

    @Test func offsetsTravelAsTwoWholeMillisecondsEach() throws {
        let data = try JSONCoding.encoder.encode([device: ClockSpan(lower: -2_701, upper: -2_690)])
        #expect(String(decoding: data, as: UTF8.self).contains("[-2701,-2690]"))
    }

    /// Spec 005, FR-010: when a phone had a point travels with it, and a 1.1 build skips it.
    @Test func eventsWithStampsRoundTripAndOlderBuildsReadThem() throws {
        let events = Wire.events(sessionID: session, events: [], stamps: [Stamp(index: 0, sinceTap: 312), Stamp(index: 1, sinceTap: -40, spread: 21), Stamp(index: 2)])
        #expect(try Wire.decode(events.encoded()) == events)
        guard case .events(let id, _) = try JSONCoding.decoder.decode(OlderWire.self, from: events.encoded()) else {
            Issue.record("not events")
            return
        }
        #expect(id == session)
    }

    @Test func aSnapshotWithStampsRoundTrips() throws {
        let snapshot = Wire.snapshot(MatchLog(), role: .guest, stamps: [Stamp(index: 3, sinceTap: 250)])
        #expect(try Wire.decode(snapshot.encoded()) == snapshot)
    }

    /// Two numbers from the phone that had it, three once relayed, one when nothing bounds it.
    @Test func aStampTravelsAsAtMostThreeNumbers() throws {
        for (stamp, text) in [(Stamp(index: 0, sinceTap: 350), "[0,350]"), (Stamp(index: 2, sinceTap: 1_204, spread: 21), "[2,1204,21]"), (Stamp(index: 1), "[1]")] {
            let data = try JSONCoding.encoder.encode(stamp)
            #expect(String(decoding: data, as: UTF8.self) == text)
            #expect(try JSONCoding.decoder.decode(Stamp.self, from: data) == stamp)
        }
    }
}

private struct FriendlyBeforeRules: Codable {
    var id: FriendlyID
    var name: String
    var rules: TraditionalRules
    var players: [Player]
    var rounds: [FriendlyRound]
    var isFinished: Bool
    var warmupStartedAt: Date?
}

@Suite("A friendly's pairing rules on the wire")
struct FriendlyRulesWireTests {
    @Test func aFriendlyWithRulesReadsAsOneWithoutOnAnOlderBuild() throws {
        let players = (0 ..< 4).map { Player(name: "P\($0)") }
        let session = FriendlySession(
            name: "Thursday", players: players,
            pairingRules: [PairingRule(kind: .apart, players: [players[0].id, players[1].id])]
        )
        let older = try JSONCoding.decoder.decode(FriendlyBeforeRules.self, from: JSONCoding.encoder.encode(session))
        #expect(older.players == players)
        let passedOn = try JSONCoding.decoder.decode(FriendlySession.self, from: JSONCoding.encoder.encode(older))
        #expect(passedOn.statedPairingRules == nil, "an older build drops the rules unread, and says nothing of them")
    }

    @Test func aFriendlyDrawCarriesItsPlacement() throws {
        let p = (0 ..< 5).map { _ in PlayerID() }
        let placed = RoundPlacement(courts: [BySide(a: [p[0], p[1]], b: [p[2], p[3]])], sitOuts: [p[4]])
        let kind = EventKind.nextRound(after: 2, at: nil, sitOuts: nil, placed: placed)
        #expect(try JSONCoding.decoder.decode(EventKind.self, from: JSONCoding.encoder.encode(kind)) == kind)
    }

    @Test func anAppearanceTravelsWhole() throws {
        let chosen = AppearancePreference().choosing(.refreshed, at: Date(timeIntervalSince1970: 5_000))
        #expect(try Wire.decode(Wire.appearance(chosen).encoded()) == .appearance(chosen))
    }

    @Test func anUnknownLookReadsAsClassic() throws {
        let payload = Data(#"{"appearance":{"_0":{"look":"sparkly","revision":2}}}"#.utf8)
        guard case .appearance(let preference) = try Wire.decode(payload) else {
            Issue.record("not an appearance")
            return
        }
        #expect(preference.look == .classic)
        #expect(preference.revision == 2)
    }
}

@Suite("Leaving early on the wire")
struct LeavingEarlyWireTests {
    @Test func aTournamentNobodyLeftHasNoAbsencesKey() throws {
        let json = String(decoding: try JSONCoding.encoder.encode(TournamentFixture.make(.americano, players: 9, courts: 2)), as: UTF8.self)
        #expect(!json.contains("absences"))
    }

    @Test func absencesRoundTrip() throws {
        var tournament = TournamentFixture.make(.americano, players: 9, courts: 2)
        tournament.absences = [
            TournamentAbsence(player: TournamentFixture.playerID(2), from: 1, until: 3),
            TournamentAbsence(player: TournamentFixture.playerID(4), from: 5),
        ]
        let decoded = try JSONCoding.decoder.decode(Tournament.self, from: JSONCoding.encoder.encode(tournament))
        #expect(decoded == tournament)
    }

    @Test func setAwayRoundTrips() throws {
        let p = (0 ..< 9).map { TournamentFixture.playerID($0) }
        let placed = RoundPlacement(
            courts: [BySide(a: [p[0], p[1]], b: [p[2], p[3]]), BySide(a: [p[5], p[6]], b: [p[7], p[8]])],
            sitOuts: []
        )
        for kind in [
            EventKind.setAway(player: p[4], isAway: true, after: 3, placed: nil),
            EventKind.setAway(player: p[4], isAway: false, after: 6, placed: placed),
        ] {
            #expect(try JSONCoding.decoder.decode(EventKind.self, from: JSONCoding.encoder.encode(kind)) == kind)
        }
    }

    @Test func anOlderBuildReadsSetAwayAsUnrecognisedAndPassesItOn() throws {
        let event = MatchEvent(
            id: EventID(device: DeviceID(), seq: 1), lamport: 4,
            kind: .setAway(player: TournamentFixture.playerID(4), isAway: true, after: 2, placed: nil)
        )
        let json = String(decoding: try JSONCoding.encoder.encode(event), as: UTF8.self)
        #expect(json.contains("\"setAway\""))
        let older = Data(json.replacingOccurrences(of: "\"setAway\"", with: "\"setAwayFromTheFuture\"").utf8)
        let read = try JSONCoding.decoder.decode(MatchEvent.self, from: older)
        #expect(read.kind == .unrecognised)
        #expect(!read.isUndoable)
        let passedOn = try JSONCoding.decoder.decode(MatchEvent.self, from: JSONCoding.encoder.encode(read))
        #expect(passedOn.unrecognisedKind == read.unrecognisedKind)
    }

    @Test func americanoDrawsCarryPlacement() throws {
        let tournament = try TournamentFixture.drawing(TournamentFixture.make(.americano, players: 9, courts: 2), rounds: 2)
        let sitOuts = TournamentEngine.sitOuts(for: tournament)
        let placed = try #require(TournamentEngine.placement(of: tournament, sitOuts: sitOuts))
        let drawn = try TournamentEngine.appendingRound(to: tournament, sitOuts: sitOuts)
        #expect(placed == RoundPlacement(try #require(drawn.currentRound)))
    }

    /// The display settings as a build from before a court could be swapped on its own reads
    /// them: the same keys, and nothing else.
    private struct DisplayBeforeCourts: Decodable {
        var isMirrored: Bool
        var areColorsSwapped: Bool
        var revision: UInt64
        var updatedAt: Date
    }

    @Test func aCourtsOwnColoursDoNotTripAnOlderBuild() throws {
        let newer = DisplayPreferences().setting(colorsSwapped: true).setting(court: 1, swapped: true)
        let older = try JSONCoding.decoder.decode(DisplayBeforeCourts.self, from: JSONCoding.encoder.encode(newer))
        #expect(older.areColorsSwapped)
        #expect(older.revision == newer.revision)

        let fromOlder = #"{"isMirrored":false,"areColorsSwapped":true,"revision":2,"updatedAt":0}"#
        let read = try JSONCoding.decoder.decode(DisplayPreferences.self, from: Data(fromOlder.utf8))
        #expect(read.swappedCourts.isEmpty)
        #expect(read.areColorsSwapped)
    }

    /// The buzz settings as a build from before a team could be Me reads them. `me` is
    /// optional there too, and a player Me keeps the shape it always had.
    private struct HapticsBeforeTeams: Decodable {
        struct OlderMe: Decodable { var session: UUID; var player: PlayerID }
        var mode: HapticMode
        var strength: HapticStrength
        var me: OlderMe?
        var revision: UInt64
        var schema: Int
    }

    @Test func aTeamAsMeDoesNotTripAnOlderBuild() throws {
        let team = HapticPreferences().setting(mode: .byTeam, strength: .strong)
            .choosing(side: MySide(session: UUID(), side: .b, name: "Kari"))
        let older = try JSONCoding.decoder.decode(HapticsBeforeTeams.self, from: JSONCoding.encoder.encode(team))
        #expect(older.mode == .byTeam)
        #expect(older.strength == .strong)
        #expect(older.me == nil)
        #expect(older.revision == team.revision)

        let player = Me(session: UUID(), player: PlayerID())
        let asPlayer = HapticPreferences().choosing(me: player)
        let read = try JSONCoding.decoder.decode(HapticsBeforeTeams.self, from: JSONCoding.encoder.encode(asPlayer))
        #expect(read.me?.player == player.player, "a player Me reads in the shape it always had")
    }
}

@Suite("Picked teams on the wire")
struct PickedTeamsWireTests {
    private enum PointBeforePicks: Decodable {
        case point(round: Int, court: Int, team: TeamSide)
    }

    private struct TableBeforePicks: Decodable {
        var id: UUID
        var revision: Int
        var standard: ShareAccess
    }

    private func placement() -> RoundPlacement {
        let p = (0 ..< 5).map { _ in PlayerID() }
        return RoundPlacement(courts: [BySide(a: [p[2], p[1]], b: [p[0], p[3]])], sitOuts: [p[4]])
    }

    @Test func aPickRoundRoundTrips() throws {
        for kind in [
            EventKind.pickRound(round: 0, at: nil, placed: placement()),
            EventKind.pickRound(round: 3, at: Date(timeIntervalSince1970: 5_000), placed: placement()),
        ] {
            #expect(try JSONCoding.decoder.decode(EventKind.self, from: JSONCoding.encoder.encode(kind)) == kind)
        }
    }

    @Test func anOlderBuildKeepsAPickRoundAsUnrecognised() throws {
        let event = MatchEvent(id: EventID(device: DeviceID(), seq: 1), lamport: 4, kind: .pickRound(round: 0, placed: placement()))
        let json = String(decoding: try JSONCoding.encoder.encode(event), as: UTF8.self)
        #expect(json.contains("\"pickRound\""))
        let older = Data(json.replacingOccurrences(of: "\"pickRound\"", with: "\"pickRoundFromTheFuture\"").utf8)
        let read = try JSONCoding.decoder.decode(MatchEvent.self, from: older)
        #expect(read.kind == .unrecognised)
        let passedOn = try JSONCoding.decoder.decode(MatchEvent.self, from: JSONCoding.encoder.encode(read))
        #expect(passedOn.unrecognisedKind == read.unrecognisedKind)
    }

    @Test func picksAreWrittenOnlyWhenAPickStands() throws {
        let p = (0 ..< 4).map { _ in PlayerID() }
        let drawn = FriendlyRound(index: 0, teams: BySide(a: [p[0], p[1]], b: [p[2], p[3]]))
        let json = String(decoding: try JSONCoding.encoder.encode(drawn), as: UTF8.self)
        #expect(!json.contains("picks"))
        #expect(!json.contains("earlierLineups"))
        #expect(try JSONCoding.decoder.decode(FriendlyRound.self, from: JSONCoding.encoder.encode(drawn)) == drawn)

        let picked = FriendlyRound(
            index: 0, teams: BySide(a: [p[2], p[1]], b: [p[0], p[3]]),
            picks: 1, earlierLineups: [RoundPlacement(drawn)]
        )
        #expect(try JSONCoding.decoder.decode(FriendlyRound.self, from: JSONCoding.encoder.encode(picked)) == picked)
    }

    @Test func aPointsLineupIsOptional() throws {
        let plain = EventKind.point(round: 0, court: 0, team: .a)
        #expect(String(decoding: try JSONCoding.encoder.encode(plain), as: UTF8.self) == #"{"point":{"court":0,"round":0,"team":"a"}}"#)

        let stamped = EventKind.point(round: 0, court: 0, team: .a, lineup: 1)
        let data = try JSONCoding.encoder.encode(stamped)
        #expect(try JSONCoding.decoder.decode(EventKind.self, from: data) == stamped)
        guard case .point(let round, _, let team) = try JSONCoding.decoder.decode(PointBeforePicks.self, from: data) else {
            Issue.record("an older build cannot read a point that names its line-up")
            return
        }
        #expect(round == 0)
        #expect(team == .a)
    }

    @Test func hostProtocolIsOptionalBothWays() throws {
        let table = ShareAccessTable(standard: .full)
        #expect(!String(decoding: try JSONCoding.encoder.encode(table), as: UTF8.self).contains("hostProtocol"))
        #expect(try JSONCoding.decoder.decode(ShareAccessTable.self, from: JSONCoding.encoder.encode(table)).hostProtocol == nil)

        let stamped = table.with(hostProtocol: 5)
        #expect(stamped.revision == table.revision + 1)
        #expect(stamped.with(hostProtocol: 5) == stamped, "stamping the same protocol again is no revision")
        let data = try JSONCoding.encoder.encode(stamped)
        #expect(try JSONCoding.decoder.decode(ShareAccessTable.self, from: data).hostProtocol == 5)
        #expect(try JSONCoding.decoder.decode(TableBeforePicks.self, from: data).revision == stamped.revision)
    }

    @Test func aFriendlyWithAPickedRoundNeedsProtocolFive() {
        let p = (0 ..< 4).map { Player(name: "P\($0)") }
        let teams = BySide(a: [p[0].id, p[1].id], b: [p[2].id, p[3].id])
        let rules = [PairingRule(kind: .apart, players: [p[0].id, p[2].id])]
        let drawn = FriendlySession(players: p, rounds: [FriendlyRound(index: 0, teams: teams)], pairingRules: rules)
        #expect(SessionState.friendly(drawn).sharingProtocolNeeded == 3)

        var picked = drawn
        picked.rounds[0].picks = 1
        picked.rounds[0].earlierLineups = [RoundPlacement(courts: [teams], sitOuts: [])]
        #expect(SessionState.friendly(picked).sharingProtocolNeeded == 5)
        #expect(Wire.sharingProtocol == 5)
    }
}
