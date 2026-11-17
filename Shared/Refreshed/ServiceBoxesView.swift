import RekkertCore
import SwiftUI

/// A team's half drawn as its two service boxes, the one the serve is struck from framed.
struct ServiceBoxesView: View {
    /// Where this team serves from; nil when it is not serving.
    let court: ServeCourt?
    let placement: ServiceBoxes.Placement
    var server: String?

    private enum Cell {
        case lit, sunk, idle
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let radius = min(min(size.width, size.height) * 0.08, 26)
            let frame = max(8, min(size.width, size.height) * 0.022)
            let lit = ServiceBoxes.lit(court: court, placement: placement)
            let stacked = placement == .left || placement == .right
            let layout = stacked ? AnyLayout(VStackLayout(spacing: frame * 0.6)) : AnyLayout(HStackLayout(spacing: frame * 0.6))
            layout {
                cell(state(lit, .first), box: .first, stacked: stacked, radius: radius, frame: frame)
                cell(state(lit, .second), box: .second, stacked: stacked, radius: radius, frame: frame)
            }
        }
        .animation(.snappy, value: court)
        .accessibilityElement()
        .accessibilityHidden(court == nil)
        .accessibilityLabel(court.map { "\(server.map { "\($0) serving" } ?? "Serving") from the \($0.displayName.lowercased()) court" } ?? "")
    }

    private func state(_ lit: ServiceBoxes.Box?, _ box: ServiceBoxes.Box) -> Cell {
        guard let lit else { return .idle }
        return lit == box ? .lit : .sunk
    }

    /// A bold frame rather than a paler fill: an edge carries across a court, and a paler
    /// ground costs the digits their contrast.
    private func cell(_ state: Cell, box: ServiceBoxes.Box, stacked: Bool, radius: CGFloat, frame: CGFloat) -> some View {
        let first = box == .first
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: first ? radius : 0,
            bottomLeadingRadius: stacked ? (first ? 0 : radius) : (first ? radius : 0),
            bottomTrailingRadius: first ? 0 : radius,
            topTrailingRadius: stacked ? (first ? radius : 0) : (first ? 0 : radius),
            style: .continuous
        )
        let fill: Color = state == .sunk ? .black.opacity(0.28) : .clear
        let edge: Color = switch state {
        case .lit: .white.opacity(0.95)
        case .sunk: .white.opacity(0.12)
        case .idle: .white.opacity(0.3)
        }
        return shape
            .fill(fill)
            .overlay(shape.strokeBorder(edge, lineWidth: state == .lit ? frame : 1.5))
    }
}
