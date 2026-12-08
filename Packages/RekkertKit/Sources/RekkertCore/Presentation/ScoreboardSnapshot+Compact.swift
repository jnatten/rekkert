import Foundation

extension ScoreboardSnapshot {
    /// The court's status cut down for a header that also holds the heart and the clock: the
    /// round as "R3", tiebreaks and sudden death as their initials. Everything else reads as
    /// `detail` does, so the two never say different things.
    public var compactDetail: String {
        Self.compact(detail)
    }

    static func compact(_ detail: String) -> String {
        detail
            .components(separatedBy: " · ")
            .map(compactPart)
            .joined(separator: " · ")
    }

    private static let shortened: [(prefix: String, short: String)] = [
        ("Round ", "R"),
        ("Super tiebreak to ", "STB "),
        ("super tiebreak to ", "STB "),
        ("Tiebreak to ", "TB "),
        ("tiebreak to ", "TB "),
    ]

    private static func compactPart(_ part: String) -> String {
        if part == "sudden death" { return "SD" }
        for (prefix, short) in shortened where part.hasPrefix(prefix) {
            let rest = part.dropFirst(prefix.count)
            if Int(rest) != nil { return short + rest }
        }
        return part
    }
}
