/// A court on the wrist: what the wearer may do to it, and the one line it has for the link.
/// Each look draws it its own way; this decides it once.
public enum WatchCourt {
    /// A tournament court is one of several, and somebody else's court is not this one's to
    /// take back.
    public static func isOneOfSeveralCourts(in state: SessionState?) -> Bool {
        if case .tournament? = state { true } else { false }
    }

    /// Americano and Mexicano courts, while they can still be put right from the wrist.
    public static func canCorrect(_ snapshot: ScoreboardSnapshot, in state: SessionState?, canScore: Bool) -> Bool {
        guard canScore, case .tournament(let tournament)? = state else { return false }
        return !tournament.isLadder && !snapshot.isLocked
    }

    /// One line fits, and the match comes first: in step, nothing is said at all.
    /// `linkTrouble` is the first thing the link to somebody else's match has to say, when it is
    /// not that the wrist is on the host's phone.
    public static func notice(
        linkTrouble: String?,
        isPhoneOnAnotherMatch: Bool,
        phonesHostName: String?,
        canEndSession: Bool,
        hosting: HostingStatus?
    ) -> String? {
        if let linkTrouble { return linkTrouble }
        // A match of the wrist's own, with its phone on the shared one (FR-016).
        if isPhoneOnAnotherMatch { return phonesMatch(host: phonesHostName) }
        // The host's: how many are on, in reach or not, as everywhere else (spec 005, FR-014).
        guard canEndSession, let hosting, hosting.isSharing else { return nil }
        return "Sharing · \(hosting.countLine)"
    }

    /// The new look's warning beside the court status: the link's trouble, or the phone on
    /// another match. Never how many are on, which belongs on the settings page, so a host
    /// keeps seeing how the court stands.
    public static func linkTrouble(
        linkTrouble: String?,
        isPhoneOnAnotherMatch: Bool,
        phonesHostName: String?
    ) -> String? {
        if let linkTrouble { return linkTrouble }
        if isPhoneOnAnotherMatch { return phonesMatch(host: phonesHostName) }
        return nil
    }

    public static func phonesMatch(host: String?) -> String {
        host.map { "Your iPhone is on \($0)'s match" } ?? "Your iPhone is on a shared match"
    }
}

extension HostingStatus {
    /// "N of M" when the phone said how many it takes, "N on" from a phone that did not.
    public var countLine: String {
        limit.map { "\(participants.count) of \($0)" } ?? "\(participants.count) on"
    }
}
