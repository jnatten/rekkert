import Foundation

/// One canonical coder. `.sortedKeys` matters: JSONEncoder does not otherwise guarantee
/// key order, and the application-context channel silently skips a payload identical to
/// the last one — so the bytes must be stable for equal state and differ for unequal.
public enum JSONCoding {
    public static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    public static var decoder: JSONDecoder { JSONDecoder() }
}

/// What a phone and its own watch tell each other about a workout.
///
/// Only the watch can hold one, so the traffic is lopsided: the phone asks for something to
/// happen to it, and the watch says what it is doing. Starting is not in here — the phone
/// starts one by launching the watch app with a workout configuration, which is Health's
/// own way of asking, and needs no message of ours.
///
/// Which direction a case travels is the only thing keeping `pause` and `paused` apart, so
/// every one of them says so.
public enum WorkoutSignal: Codable, Sendable, Hashable {
    /// Phone to watch: end the workout and save it.
    case stop
    /// Phone to watch: hold it where it is, or pick it up again.
    case pause
    case resume
    /// Watch to phone: one is running, and has been since this moment.
    case running(since: Date)
    /// Watch to phone: one is running but held, and the clock stopped at this reading. The
    /// reading rather than the moment it stopped, because a held clock does not move: this
    /// goes on being true however long afterwards it is repeated.
    case paused(since: Date, elapsed: TimeInterval)
    /// Watch to phone: none is running.
    case idle
    /// Watch to phone: this one ended and Health kept it. The phone files it, because the
    /// watch keeps no history of its own.
    case finished(WorkoutRecord)
    /// Watch to phone: how a finished one's heart rate and energy went, read out of Health
    /// after it ended. Its own message rather than part of `finished`, which goes the moment
    /// the workout ends and must not wait on a query.
    case series(WorkoutSeries)
    /// Either way: how hard a finished one felt, 1 to 10. The watch puts it in Health, the
    /// phone files it with the record, and both stop asking.
    case rated(workoutID: UUID, effort: Int)
    /// Either way: the question was waved off. Both stop asking, and nothing is written.
    case skipped(workoutID: UUID)
}

/// What a phone and its own watch say to each other about joining somebody else's match.
///
/// The wrist asks and the phone goes and does it, since the phone has the better links. When
/// the phone cannot, the watch dials the host itself over Bluetooth.
///
/// The code goes between the phone and the watch in the same pocket and nowhere else.
/// `FanOutTransport.Scope.sharedSession` drops this case, which matters more here than for
/// anything else on the wire: handing the code to a peer would hand over the key to the match.
public enum SharingSignal: Codable, Sendable, Hashable {
    /// Watch to phone: join this one.
    case join(SessionCode)
    /// Watch to phone: stop looking.
    case cancel
    /// Phone to watch: here is how it is going. `limit` comes with a full match, to say how many
    /// it takes.
    case state(SharingState, limit: Int? = nil)
    /// Phone to watch: the match this phone is a guest on, so the wrist can reach the host
    /// itself. Nil when it is on none.
    case standby(SharingStandby?)
    /// Phone to watch: what the phone is sharing, for a host's watch to show.
    case hostingStatus(HostingStatus)
    /// Watch to phone: share the match, or stop sharing it.
    case startHosting
    case stopHosting
    /// Watch to phone: send me the match you are on.
    case followPhone
    /// Phone to watch: the host stopped sharing the match the phone was a guest on, and its copy
    /// went to History. With who the host said they are, if they did.
    case hostStoppedSharing(host: String?, reason: SharingStopReason? = nil)
    case answered(BetweenMatchesAnswer)
    case newMatch(NewMatchNotice)
}

public enum SharingStopReason: String, Codable, Sendable, Hashable {
    case host, idle
}

public struct SharingStandby: Codable, Sendable, Hashable {
    public var code: SessionCode
    public var isThrough: Bool
    public var share: UUID?
    public var startedAt: Date?
    /// Since when the host has been out of reach, once it has been long enough to say so.
    public var hostOutOfReachSince: Date?
    /// Bluetooth off or not allowed on the phone, with nothing else reaching the host (FR-008).
    public var radioTrouble: SharingFailure?
    /// Who the host said they are, for the wrist to call the match by.
    public var hostName: String?
    /// When the phone said it, each time it said it. One said before the pair last lost each other
    /// can be handled after they are back, and is no word on how things are now.
    public var issuedAt: Date?

