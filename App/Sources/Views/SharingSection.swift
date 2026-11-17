import RekkertCore
import RekkertSync
import SwiftUI

/// Home's "Play together": sharing, joining and leaving with no match on.
struct SharingSection: View {
    @Environment(AppModel.self) private var model
    @State private var confirmingStop = false
    @State private var confirmingLeave = false

    var body: some View {
        Section {
            switch PlayTogether(model) {
            case .guest(let hostName):
                guestRows(hostName)
            case .hosting(let code, let on):
                hostRows(code, on: on)
            case .notSharing(let kept):
                Button {
                    model.shareFromHome()
                } label: {
                    row(PlayTogether.share)
                }
                joinRows(kept)
            }
        } header: {
            Text("Play together")
        } footer: {
            Text(PlayTogether.footer)
        }
        .playTogetherConfirmations(stopping: $confirmingStop, leaving: $confirmingLeave)
    }

    @ViewBuilder
    private func hostRows(_ code: SessionCode, on: String) -> some View {
        Button {
            model.showingShareCode = true
        } label: {
            row(PlayTogether.sharing(code, on: on))
        }
        .accessibilityLabel(PlayTogether.sharingLabel(code, on: on))
        Button(role: .destructive) {
            confirmingStop = true
        } label: {
            Label("Stop sharing", systemImage: "xmark.circle")
        }
    }

    @ViewBuilder
    private func guestRows(_ hostName: String?) -> some View {
        let line = PlayTogether.onSharing(hostName: hostName)
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(line.title).foregroundStyle(.primary)
                Text(line.subtitle)
                    .font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: line.symbol)
        }
        .accessibilityElement(children: .combine)
        Button(role: .destructive) {
            confirmingLeave = true
        } label: {
            Label("Leave", systemImage: "rectangle.portrait.and.arrow.right")
        }
    }

    @ViewBuilder
    private func joinRows(_ kept: SessionCode?) -> some View {
        Button {
            model.showingJoin = true
        } label: {
            row("Join a match", "Scan or type the host's code", "arrow.right.circle")
        }
        if let kept {
            Button {
                model.sharing.join(kept)
            } label: {
                row(PlayTogether.joinAgain(kept))
            }
            .accessibilityLabel(PlayTogether.joinAgainLabel(kept))
        }
    }

    private func row(_ line: PlayTogether.Line) -> some View {
        row(line.title, line.subtitle, line.symbol)
    }

    private func row(_ title: String, _ subtitle: String, _ symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(.primary)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: symbol)
        }
    }
}

/// Said where a match is started, so nobody is surprised it goes to the guests on (FR-020).
struct SharedWithLine: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let code = model.sharing.code {
            let on = model.store.participantStates().count
            Label("Shared with \(on) on \(code.readOut)", systemImage: "person.2.wave.2")
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityLabel("Shared with \(on) on \(code.digitByDigit)")
        }
    }
}

private struct StepOffConfirmation: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var isPresented: Bool
    let start: () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog(
            "Start your own match? This takes you off \(model.store.hostName.map { "\($0)'s" } ?? "the host's") sharing.",
            isPresented: $isPresented,
            titleVisibility: .visible
        ) {
            Button("Start anyway", role: .destructive, action: start)
            Button("Cancel", role: .cancel) {}
        }
    }
}

extension View {
    /// FR-021: a guest asked once before starting a match of its own takes it off the host's sharing.
    func stepOffConfirmation(isPresented: Binding<Bool>, start: @escaping () -> Void) -> some View {
        modifier(StepOffConfirmation(isPresented: isPresented, start: start))
    }
}
