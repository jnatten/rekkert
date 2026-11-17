import Foundation

public enum Look: String, Codable, Sendable, Hashable, CaseIterable {
    case classic
    case refreshed

    public static let `default`: Look = .classic

    /// A look named by a later build reads as the one every build has.
    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Look(rawValue: raw) ?? .classic
    }
}
