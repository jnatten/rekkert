import Foundation

public enum EventKind: Codable, Sendable, Hashable {
    /// `at` is when the session started, which is what the clock on the board counts from.
    /// Payload and never an ordering key: the log is ordered by Lamport stamp and device id
    /// precisely because two devices' clocks do not agree. Absent from logs written before
    /// the clock existed, which replay without one.
    ///
    /// `warmup` holds the clock until `endWarmup`. Dropped by older builds, which go straight
    /// to the game.
    case configure(SessionSetup, at: Date? = nil, warmup: Bool? = nil)
    case endWarmup(at: Date)
    /// `round` is ignored by traditional matches, which have only one scoreline. In a
    /// tournament it addresses the round explicitly, so an edit to an earlier round
    /// cannot land on the current one just because it arrived late.
    ///
    /// `lineup` is how many picks the scoring device had seen standing on a friendly's round,
    /// absent when none: a point scored without a pick cancels it (spec 010, D-12). Dropped by
    /// older builds, which never apply a pick, so reading it as 0 is right for them too.
    case point(round: Int, court: Int, team: TeamSide, lineup: Int? = nil)
    case setScore(round: Int, court: Int, points: BySide<Int>)
    /// Corrects who is serving. Absolute rather than "swap", so two devices fixing it at
    /// once land on the same answer instead of swapping twice.
    case setFirstServer(round: Int, court: Int, index: Int)
    /// Corrects who serves in full: where the rotation starts and, per side, which partner
    /// goes first. Absolute for the same reason as `setFirstServer`, which it supersedes —
    /// that one stays so logs written before it still replay.
    case setServeOrder(round: Int, court: Int, order: ServeOrder)
    /// On a golden/star sudden-death point the receiving team picks which side it is
    /// served to. `round` and `court` name a tournament court; absent from older builds,
    /// which had no tournament court to choose on.
    case chooseServeSide(ServeCourt, round: Int? = nil, court: Int? = nil)
    case setRoundConfirmed(round: Int, isConfirmed: Bool)
    /// Calls a tournament round off so it counts for nobody. Only the last round can be,
    /// so a cancel that arrives after the next draw cannot void what that draw was built on.
    case setRoundCancelled(round: Int, isCancelled: Bool)
    /// The whistle in winner court: closes round `round` wherever it stands. Naming the
    /// round makes it idempotent — if both devices whistle, the second is a no-op instead
    /// of closing a second round. `at` is where the next round's clock starts.
    case endRound(round: Int, at: Date? = nil)
    /// Draws the round after `after`, and only if that is still the last one — so two
    /// devices advancing at once produce one new round, not two. `at` is where the drawn
    /// round's clock starts.
    ///
    /// `sitOuts` are players picked to sit the round out, the rest of the bench drawn as
    /// usual. With them it also draws the round after `after` again when that has already
    /// been drawn but nothing has been played in it, which is how the bench is picked by
    /// hand: the round is drawn as always, then drawn again around who is actually there.
    /// Absent from older builds, which drop it and keep the round they drew.
    ///
    /// `placed` is where the draw put everybody, as the device that drew it worked it out. A
    /// ladder or Mexicano round is drawn from the scores before it, and a point or a
    /// correction that raced the draw can land before it and change them; carried, the round
    /// stays where people walked onto it. Absent from Americano and from draws made before it
    /// existed, which are worked out here as they always were, and dropped by older builds,
    /// which work it out themselves.
    case nextRound(after: Int, at: Date? = nil, sitOuts: [PlayerID]? = nil, placed: RoundPlacement? = nil)
    /// The teams picked by hand for a friendly's round (spec 010): the round in play, replaced
    /// while nothing has been scored in it, or the next one, once the round in play is over,
    /// whether or not a draw got there first. Anything else is turned away. `at` starts the clock
    /// of a round it adds. Older builds read it as `unrecognised`, so they are kept off.
    case pickRound(round: Int, at: Date? = nil, placed: RoundPlacement)
    /// A timed ladder round's countdown, paused, resumed or snoozed. The whole clock as the
    /// device that changed it worked it out, so two snoozes at once add their minutes once.
    case setRoundClock(round: Int, clock: RoundClock)
    /// A player of an Americano or Mexicano gone, or back (spec 008). `after` is the last round the
    /// marking device held, and `placed` its redraw of it, taken only while that is still the round
    /// in play. Not undoable. Older builds read it as `unrecognised`, so they are kept off.
    case setAway(player: PlayerID, isAway: Bool, after: Int, placed: RoundPlacement? = nil)
    /// Ends the session. `archive` is false when it is being thrown away rather than kept,
    /// and travels with the event so the other device does not file it either.
    case finish(archive: Bool)
    /// Picks an archived session back up. It carries the whole state rather than the events
    /// that built it, because the log a session was played from is not kept once it is
    /// filed away — only what it came to.
    ///
    /// `takingBack` names the session a result was taken back from, when that is what this
    /// is: the same match going on, so whatever filed that session's record should drop it.
    case restore(SessionState, takingBack: UUID? = nil)
    case undo(EventID)
    /// Something a newer build recorded that this one cannot read. It changes nothing here, but
    /// it is kept and passed on as it came: dropped, it would leave a hole the log could never
    /// fill, and every batch it travelled in would be refused along with it.
    case unrecognised
}

