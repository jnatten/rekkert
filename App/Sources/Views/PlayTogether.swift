import RekkertCore
import RekkertSync
import SwiftUI

/// What Home's "Play together" offers with no match on, decided and worded once for either look.
enum PlayTogether {
    case notSharing(keptGuestCode: SessionCode?)
    case hosting(code: SessionCode, on: String)
    case guest(hostName: String?)

    init(_ model: AppModel) {
        if model.store.role == .guest {
            self = .guest(hostName: model.store.hostName)
        } else if let code = model.sharing.code {
            self = .hosting(code: code, on: "\(model.store.participantStates().count) of \(model.store.guestLimit) on")
        } else {
            self = .notSharing(keptGuestCode: model.sharing.keptGuestCode)
        }
    }

    struct Line {
        let title: String
        let subtitle: String
        let symbol: String
    }

    static let footer = "Everyone at the court sees the same scoreboard and can score it. Sharing lasts until it's stopped, or until 30 minutes go by with no match on."

    static let share = Line(
        title: "Share",
        subtitle: "Others at the court follow and score your matches until you stop",
        symbol: "person.2.wave.2"
    )

    static let join = Line(
        title: "Join a match",
        subtitle: "Scan or type the host's code",
        symbol: "qrcode.viewfinder"
    )

    static func joinAgain(_ code: SessionCode) -> Line {
        Line(title: "Join again", subtitle: "Back on \(code.readOut), no code to type", symbol: "arrow.right.circle")
    }

    static func joinAgainLabel(_ code: SessionCode) -> String {
        "Join again on \(code.digitByDigit), no code to type"
    }

    static func sharing(_ code: SessionCode, on: String) -> Line {
        Line(title: "Sharing on \(code.readOut)", subtitle: "\(on) · until you stop", symbol: "person.2.wave.2")
    }

    static func sharingLabel(_ code: SessionCode, on: String) -> String {
        "Sharing on \(code.digitByDigit), \(on)"
    }

    static func onSharing(hostName: String?) -> Line {
        Line(
            title: hostName.map { "On \($0)'s sharing" } ?? "On a shared match",
            subtitle: hostName.map { "Waiting for \($0)'s next match" } ?? "Waiting for the host's next match",
            symbol: "person.2.wave.2"
        )
    }

    static let stopTitle = "Stop sharing? Everyone else stops following your matches."

    static func leaveTitle(hostName: String?) -> String {
        let whose = hostName.map { "\($0)'s sharing" } ?? "this sharing"
        return AppModel.canPairWatch ? "Leave \(whose)? Your watch leaves too." : "Leave \(whose)?"
    }
}

extension AppModel {
    /// Starts sharing with no match on, and shows the code to read out.
    func shareFromHome() {
        sharing.host()
        showingShareCode = true
    }
}

extension View {
    /// Home asks before a host stops sharing, or a guest leaves somebody else's.
    func playTogetherConfirmations(stopping: Binding<Bool>, leaving: Binding<Bool>) -> some View {
        modifier(PlayTogetherConfirmations(stopping: stopping, leaving: leaving))
    }
}

private struct PlayTogetherConfirmations: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var stopping: Bool
    @Binding var leaving: Bool

    func body(content: Content) -> some View {
        content
            .confirmationDialog(PlayTogether.stopTitle, isPresented: $stopping, titleVisibility: .visible) {
                Button("Stop sharing", role: .destructive) { model.sharing.stop() }
            }
            .confirmationDialog(
                PlayTogether.leaveTitle(hostName: model.store.hostName),
                isPresented: $leaving,
                titleVisibility: .visible
            ) {
                Button("Leave", role: .destructive) { model.sharing.stop() }
            }
    }
}
