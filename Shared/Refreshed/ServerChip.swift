import RekkertCore
import SwiftUI

/// Who serves, and from which half when the service boxes are not drawn.
struct ServerChip: View {
    let name: String?
    let court: ServeCourt?
    var fromAcrossTheNet = false
    var showsBadge = true
    var compact = false

    var body: some View {
        if name != nil || (showsBadge && court != nil) {
            HStack(spacing: 6) {
                if let name {
                    Text(name)
                        .font(compact ? .caption2.weight(.semibold) : .subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                if showsBadge, let court {
                    ServeSideBadge(court: court, playerName: name, fromAcrossTheNet: fromAcrossTheNet, height: compact ? 9 : 12)
                }
            }
            .foregroundStyle(.white)
            .darkTintChip()
        } else {
            Color.clear
        }
    }
}
