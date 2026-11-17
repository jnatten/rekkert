import RekkertCore
import SwiftUI

/// Between rounds the phone stays propped up, so the partnership waiting to play and the
/// button that starts them are here as well as on the screen behind the cover. Nothing
/// here ends a round: a stray tap on a propped-up phone must never do that.
struct FriendlyUpNextPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.teamPalette) private var palette
    @Environment(\.refreshedPalette) private var refreshedPalette
    @Environment(\.look) private var look
    let session: FriendlySession
    let round: FriendlyRound
    let panel: Color
    let onStart: () -> Void

    init(session: FriendlySession, after round: FriendlyRound, panel: Color, onStart: @escaping () -> Void) {
        self.session = session
        self.round = round
        self.panel = panel
        self.onStart = onStart
    }

    var body: some View {
        VStack(spacing: 12) {
            if let next = session.nextDraw() {
                VStack(spacing: 3) {
                    Text("Up next")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.7))
                    HStack(spacing: 6) {
                        Text(session.names(.a, in: next)).foregroundStyle(nameColor(.a))
                        Text("vs").foregroundStyle(.white.opacity(0.7))
                        Text(session.names(.b, in: next)).foregroundStyle(nameColor(.b))
                    }
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    if !next.sitOuts.isEmpty {
                        Text("Sitting out: \(session.sitOutNames(in: next).joined(separator: ", "))")
                            .font(.system(size: 13, design: .rounded))
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(panel, in: .rect(cornerRadius: 18, style: .continuous))
            }

            if model.store.canRunRounds {
                Button {
                    model.store.nextRound()
                    onStart()
                } label: {
                    Label("Start round \(round.index + 2)", systemImage: "play.fill")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(.white, in: .capsule)
                }
            }
        }
    }

    private func nameColor(_ side: TeamSide) -> Color {
        look == .refreshed ? refreshedPalette.blackoutInk(side) : palette.color(side)
    }
}
