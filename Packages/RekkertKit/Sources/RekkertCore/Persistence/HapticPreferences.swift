import Foundation

/// When the watch buzzes, and what the buzz says.
///
/// It travels between a phone and its own watch so either can set it, and it is the watch
/// alone that acts on it — the phone is propped at the side of the court with nobody holding
/// it, and a buzz there is a buzz nobody feels.
///
/// Unlike the scoreboard's preferences this one is never reset. Which way round the board
/// reads answers a question about today's match; how much you want your wrist tapped does
/// not, and somebody who set it in March should find it still set in June.
public struct HapticPreferences: Codable, Sendable, Hashable {
    public var mode: HapticMode
    /// Skips the points scored on this device. The watch already taps when its own scoreboard
    /// is tapped, so the point you have just pressed is the one you least need telling about.
    public var onlyWhenSomeoneElseScores: Bool
    public var strength: HapticStrength
    /// Drops the watch's undo button and makes its whole score page the target: one tap for
    /// your point, two for theirs, and a long press to take the last one back.
    public var tapAnywhere: Bool
    public var workoutOnMatchStart: WorkoutCue
    public var workoutOnMatchEnd: WorkoutCue
    /// Who the wearer is in a tournament, so only their own court buzzes and their team
    /// follows them through the draw. Kept with the session it was chosen in, so it never
    /// carries into the next one.
    public var me: Me?
    /// Who the wearer is where the teams are fixed and nobody is listed by id: a team, and the
    /// player's name when one was picked. Kept apart from `me`, whose shape older builds read,
    /// and never set at the same time as it.
    public var mySide: MySide?
    /// Ordered by a counter rather than the clock, for the reason the scoreboard's own
    /// preferences are: two devices' clocks agree closely but not exactly, and a press made a
    /// moment after one on the other device could otherwise carry an earlier timestamp and be
    /// thrown away.
    public var revision: UInt64
    public var updatedAt: Date
    /// How many of these fields the build that last saved it knew about. Raised whenever one
    /// is added.
    private(set) var schema: Int

    private static let currentSchema = 3

    public init(
        mode: HapticMode = .off,
        onlyWhenSomeoneElseScores: Bool = true,
        strength: HapticStrength = .medium,
        tapAnywhere: Bool = false,
        workoutOnMatchStart: WorkoutCue = .off,
        workoutOnMatchEnd: WorkoutCue = .off,
        me: Me? = nil,
        mySide: MySide? = nil,
        revision: UInt64 = 0,
        updatedAt: Date = .distantPast
    ) {
        self.mode = mode
        self.onlyWhenSomeoneElseScores = onlyWhenSomeoneElseScores
        self.strength = strength
        self.tapAnywhere = tapAnywhere
        self.workoutOnMatchStart = workoutOnMatchStart
        self.workoutOnMatchEnd = workoutOnMatchEnd
        self.me = me
        self.mySide = mySide
        self.revision = revision
        self.updatedAt = updatedAt
        self.schema = Self.currentSchema
    }

    /// Whether anybody has said anything about it yet, which is what decides if there is
    /// something worth telling the other device on a reconnect.
    public var hasBeenSet: Bool { revision > 0 }

    /// The whole value, carried as the next revision, so it outranks whatever the other
    /// device is still holding. Absolute rather than "turn it up one": a duplicate delivery
    /// of a step would apply twice, where a duplicate of "medium" is simply medium again.
    public func setting(
        mode: HapticMode? = nil,
        onlyWhenSomeoneElseScores: Bool? = nil,
        strength: HapticStrength? = nil,
        tapAnywhere: Bool? = nil,
        workoutOnMatchStart: WorkoutCue? = nil,
        workoutOnMatchEnd: WorkoutCue? = nil,
        at date: Date = Date()
    ) -> HapticPreferences {
        HapticPreferences(
            mode: mode ?? self.mode,
            onlyWhenSomeoneElseScores: onlyWhenSomeoneElseScores ?? self.onlyWhenSomeoneElseScores,
            strength: strength ?? self.strength,
            tapAnywhere: tapAnywhere ?? self.tapAnywhere,
            workoutOnMatchStart: workoutOnMatchStart ?? self.workoutOnMatchStart,
            workoutOnMatchEnd: workoutOnMatchEnd ?? self.workoutOnMatchEnd,
            me: me,
            mySide: mySide,
            revision: revision + 1,
            updatedAt: date
        )
    }

