/// The start screen's three buttons and the one line that may sit above them, worked out from
/// what the wrist knows. The new look lays them out; what each one says and does is decided
/// here, so a small screen never has to make room for a fourth.
public struct WatchStart: Sendable, Hashable {
    public enum Share: Sendable, Hashable {
        case share
        /// Hosting, with how many are on.
        case sharing(String)
        /// Waiting on somebody else's sharing for the next match.
        case guest(hostName: String?)

        public var title: String {
            switch self {
            case .share: "Share"
            case .sharing(let count): "Sharing · \(count)"
            case .guest(let host): host.map { "On \($0)'s sharing" } ?? "On a shared match"
            }
        }
    }

    public enum Workout: Sendable, Hashable {
        case start, stop

        public var title: String { self == .start ? "Start workout" : "Stop workout" }
    }

    public enum Join: Sendable, Hashable {
        case join
        /// The phone is on a shared match the wrist is not, and can take it there.
        case getOnPhonesMatch(hostName: String?)
        case joinAgain

        public var title: String {
            switch self {
            case .join: "Join a match"
            case .getOnPhonesMatch(let host): host.map { "Get on \($0)'s match" } ?? "Get on your iPhone's match"
            case .joinAgain: "Join again"
            }
        }
    }

    public let share: Share
    /// Nil where Health is not, so the slot is left out rather than offered and refused.
    public let workout: Workout?
    public let join: Join
    /// At most one line, and only when something stops the buttons below it from working.
    public let status: String?

    public init(
        isGuest: Bool,
        hostName: String?,
        sharingCountLine: String?,
        canFollowPhone: Bool,
        phonesHostName: String?,
        canJoinAgain: Bool,
        isPhoneReachable: Bool,
        cannotReachPhoneForHosting: Bool,
        workoutAvailable: Bool,
        workoutTracking: Bool
    ) {
        if isGuest {
            share = .guest(hostName: hostName)
        } else if let sharingCountLine {
            share = .sharing(sharingCountLine)
        } else {
            share = .share
        }
        workout = workoutAvailable ? (workoutTracking ? .stop : .start) : nil
        if canFollowPhone {
            join = .getOnPhonesMatch(hostName: phonesHostName)
        } else if canJoinAgain {
            join = .joinAgain
        } else {
            join = .join
        }
        if !isPhoneReachable {
            status = "iPhone not reachable"
        } else if cannotReachPhoneForHosting, !isGuest {
            status = "Can't reach your iPhone"
        } else {
            status = nil
        }
    }
}
