import RekkertCore
import SwiftUI

/// One team's half of a board in the new look. The whole half is the button that scores.
struct TeamPanel: View {
    @Environment(\.refreshedPalette) private var palette
    @Environment(\.nearTeam) private var nearTeam
    let side: TeamSide
    let snapshot: ScoreboardSnapshot
    let placement: ServiceBoxes.Placement
    var showsServiceBoxes = false
    var isBlackout = false
    var takesTaps = true
    /// Off in full screen, where a hand resting on a propped-up phone must not take a point back.
    var undoesOnHold = true
    var compact = false
    /// How much of the half's height the score may take.
    var scoreHeight: CGFloat = 0.6
    let onTap: () -> Void
    let onUndo: () -> Void

    private var isServing: Bool { snapshot.serving == side }
    private var teamName: String { snapshot.teamNames[side] }
    private var score: String { snapshot.primary[side] }
    private var isEnabled: Bool { !snapshot.isLocked }

    /// In singles the team is the player, already named above.
    private var namedServer: String? {
        guard isServing, let player = snapshot.servingPlayer, player != teamName else { return nil }
        return player
    }

    private var fromAcrossTheNet: Bool {
        switch placement {
        case .top: true
        case .bottom: false
        case .left, .right: side != nearTeam
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: compact ? 16 : GlassTheme.panelRadius, style: .continuous)
    }

    var body: some View {
        control
            .accessibilityLabel(teamName)
            .accessibilityValue(spokenValue)
            .animation(.snappy, value: score)
    }

    private var spokenValue: String {
        guard isServing else { return score }
        let who = snapshot.servingPlayer.map { "\($0) serving" } ?? "serving"
        guard let court = snapshot.servingCourt else { return "\(score), \(who)" }
        return "\(score), \(who) from the \(court.displayName.lowercased()) court"
    }

    @ViewBuilder
    private var control: some View {
        if takesTaps {
            Group {
                if undoesOnHold {
                    scoreButton.onLongPressGesture(perform: onUndo)
                } else {
                    scoreButton
                }
            }
            .accessibilityHint(isEnabled ? "Double tap to add a point" : "Scoring is closed")
            .accessibilityAction(named: "Undo", onUndo)
        } else {
            face
        }
    }

    private var scoreButton: some View {
        Button(action: onTap) { face }
            .buttonStyle(.plain)
            .disabled(!isEnabled)
    }

    private var face: some View {
        GeometryReader { geometry in
            ZStack {
                background
                if showsServiceBoxes {
                    ServiceBoxesView(
                        court: isServing ? snapshot.servingCourt : nil,
                        placement: placement,
                        server: snapshot.servingPlayer
                    )
                    .padding(.horizontal, compact ? 4 : 10)
                    .padding(.bottom, compact ? 4 : 10)
                    .padding(.top, compact ? 26 : 74)
                }
                VStack(spacing: compact ? 2 : 6) {
                    header
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    ServerChip(
                        name: namedServer,
                        court: isServing ? snapshot.servingCourt : nil,
                        fromAcrossTheNet: fromAcrossTheNet,
                        showsBadge: !showsServiceBoxes,
                        compact: compact
                    )
                    .frame(height: compact ? 18 : 28)
                    .dynamicTypeSize(...DynamicTypeSize.large)
                    Spacer(minLength: 0)
                    Text(score)
                        .font(GlassTheme.scoreFont(size: scoreSize(in: geometry.size)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.3)
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                    Spacer(minLength: 0)
                }
                .padding(.vertical, compact ? 6 : 14)
                .padding(.horizontal, compact ? 6 : 12)
            }
            .contentShape(shape)
            .opacity(isEnabled ? 1 : 0.55)
        }
        .animation(.snappy, value: snapshot.serving)
        .animation(.snappy, value: snapshot.servingCourt)
    }

    @ViewBuilder
    private var background: some View {
        if isBlackout {
            shape.fill(.black)
                .overlay(shape.strokeBorder(palette.color(side), lineWidth: 3))
        } else {
            shape.fill(palette.color(side))
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            if isServing {
                Circle().fill(.white).frame(width: compact ? 5 : 8, height: compact ? 5 : 8)
                    .accessibilityHidden(true)
            }
            Text(teamName)
                .font(compact ? .caption.weight(.semibold) : .headline)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .foregroundStyle(isBlackout ? palette.blackoutInk(side) : palette.ink(side))
    }

    private func scoreSize(in size: CGSize) -> CGFloat {
        max(24, min(size.width * 0.5, size.height * scoreHeight))
    }
}
