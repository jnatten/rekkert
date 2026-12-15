import RekkertCore
import SwiftUI

struct WarmupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showingEnd = false
    @State private var pickingTeams = false
    let since: Date

    private var friendly: (session: FriendlySession, round: FriendlyRound)? {
        guard case .friendly(let session)? = model.store.state, let round = session.currentRound else { return nil }
        return (session, round)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()
                Label("Warm-up", systemImage: "figure.run")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(timerInterval: min(since, Date()) ... .distantFuture, countsDown: false)
                    .font(.system(size: 88, weight: .semibold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if model.workout.isTracking {
                    workout
                }
                if let friendly {
                    lineup(friendly.session, friendly.round)
                }
                Spacer()
                if model.store.canPickTeams {
                    Button {
                        pickingTeams = true
                    } label: {
                        Label(PickText.pickTeams, systemImage: "person.line.dotted.person")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }
                start
            }
            .padding()
            .sheet(isPresented: $pickingTeams) { PickTeamsSheet() }
            .navigationTitle(model.store.state?.modeName ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    ConnectionBadge()
                    SharingBadge()
                    WorkoutBadge()
                    if sizeClass == .regular { TVButton() }
                }
                if sizeClass == .regular {
                    ToolbarItem(placement: .topBarTrailing) { BoardButton() }
                }
                if friendly?.round.isPicked == true, model.store.canUndo {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(PickText.undoPick, systemImage: "arrow.uturn.backward") { model.store.undoLast() }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    MatchOptionsMenu()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    EndSessionButton { showingEnd = true }
                }
            }
            .confirmationDialog("Call this off?", isPresented: $showingEnd, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { model.discard() }
                Button("Keep warming up", role: .cancel) {}
            }
        }
    }

    private func lineup(_ session: FriendlySession, _ round: FriendlyRound) -> some View {
        VStack(spacing: 4) {
            Text(PickText.warmupLineup(round, in: session))
                .font(.headline)
            if !round.sitOuts.isEmpty {
                Text("Sitting out: \(session.sitOutNames(in: round).joined(separator: ", "))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(round.unkept, id: \.self) { rule in
                Label(PairingText.unkept(rule, in: session, offered: false), systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if model.store.pairNeedsUpdate {
                Label(PairingText.watchNeedsUpdate, systemImage: "applewatch.slash")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
    }

    private var workout: some View {
        Label {
            Text(model.workout.isPaused ? "Workout paused" : "Heart rate is on your watch")
        } icon: {
            Image(systemName: model.workout.isPaused ? "pause.fill" : "heart.fill")
                .foregroundStyle(model.workout.isPaused ? Color.secondary : .pink)
                .symbolEffect(.pulse, isActive: !model.workout.isPaused)
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var start: some View {
        if model.store.canRunRounds {
            Button {
                model.store.endWarmup()
            } label: {
                Label("Start game", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        } else {
            Text("The game starts when the host starts it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
