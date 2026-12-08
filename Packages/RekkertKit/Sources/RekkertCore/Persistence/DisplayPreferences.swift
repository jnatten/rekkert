import Foundation

/// How the scoreboard is drawn. It travels between the devices so either can set it.
///
/// Mirroring is acted on by the phone alone — it says where you are standing relative to
/// that screen, so flipping it must not move the watch. Which side is blue is not about
/// standing anywhere, so both devices follow it.
///
/// The value is absolute rather than a "flip it" command: a duplicate delivery of a toggle
/// would cancel itself out, where a duplicate of "mirrored: true" is simply true again.
public struct DisplayPreferences: Codable, Sendable, Hashable {
    public var isMirrored: Bool
    /// A tournament draw decides which side you are on from one round to the next, so
    /// staying the blue one takes a preference of its own.
    public var areColorsSwapped: Bool
    /// Courts whose colours are turned round on their own, from that court's page on the
    /// watch. Read against `areColorsSwapped`, so the phone's swap still turns every court.
    /// Sorted, with no repeats and nothing negative.
    public private(set) var swappedCourts: [Int]
    /// Ordered by a counter rather than the clock. Two devices' clocks agree closely but
    /// not exactly, and a flip pressed a moment after one on the other device could
    /// otherwise carry an earlier timestamp and be thrown away.
    public var revision: UInt64
    public var updatedAt: Date

    public init(
        isMirrored: Bool = false,
        areColorsSwapped: Bool = false,
        swappedCourts: [Int] = [],
        revision: UInt64 = 0,
        updatedAt: Date = .distantPast
    ) {
        self.isMirrored = isMirrored
        self.areColorsSwapped = areColorsSwapped
        self.swappedCourts = Self.tidy(swappedCourts)
        self.revision = revision
        self.updatedAt = updatedAt
    }

    public var hasBeenSet: Bool { revision > 0 }

    /// The side drawn blue. Which is also, unless somebody says otherwise, the side they are
    /// on: staying the blue one is what this preference is for.
    public var blueSide: TeamSide { blueSide(court: 0) }

    /// Whether this court is drawn the other way round from how it starts.
    public func isSwapped(court: Int) -> Bool {
        areColorsSwapped != swappedCourts.contains(court)
    }

    public func blueSide(court: Int) -> TeamSide { isSwapped(court: court) ? .b : .a }

    /// The way a scoreboard reads before anyone has flipped it: the first team on the left
    /// and drawn blue.
    public var isDefault: Bool { !isMirrored && !areColorsSwapped && swappedCourts.isEmpty }

    /// Back to that, carried as the next revision rather than as a fresh value, so it
    /// outranks whatever flips the other device is still holding.
    public func reset(at date: Date = Date()) -> DisplayPreferences {
        DisplayPreferences(revision: revision + 1, updatedAt: date)
    }

    public func setting(mirrored: Bool, at date: Date = Date()) -> DisplayPreferences {
        DisplayPreferences(
            isMirrored: mirrored,
            areColorsSwapped: areColorsSwapped,
            swappedCourts: swappedCourts,
            revision: revision + 1,
            updatedAt: date
        )
    }

    public func setting(colorsSwapped: Bool, at date: Date = Date()) -> DisplayPreferences {
        DisplayPreferences(
            isMirrored: isMirrored,
            areColorsSwapped: colorsSwapped,
            swappedCourts: swappedCourts,
            revision: revision + 1,
            updatedAt: date
        )
    }

    /// One court turned round, or back, on its own. Absolute like the others, so a repeated
    /// delivery lands on the same answer.
    public func setting(court: Int, swapped: Bool, at date: Date = Date()) -> DisplayPreferences {
        var courts = swappedCourts.filter { $0 != court }
        if swapped { courts.append(court) }
        return DisplayPreferences(
            isMirrored: isMirrored,
            areColorsSwapped: areColorsSwapped,
            swappedCourts: courts,
            revision: revision + 1,
            updatedAt: date
        )
    }

    public func adopting(_ other: DisplayPreferences) -> DisplayPreferences {
        if other.revision != revision { return other.revision > revision ? other : self }
        // Same revision from both at once: settle it the same way on both devices rather
        // than letting them disagree.
        return other.updatedAt > updatedAt ? other : self
    }

    private static func tidy(_ courts: [Int]) -> [Int] {
        Array(Set(courts.filter { $0 >= 0 })).sorted()
    }

    private enum CodingKeys: String, CodingKey { case isMirrored, areColorsSwapped, swappedCourts, revision, updatedAt }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isMirrored = try container.decode(Bool.self, forKey: .isMirrored)
        areColorsSwapped = try container.decodeIfPresent(Bool.self, forKey: .areColorsSwapped) ?? false
        swappedCourts = Self.tidy(try container.decodeIfPresent([Int].self, forKey: .swappedCourts) ?? [])
        revision = try container.decodeIfPresent(UInt64.self, forKey: .revision) ?? 0
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    /// Courts are written only once one is swapped, so a match nobody turned round reads,
    /// and travels, exactly as it did before there were any.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(isMirrored, forKey: .isMirrored)
        try container.encode(areColorsSwapped, forKey: .areColorsSwapped)
        if !swappedCourts.isEmpty { try container.encode(swappedCourts, forKey: .swappedCourts) }
        try container.encode(revision, forKey: .revision)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}
