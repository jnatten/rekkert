import RekkertCore
import RekkertSync
import SwiftUI

/// The corrections you reach for mid-match: who is serving, which way round the
/// scoreboard reads, which side is blue, and whether the score is read out loud.
struct MatchOptionsMenu: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var settling = false
    @State private var showingTV = false
    @State private var showingHelp = false
    @State private var showingPairing = false
    var round = 0
    var court = 0
    /// For the modes that play several rounds and have something to look back at. Here
    /// rather than in the toolbar, which is full: one more button squeezes the title down to an
    /// ellipsis on every screen that has one.
    var onShowRounds: (() -> Void)?
    /// What the new look adds at the end of the menu.
    var trailing: AnyView?

    private var snapshot: ScoreboardSnapshot? {
        model.store.state.flatMap { ScoreboardSnapshot.make(from: $0, round: round, court: court) }
    }

    var body: some View {
        @Bindable var announcer = model.announcer
        Menu {
            if let onShowRounds {
                Button("Rounds and standings", systemImage: "list.bullet.rectangle", action: onShowRounds)
            }
            // On a phone the bar has no room for the TV button, so it lives here instead.
            if sizeClass != .regular {
                Button(model.isBoardOnTV ? "The board is on a TV" : "Show on a TV", systemImage: "airplay.video") {
                    showingTV = true
                }
            }
            SharingMenuItems()
            // Only while somebody is there to hear it, which is also the only moment the
            // two logs have caught up enough for it to be the last word.
            if model.store.role == .host, model.store.canSettleScore, model.sharing.reachablePeers > 0 {
                Button("Use my score everywhere", systemImage: "checkmark.circle") {
                    settling = true
                }
            }
            if model.workout.isAvailable {
                // A button whose title flips rather than a toggle: the state belongs to the
                // watch and arrives a moment later, and a switch that springs back is worse
                // than a button that takes its time.
                if model.workout.isTracking {
                    Button(
                        model.workout.isPaused ? "Resume workout" : "Pause workout",
                        systemImage: model.workout.isPaused ? "play.circle" : "pause.circle"
                    ) {
                        model.workout.isPaused ? model.workout.resume() : model.workout.pause()
                    }
                }
                Button {
                    model.workout.isTracking ? model.workout.stop() : model.workout.start()
                } label: {
                    if model.workout.isTracking {
                        Label("Stop workout", systemImage: "stop.circle")
                    } else {
                        Label {
                            Text(model.workout.isStarting ? "Starting workout…" : "Start workout")
                            Text("Saves to Apple Health")
                        } icon: {
                            Image(systemName: "figure.tennis")
                        }
                    }
                }
                .disabled(model.workout.isStarting)
            }
            Toggle(isOn: $announcer.isEnabled) {
                Label("Call the score", systemImage: "speaker.wave.2")
            }
            if model.store.canScore {
                Button("Swap serving team", systemImage: "arrow.left.arrow.right") {
                    model.store.swapServingTeam(round: round, court: court)
                }
            }
            if model.store.canScore, snapshot?.canSwapServingPlayer == true {
                Button("Swap serving player", systemImage: "person.2.arrow.trianglehead.counterclockwise") {
                    model.store.swapServingPlayer(round: round, court: court)
                }
            }
            Button("Swap sides", systemImage: "rectangle.2.swap") {
                model.store.toggleScoreboardMirrored()
            }
            if model.store.canRunRounds, let changeEnds = model.store.state?.changeEnds {
                Picker(selection: Binding(get: { changeEnds }, set: { model.store.setChangeEnds($0) })) {
                    ForEach(ChangeEndsRule.allCases, id: \.self) { Text($0.displayName).tag($0) }
                } label: {
                    Label("Swap sides automatically", systemImage: "arrow.2.squarepath")
                }
                .pickerStyle(.menu)
            }
            if model.store.canEditPairingRules {
                Button("Pairing rules…", systemImage: "person.2.badge.gearshape") { showingPairing = true }
            }
            Button("Swap colours", systemImage: "circle.lefthalf.filled") {
                model.store.toggleTeamColors()
            }
            Button("How Rekkert works", systemImage: "questionmark.circle") {
                showingHelp = true
            }
            if let trailing {
                Divider()
                trailing
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("Match options")
        .sheet(isPresented: $showingTV) { TVGuideSheet() }
        .sheet(isPresented: $showingHelp) { HelpSheet() }
        .task {
            #if DEBUG
            if DemoLaunch.pairingRules, model.store.canEditPairingRules { showingPairing = true }
            #endif
        }
        .sheet(isPresented: $showingPairing) {
            if case .friendly(let session)? = model.store.state { PairingRulesSheet(session: session) }
        }
        .confirmationDialog(
            "Use this phone's score?",
            isPresented: $settling,
            titleVisibility: .visible
        ) {
            Button("Use my score", role: .destructive) { model.store.settleScore() }
            Button("Cancel", role: .cancel) {}
        } message: {
            // The score itself is on the screen behind this, which is a better place for it
            // than a line of text that would have to guess at which court is meant.
            Text("Every phone on this match will be set to the score shown here. Anything scored elsewhere that has not reached this phone yet will be replaced.")
        }
    }
}

/// Sharing, joining and coming back to either — the same few rows in every menu that has them.
struct SharingMenuItems: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.store.role == .host {
            if model.sharing.code != nil {
                Button("Show the code", systemImage: "person.2.wave.2") {
                    model.showingShareCode = true
                }
            } else {
                // The role outlives the app, the code does not. Back from a relaunch, the
                // match is still this phone's to share, on a code that has to be read out again.
                Button("Share again", systemImage: "person.2.wave.2") {
                    model.sharing.host()
                    model.showingShareCode = true
                }
            }
        } else if model.store.role == .guest, case .off = model.sharing.phase {
            // A guest back from a relaunch still holds the match, but no longer the link.
            Button("Rejoin the match", systemImage: "arrow.right.circle") {
                model.showingJoin = true
            }
        } else if model.store.role == .guest, model.sharing.isReconnecting {
            // The host's app was relaunched, most likely, and shares the match on a code of its own.
            Button("Enter a new code", systemImage: "arrow.right.circle") {
                model.showingJoin = true
            }
        } else if model.store.canEndSession {
            Button("Share", systemImage: "person.2.wave.2") {
                model.sharing.host()
                model.showingShareCode = true
            }
            // Whoever is inviting you did not wait for you to have nothing on. Joining
            // files this match away rather than losing it, the way it always has.
            Button("Join someone else's", systemImage: "arrow.right.circle") {
                model.showingJoin = true
            }
        }
        if model.store.role == .guest {
            GuestMenuItems()
        } else if model.store.role == .host {
            IdentityPicker()
        }
    }
}

private struct GuestMenuItems: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let note = model.store.access.guestNote {
            Text(note)
        }
        IdentityPicker()
    }
}

/// Who this phone is on the shared match: the host lists its guests by it, and the guests call
/// the host's match by it.
private struct IdentityPicker: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // A tournament asks who you are playing as already, and that answer is this one.
        if let names = model.store.state?.playerNames, !names.isEmpty, model.store.state?.isTournament == false {
            Picker("Who are you?", systemImage: "person.crop.circle", selection: identity) {
                Text("Just watching").tag(String?.none)
                ForEach(names, id: \.self) { name in
                    Text(name).tag(Optional(name))
                }
            }
            .pickerStyle(.menu)
        }
    }

    private var identity: Binding<String?> {
        Binding(get: { model.store.identity }, set: { model.store.identify(as: $0) })
    }
}

extension ShareAccess {
    var guestNote: String? {
        switch self {
        case .readOnly: "The host lets you follow the score, not keep it"
        case .score: "The host lets you keep the score, nothing else"
        case .full: nil
        }
    }
}
