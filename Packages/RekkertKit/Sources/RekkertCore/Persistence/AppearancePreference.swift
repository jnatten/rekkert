import Foundation

/// Which look a phone draws, and its own watch with it. Only the phone chooses; the watch
/// adopts. Never reset by a new match, and never sent to anybody else's device.
public struct AppearancePreference: Codable, Sendable, Hashable {
    public var look: Look
    public var revision: UInt64
    public var updatedAt: Date

    public init(look: Look = .default, revision: UInt64 = 0, updatedAt: Date = .distantPast) {
        self.look = look
        self.revision = revision
        self.updatedAt = updatedAt
    }

    public var hasBeenSet: Bool { revision > 0 }

    /// A phone that never chose moves with the default; one that chose keeps its choice.
    public var effectiveLook: Look { hasBeenSet ? look : .default }

    public func choosing(_ look: Look, at date: Date = Date()) -> AppearancePreference {
        AppearancePreference(look: look, revision: revision + 1, updatedAt: date)
    }

    public func adopting(_ other: AppearancePreference) -> AppearancePreference {
        if other.revision != revision { return other.revision > revision ? other : self }
        return other.updatedAt > updatedAt ? other : self
    }

    private enum CodingKeys: String, CodingKey {
        case look, revision, updatedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        look = try container.decodeIfPresent(Look.self, forKey: .look) ?? .default
        revision = try container.decodeIfPresent(UInt64.self, forKey: .revision) ?? 0
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .distantPast
    }
}