    public init(
        code: SessionCode, isThrough: Bool, share: UUID? = nil, startedAt: Date? = nil,
        hostOutOfReachSince: Date? = nil, radioTrouble: SharingFailure? = nil, hostName: String? = nil,
        issuedAt: Date? = nil
    ) {
        self.code = code
        self.isThrough = isThrough
        self.share = share
        self.startedAt = startedAt
        self.hostOutOfReachSince = hostOutOfReachSince
        self.radioTrouble = radioTrouble
        self.hostName = hostName
        self.issuedAt = issuedAt
    }
}

public struct ParticipantSummary: Codable, Sendable, Hashable, Identifiable {
    public var id: DeviceID
    public var name: String?
    public var state: ParticipantState

    public init(id: DeviceID, name: String?, state: ParticipantState) {
        self.id = id
        self.name = name
        self.state = state
    }
}

public struct HostingStatus: Codable, Sendable, Hashable {
    public var isSharing: Bool
    public var code: SessionCode?
    public var joinLink: URL?
    public var qr: Data?
    public var participants: [ParticipantSummary]
    public var canShare: Bool
    public var failure: SharingFailure?
    /// Sent both live and queued, so one can overtake the other: the older is the one ignored.
    public var issuedAt: Date?
    public var endedBy: SharingStopReason?
    /// How many guests the host takes, for "N of M on". Absent from 1.1 and older.
    public var limit: Int?

    public init(
        isSharing: Bool,
        code: SessionCode? = nil,
        joinLink: URL? = nil,
        qr: Data? = nil,
        participants: [ParticipantSummary] = [],
        canShare: Bool,
        failure: SharingFailure? = nil,
        issuedAt: Date? = nil,
        endedBy: SharingStopReason? = nil,
        limit: Int? = nil
    ) {
        self.isSharing = isSharing
        self.code = code
        self.joinLink = joinLink
        self.qr = qr
        self.participants = participants
        self.canShare = canShare
        self.failure = failure
        self.issuedAt = issuedAt
        self.endedBy = endedBy
        self.limit = limit
    }
}

/// How a join is going, as much of it as is worth saying on a wrist.
///
/// A cut-down `SharedSession.Phase`: no `hosting`, which a watch cannot do, and the failure
/// flattened to its three reasons rather than carrying `LocalNetworkTransport.Failure` — that
/// belongs to a transport the watch does not build.
public enum SharingState: Codable, Sendable, Hashable {
    case off
    case searching
    case joined
    case failed(SharingFailure)
}

public enum SharingFailure: String, Codable, Sendable, Hashable {
    case notFound, rejected, blocked
    /// The phone never heard the code. Not one of the transport's own answers — a join is
    /// live or it is nothing, so a watch whose message did not land has to be told, rather
    /// than left watching a search that was never started.
    case unreachable
    case noRoom
    case bluetoothOff
    case bluetoothDenied
    /// The host's build cannot take this one's guests (spec 005, FR-015).
    case needsUpdate
}