    public func choosing(me: Me?, at date: Date = Date()) -> HapticPreferences {
        var next = setting(at: date)
        next.me = me
        next.mySide = nil
        return next
    }

    public func choosing(side: MySide?, at date: Date = Date()) -> HapticPreferences {
        var next = setting(at: date)
        next.mySide = side
        next.me = nil
        return next
    }

    public func adopting(_ other: HapticPreferences) -> HapticPreferences {
        if other.revision != revision { return other.revision > revision ? other : self }
        // A build that predates a field saves the revision it was handed without that field,
        // so the copy that still carries it has to win or the two never agree again.
        if other.schema != schema { return other.schema > schema ? other : self }
        // Same revision from both at once: settle it the same way on both devices rather
        // than letting them disagree.
        return other.updatedAt > updatedAt ? other : self
    }

    /// What the wrist should feel for a point, or nothing at all.
    ///
    /// The whole judgement of the feature, kept here rather than on the watch so it can be
    /// tested: a buzz leaves no trace a screenshot can catch.
    public func buzz(forTeam team: TeamSide, mine: TeamSide, scoredHere: Bool) -> Buzz? {
        guard mode != .off else { return nil }
        guard !(onlyWhenSomeoneElseScores && scoredHere) else { return nil }
        let isTheirs = mode == .byTeam && team != mine
        return Buzz(taps: isTheirs ? 2 : 1, strength: strength)
    }

    private enum CodingKeys: String, CodingKey {
        case mode, onlyWhenSomeoneElseScores, strength, tapAnywhere, workoutOnMatchStart, workoutOnMatchEnd
        case me, mySide, revision, updatedAt, schema
    }

    /// Hand-rolled so a file written before any one of these existed still reads. A decoder
    /// that throws does not report anything: the preference is simply dropped and comes back
    /// as the default.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        mode = try container.decodeIfPresent(HapticMode.self, forKey: .mode) ?? .off
        onlyWhenSomeoneElseScores = try container
            .decodeIfPresent(Bool.self, forKey: .onlyWhenSomeoneElseScores) ?? true
        strength = try container.decodeIfPresent(HapticStrength.self, forKey: .strength) ?? .medium
        tapAnywhere = try container.decodeIfPresent(Bool.self, forKey: .tapAnywhere) ?? false
        // A cue from a later build must not take the rest of the preferences down with it.
        workoutOnMatchStart = (try? container.decodeIfPresent(WorkoutCue.self, forKey: .workoutOnMatchStart)) ?? .off
        workoutOnMatchEnd = (try? container.decodeIfPresent(WorkoutCue.self, forKey: .workoutOnMatchEnd)) ?? .off
        me = try container.decodeIfPresent(Me.self, forKey: .me)
        mySide = try? container.decodeIfPresent(MySide.self, forKey: .mySide)
        revision = try container.decodeIfPresent(UInt64.self, forKey: .revision) ?? 0
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .distantPast
        let saved = try container.decodeIfPresent(Int.self, forKey: .schema)
            ?? (container.contains(.tapAnywhere) ? 1 : 0)
        // An older build saves a newer copy's schema without the fields it does not know, so
        // the schema is capped at what is actually here.
        let present = !container.contains(.workoutOnMatchStart) ? 1 : !container.contains(.mySide) ? 2 : Self.currentSchema
        schema = min(saved, present)
    }

    /// Hand-rolled to always write `mySide`, empty or not: its absence is how a copy re-saved
    /// by a build that predates it is told apart.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(mode, forKey: .mode)
        try container.encode(onlyWhenSomeoneElseScores, forKey: .onlyWhenSomeoneElseScores)
        try container.encode(strength, forKey: .strength)
        try container.encode(tapAnywhere, forKey: .tapAnywhere)
        try container.encode(workoutOnMatchStart, forKey: .workoutOnMatchStart)
        try container.encode(workoutOnMatchEnd, forKey: .workoutOnMatchEnd)
        try container.encodeIfPresent(me, forKey: .me)
        try container.encode(mySide, forKey: .mySide)
        try container.encode(revision, forKey: .revision)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(schema, forKey: .schema)
    }
}

