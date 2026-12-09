import Foundation

public enum Look: String, Codable, Sendable, Hashable, CaseIterable {
    case classic
    case refreshed

    /// What a phone that has never chosen draws, and its watch with it. A phone that chose
    /// either look keeps it through every update; only one that never chose moves with this.
    public static let `default`: Look = .refreshed

    /// A look named by a later build reads as the one every build has.
    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Look(rawValue: raw) ?? .classic
    }
}