public enum Wire: Codable, Sendable, Hashable {
    /// "Here is what I have" — the reply carries whatever the sender is missing.
    ///
    /// `from` is the sender's own device id, which is how a phone and its own watch learn to
    /// recognise each other's work. Every event already carries its author, but nothing else
    /// says which of those authors is the other half of this pair — and "somebody else scored
    /// that" has to mean somebody other than the two of you. Optional, and absent from older
    /// builds, which decode this without it and go on as they did.
    ///
    /// `clock` is the sender's time as it wrote this, for the far end to bound the offset between
    /// the two clocks by the round trip (spec 005, D-2). `protocol` is the sender's sharing
    /// protocol. Both absent from 1.1 and older.
    case hello(sessionID: UUID, vector: VersionVector, from: DeviceID? = nil, clock: Date? = nil, protocol: Int? = nil)
    /// `offsets` is the sender's bounds on the recipient's clock and on each event's author's,
    /// so a guest can time a point another guest tapped. Absent from 1.1 and older.
    ///
    /// `stamps` say when a device had an event in `events`, by its own clock (spec 005, FR-010,
    /// FR-010a). On a link: when a point tapped on a watch following its phone reached that phone,
    /// which is when it was first on the shared link, passed on as it came. To a phone's own
    /// watch: when the phone had each event. Absent from 1.1 and older.
    case events(sessionID: UUID, events: [MatchEvent], offsets: [DeviceID: ClockSpan]? = nil, stamps: [Stamp]? = nil)
    /// Whole-log backstop, used on the coalescing application-context channel. `role` is the
    /// sender's, for its own watch; absent from older builds and from what goes to other phones.
    /// `access` is the host's say on what each phone may do, so a guest has it the moment it has
    /// the match: from the host to everybody, and from a guest to its own watch. Absent from older
    /// builds, whose guests go on allowing everything until told.
    /// `stamps`, to this device's own watch only, are when the phone had the points of the last
    /// minute, by their place in the log's order, as on `events`: whichever of the two reaches the
    /// watch first times the hop.
    case snapshot(MatchLog, role: SessionRole? = nil, access: ShareAccessTable? = nil, stamps: [Stamp]? = nil)
    /// "The session you are offering ended here." Retiring a session is otherwise
    /// knowledge one device holds alone: it refuses every packet for that session, and a
    /// counterpart that never heard the ending goes on scoring into a match that can no
    /// longer reach it. `archive` says how it ended — kept, or thrown away — so a counterpart
    /// that missed the ending files it the same way rather than keeping a match the people
    /// on it called off.
    ///
    /// `farewell` is the log as it stood when it ended, when the sender still has it. The
    /// point that ended a match is in there and nowhere else once the outbox is cleared, so
    /// a counterpart that was out of reach for that one point files the same result as
    /// everybody else instead of a match stopped a point short. Optional, and absent from
    /// older builds, which decode this without it and go on as they did.
    case retired(sessionID: UUID, archive: Bool, farewell: MatchLog? = nil)
    /// Saved configurations, so a session can be started from either device.
    case presets(PresetLibrary)
    /// How the phone should draw its scoreboard, so the watch can flip it.
    case display(DisplayPreferences)
    /// Who is carrying the whistle. The log says nothing about it — a guest's log is the
    /// host's log — and a watch has no way to tell whose phone it is paired to.
    case role(SessionRole)
    /// "I have stepped off this session" — between a phone and its own watch only, never to
    /// anybody else's phone. The pair mirrors one match, so a leave on one side has to be a
    /// leave on the other, and nothing is retired: the match goes on for whoever is still on it.
    case left(sessionID: UUID)
    /// Whether this phone's own watch is on a workout, and the summary once it ends. The live
    /// reading never goes: what does is the ended workout's, and only ever to this phone.
    case workout(WorkoutSignal)
    /// When the watch buzzes, so it can be set from whichever device is in your hand. Only
    /// the watch acts on it — the phone has no wrist to tap.
    case haptics(HapticPreferences)
    /// Which look this phone draws; its own watch follows it. Never to anybody else's device.
    case appearance(AppearancePreference)
    /// Joining somebody's match from the wrist: the code one way, how it is going the other.
    /// Between a phone and its own watch only — it carries the code.
    case sharing(SharingSignal)
    /// Watch to phone: a match the watch had on and has just let go of for another. The watch
    /// keeps no history, so this is the only way what was played on it reaches one. Absent from
    /// older builds, which cannot read it and drop it.
    case displaced(MatchLog)
    /// What each phone on the code may do. Host to every guest, and a guest's phone to its own
    /// watch. Dropped by older builds, which go on allowing everything.
    case access(ShareAccessTable)
    /// Guest's phone to host: who it is, so the host can tell the phones on its code apart.
    case guestCard(GuestCard)
    /// Host to every guest, before it lets go: this match is no longer shared.
    case sharingStopped(sessionID: UUID, reason: SharingStopReason? = nil)
    /// Host to a phone saying hello when the match already has as many guests as it takes.
    /// `limit` is how many that is, absent from 1.1 and older.
    case noRoom(sessionID: UUID, limit: Int? = nil)
    /// Host to a guest whose sharing protocol is too old to follow the match. Nothing sends it
    /// yet: it is here so a later breaking change can say so plainly to builds from spec 005 on.
    case needsUpdate(sessionID: UUID)
    /// Asked with no reading, answered with the far clock's. Small enough for one radio chunk
    /// each way, so the round trip bounds the clocks far tighter than a push does (spec 005,
    /// D-2). Sent only to devices whose hello carried a `protocol`.
    case clock(reading: Date? = nil)

    /// The sharing protocol this build speaks: 5 from spec 010 (picked teams), 4 from spec 008
    /// (leaving early), 3 from spec 006 (pairing rules), 2 from spec 005, absent (1) before it.
    public static let sharingProtocol = 5

    public func encoded() throws -> Data {
        try JSONCoding.encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> Wire {
        try JSONCoding.decoder.decode(Wire.self, from: data)
    }
}

/// One connection to another phone, so what arrives on it can be put down to whoever is on
/// the far end.
public struct LinkID: Hashable, Sendable {
    public let raw: UUID