public struct MatchEvent: Codable, Sendable, Hashable, Identifiable {
    public let id: EventID
    public let lamport: UInt64
    public let kind: EventKind
    /// What `kind` was on the wire, when this build could not read it.
    public let unrecognisedKind: JSONValue?
    /// When the device that recorded it did, by its own clock. For the timeline only: the
    /// log is ordered by Lamport stamp, and nothing that decides the score reads this.
    /// Absent from events written before it existed, and dropped by an older build that
    /// passes one on, which is harmless because an event is known by its id.
    public let at: Date?

    public init(id: EventID, lamport: UInt64, kind: EventKind, at: Date? = nil) {
        self.id = id
        self.lamport = lamport
        self.kind = kind
        self.unrecognisedKind = nil
        self.at = at
    }

    private enum CodingKeys: String, CodingKey { case id, lamport, kind, at }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(EventID.self, forKey: .id)
        lamport = try container.decode(UInt64.self, forKey: .lamport)
        at = try container.decodeIfPresent(Date.self, forKey: .at)
        if let known = try? container.decode(EventKind.self, forKey: .kind) {
            kind = known
            unrecognisedKind = nil
        } else {
            kind = .unrecognised
            unrecognisedKind = try container.decode(JSONValue.self, forKey: .kind)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(lamport, forKey: .lamport)
        try container.encodeIfPresent(at, forKey: .at)
        if let unrecognisedKind {
            try container.encode(unrecognisedKind, forKey: .kind)
        } else {
            try container.encode(kind, forKey: .kind)
        }
    }

    /// A moment to a hundredth of a second: fine enough to time a point's way to another device
    /// to within a tenth (spec 005, FR-006), and still a dozen bytes shorter on every event than
    /// the full-precision number.
    public static func stamp(_ date: Date = Date()) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate * 100).rounded() / 100)
    }

    /// Events an undo can target. Configuration and undo itself are excluded so that
    /// "undo" always means "take back the last thing that changed the score".
    public var isUndoable: Bool {
        switch kind {
        case .point, .setScore, .setRoundConfirmed, .setRoundCancelled, .nextRound, .pickRound, .finish, .endRound: true
        // A serve correction is its own undo — swapping again puts it back — and undo
        // should keep meaning "take back the last thing that changed the score".
        case .configure, .endWarmup, .restore, .undo, .chooseServeSide, .setFirstServer, .setServeOrder, .setRoundClock,
             .setAway, .unrecognised: false
        }
    }
}

extension EventKind {
    /// The moment the few kinds that carry one were stamped with, for logs whose events
    /// predate `MatchEvent.at`.
    public var payloadDate: Date? {
        switch self {
        case .configure(_, let at, _), .endRound(_, let at), .nextRound(_, let at, _, _), .pickRound(_, let at, _): at
        case .endWarmup(let at): at
        case .point, .setScore, .setFirstServer, .setServeOrder, .chooseServeSide, .setRoundClock,
             .setRoundConfirmed, .setRoundCancelled, .setAway, .finish, .restore, .undo, .unrecognised: nil
        }
    }
}
