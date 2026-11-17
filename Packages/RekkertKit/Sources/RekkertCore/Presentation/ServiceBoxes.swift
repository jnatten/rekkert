import Foundation

/// Which of a team's two service boxes the serve is struck from, seen from the screen.
///
/// Side by side, the net runs down the screen: the left team faces right, so its right hand
/// (the deuce court) is the lower box; the right team faces left, so its deuce court is the
/// upper one. Stacked, the net runs across: the far team faces the viewer, so its deuce court
/// is on the viewer's left; the near team faces away, so its deuce court is on the right.
public enum ServiceBoxes {
    public enum Placement: Sendable, Hashable {
        case left, right, top, bottom
    }

    /// Top before bottom side by side; left before right stacked.
    public enum Box: Sendable, Hashable {
        case first, second
    }

    public static func lit(court: ServeCourt?, placement: Placement) -> Box? {
        guard let court else { return nil }
        let deuceFirst = switch placement {
        case .left, .bottom: false
        case .right, .top: true
        }
        return (court == .deuce) == deuceFirst ? .first : .second
    }
}
