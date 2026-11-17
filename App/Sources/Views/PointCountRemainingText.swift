import RekkertCore
import SwiftUI

/// How far a counted round has to go. Each look sets its own type and colour on it.
struct PointCountRemainingText: View {
    let session: PointCountSession

    var body: some View {
        Text(line)
    }

    private var line: String {
        let left = session.engine.pointsRemaining(session.score)
        switch session.rules.targetKind {
        case .totalPointsPlayed:
            return "\(left) of \(session.rules.target) points left to play"
        case .firstToTarget:
            return "First to \(session.rules.target) — \(left) more to win it"
        }
    }
}