public struct MySide: Codable, Sendable, Hashable {
    public var session: UUID
    public var side: TeamSide
    public var name: String?

    public init(session: UUID, side: TeamSide, name: String? = nil) {
        self.session = session
        self.side = side
        self.name = name
    }
}

public struct Me: Codable, Sendable, Hashable {
    public var session: UUID
    public var player: PlayerID

    public init(session: UUID, player: PlayerID) {
        self.session = session
        self.player = player
    }
}

public enum HapticMode: String, Codable, Sendable, Hashable, CaseIterable {
    case off
    case everyPoint
    case byTeam

    public var displayName: String {
        switch self {
        case .off: "Off"
        case .everyPoint: "Every point"
        case .byTeam: "You and them"
        }
    }

    /// The next one round, for the watch's cycling row — it is a column of buttons rather
    /// than a form, and there are only three to walk past.
    public var next: HapticMode {
        let all = HapticMode.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    /// What the wrist is being told, in the words somebody would use for it.
    public var explanation: String {
        switch self {
        case .off: "The watch stays still."
        case .everyPoint: "One tap whenever a point goes on."
        case .byTeam: "One tap for your point, two for theirs."
        }
    }
}

public enum WorkoutCue: String, Codable, Sendable, Hashable, CaseIterable {
    case off
    case ask
    case automatic

    public var startTitle: String {
        switch self {
        case .off: "Do nothing"
        case .ask: "Ask me"
        case .automatic: "Start workout"
        }
    }

    public var endTitle: String {
        switch self {
        case .off: "Do nothing"
        case .ask: "Ask me"
        case .automatic: "Stop workout"
        }
    }
}

/// How hard the tap lands.
///
/// A choice among the watch's own patterns rather than a level, because watchOS has no level
/// to set: its one haptic call takes a named pattern and nothing else, and Core Haptics — the
/// framework that would give an amplitude — is not on the watch at all. Each of these is a
/// single tap, so that one buzz and two stay tellable apart at any of them.
public enum HapticStrength: String, Codable, Sendable, Hashable, CaseIterable {
    case light
    case medium
    case strong

    public var displayName: String {
        switch self {
        case .light: "Light"
        case .medium: "Medium"
        case .strong: "Strong"
        }
    }
}

/// A point, as the thing that wants announcing rather than as the event that carried it.
public struct ScoredPoint: Equatable, Sendable {
    public var team: TeamSide
    public var round: Int
    public var court: Int
    /// The match it was played in, taken before the board was redrawn — a point that wins a
    /// match takes the session with it, and the wrist still has to know which one it was.
    public var session: UUID
    /// Which device it was entered on. Every event carries its author for good, so this
    /// survives being relayed through somebody else's phone.
    public var scoredBy: DeviceID

    public init(team: TeamSide, round: Int, court: Int, session: UUID, scoredBy: DeviceID) {
        self.team = team
        self.round = round
        self.court = court
        self.session = session
        self.scoredBy = scoredBy
    }
}

/// A tap, or two taps, at a strength. What the watch is asked to play.
public struct Buzz: Equatable, Sendable {
    public var taps: Int
    public var strength: HapticStrength

    public init(taps: Int, strength: HapticStrength) {
        self.taps = taps
        self.strength = strength
    }
}