    public init(_ raw: UUID = UUID()) { self.raw = raw }
}

public enum LinkDropReason: String, Codable, Sendable, Hashable {
    case timeout, radioOff, closedByPeer, hungUp, refused, unknown
}

public enum LinkChange: Sendable, Hashable {
    case up(LinkID)
    /// `detail` is one short code for a local-network drop (spec 005, D-3).
    case down(LinkID, LinkDropReason, detail: String? = nil)
}

public struct InboundPacket: Sendable {
    public let payload: Data
    public let reply: (@Sendable (Data) -> Void)?
    /// Whether this came from this device's own watch or phone rather than from somebody
    /// else's. Nothing on the wire says so — the pair holds the same match, so its packets
    /// name the session already on screen — and a join has to be able to tell an offer from
    /// its own wrist repeating what it has.
    public let isFromPairedDevice: Bool
    public let link: LinkID?

    public init(
        payload: Data,
        reply: (@Sendable (Data) -> Void)? = nil,
        isFromPairedDevice: Bool = false,
        link: LinkID? = nil
    ) {
        self.payload = payload
        self.reply = reply
        self.isFromPairedDevice = isFromPairedDevice
        self.link = link
    }
}

/// What `MatchStore` needs from the outside world. WatchConnectivity implements it for
/// real; the tests implement it in memory, which is how convergence gets covered on macOS.
public protocol PeerTransport: Sendable {
    var inbound: AsyncStream<InboundPacket> { get }
    /// Fires when the peer becomes reachable or unreachable, which is when anti-entropy
    /// is worth running.
    var reachability: AsyncStream<Bool> { get }
    var isReachable: Bool { get }

    func activate()
    /// Returns the peer's reply, or `nil` if the message was not delivered.
    func sendLive(_ payload: Data) async -> Data?
    func publishSnapshot(_ payload: Data)
    /// Hands the payload to a queue that survives the counterpart not running. Delivery is
    /// eventual and unacknowledged, so it supplements the outbox rather than replacing it.
    func queue(_ payload: Data)

    /// Throws away any snapshot being kept for peers that arrive later. Called when a session
    /// ends: what is cached at that moment is the farewell, and handing it to somebody who
    /// turns up afterwards would file a result for a match they never played.
    ///
    /// Declared here rather than only in the extension below. A member that exists solely in
    /// a protocol extension dispatches statically, so through an `any PeerTransport` the
    /// default would be the only one that ever ran.
    func forgetSnapshot()

    /// How many counterparts are reachable. `isReachable` stays "is anyone there", because
    /// that is what decides whether a live send is worth attempting; this is what a UI counts.
    var reachableCount: Int { get }

    /// This device's own watch or phone, as against anybody at all.
    var isPairReachable: Bool { get }

    /// Each link to another phone coming up or going down, and why it went. Empty for a
    /// transport that has no links of its own to tell apart.
    var linkChanges: AsyncStream<LinkChange> { get }

    /// Stops carrying the match to whoever is on `link`: a guest past the limit.
    func refuse(_ link: LinkID)

    /// Every other phone this reaches one at a time, by the link it is on, while that link is up.
    /// Empty for a transport whose far end is one device.
    var links: [LinkID] { get }

    /// The far end of one link alone: its reply, or `nil`.
    func sendLive(_ payload: Data, on link: LinkID) async -> Data?

    /// `sendLive` to whatever is not on a link: the pair, folded as `sendLive` folds.
    func sendLiveBesideLinks(_ payload: Data) async -> Data?

    /// Whether anything is there that is not on a link.
    var isReachableBesideLinks: Bool { get }

    /// The radio `link` is on, while it is up (spec 005, D-3).
    func radio(of link: LinkID) -> LinkRadio?

    /// Stops carrying the match to this device's own watch or phone while `holding`, and only
    /// to it: a watch too old to draw a friendly's pairing rules (spec 006, FR-014).
    func holdSessionFromPair(_ holding: Bool)
}

extension PeerTransport {
    public func forgetSnapshot() {}
    public var reachableCount: Int { isReachable ? 1 : 0 }
    public var isPairReachable: Bool { isReachable }
    public var linkChanges: AsyncStream<LinkChange> { AsyncStream { $0.finish() } }
    public func refuse(_ link: LinkID) {}
    public var links: [LinkID] { [] }
    public func sendLive(_ payload: Data, on link: LinkID) async -> Data? { nil }
    public func sendLiveBesideLinks(_ payload: Data) async -> Data? {
        links.isEmpty ? await sendLive(payload) : nil
    }
    public var isReachableBesideLinks: Bool { links.isEmpty && isReachable }
    public func radio(of link: LinkID) -> LinkRadio? { nil }
    public func holdSessionFromPair(_ holding: Bool) {}
}
