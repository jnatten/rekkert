import RekkertCore
import SwiftUI

/// Home's "Play together" in the new look: sharing, joining and stepping off, as a card.
struct PlayTogetherCard: View {
    @Environment(AppModel.self) private var model
    let state: PlayTogether
    @State private var confirmingStop = false
    @State private var confirmingLeave = false

    var body: some View {
        VStack(spacing: 0) {
            HomeHeading("Play together")
            VStack(spacing: 0) {
                switch state {
                case .notSharing(let kept):
                    Button {
                        model.shareFromHome()
                    } label: {
                        row(PlayTogether.share)
                    }
                    HomeCardDivider()
                    Button {
                        model.showingJoin = true
                    } label: {
                        row(PlayTogether.join)
                    }
                    if let kept {
                        HomeCardDivider()
                        Button {
                            model.sharing.join(kept)
                        } label: {
                            row(PlayTogether.joinAgain(kept))
                        }
                        .accessibilityLabel(PlayTogether.joinAgainLabel(kept))
                    }
                case .hosting(let code, let on):
                    Button {
                        model.showingShareCode = true
                    } label: {
                        row(PlayTogether.sharing(code, on: on))
                    }
                    .accessibilityLabel(PlayTogether.sharingLabel(code, on: on))
                    HomeCardDivider()
                    Button(role: .destructive) {
                        confirmingStop = true
                    } label: {
                        HomeCardRow(title: "Stop sharing", symbol: "xmark.circle", role: .destructive)
                    }
                case .guest(let hostName):
                    row(PlayTogether.onSharing(hostName: hostName))
                        .accessibilityElement(children: .combine)
                    HomeCardDivider()
                    Button(role: .destructive) {
                        confirmingLeave = true
                    } label: {
                        HomeCardRow(title: "Leave", symbol: "rectangle.portrait.and.arrow.right", role: .destructive)
                    }
                }
            }
            .buttonStyle(.plain)
            .homeCard()
            HomeFooter {
                Text(PlayTogether.footer)
            }
        }
        .playTogetherConfirmations(stopping: $confirmingStop, leaving: $confirmingLeave)
    }

    private func row(_ line: PlayTogether.Line) -> HomeCardRow {
        HomeCardRow(title: line.title, subtitle: line.subtitle, symbol: line.symbol)
    }
}
