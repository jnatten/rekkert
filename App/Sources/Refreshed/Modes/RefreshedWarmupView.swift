import RekkertCore
import SwiftUI

/// The minutes before the first point: how long everybody has been warming up, and the
/// button that starts the game.
struct RefreshedWarmupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @ScaledMetric(relativeTo: .largeTitle) private var timerSize: CGFloat = 96
    @State private var showingEnd = false
    @State private var confirmingLeave = false
    @State private var pickingTeams = false
    let since: Date

    private var friendly: (session: FriendlySession, round: FriendlyRound)? {
        guard case .friendly(let session)? = model.store.state, let round = session.currentRound else { return nil }
        return (session, round)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Spacer()
                Label("Warm-up", systemImage: "figure.run")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(GlassTheme.secondary)
                Text(timerInterval: min(since, Date()) ... .distantFuture, countsDown: false)
                    .font(.system(size: timerSize, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(GlassTheme.text)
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
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                }
                start
            }
            .sheet(isPresented: $pickingTeams) { RefreshedPickTeamsSheet() }
            .padding(.horizontal, GlassTheme.margin)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassTheme.background.ignoresSafeArea())
            .navigationTitle(model.store.state?.modeName ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    ConnectionBadge()
                    SharingBadge()
                    WorkoutBadge()
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if sizeClass == .regular {
                        BoardButton()
                        TVButton()
                    }
                    if friendly?.round.isPicked == true, model.store.canUndo {
                        Button(PickText.undoPick, systemImage: "arrow.uturn.backward") { model.store.undoLast() }
                    }
                    MatchOptionsMenu(trailing: AnyView(SettingsAndHistoryItems()))
                    if model.store.canEndSession {
                        Button("End", systemImage: "flag.checkered") { showingEnd = true }
                    } else {
                        Button("Leave", systemImage: "rectangle.portrait.and.arrow.right") { confirmingLeave = true }
                    }
                }
            }
            .confirmationDialog("Call this off?", isPresented: $showingEnd, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { model.discard() }
                Button("Keep warming up", role: .cancel) {}
            }
            .confirmationDialog("Leave this match?", isPresented: $confirmingLeave, titleVisibility: .visible) {
                Button("Leave", role: .destructive) { model.sharing.stop() }
                Button("Stay", role: .cancel) {}
            } message: {
                Text("The match goes on for everybody else. This phone stops following it.")
            }
        }
    }

    private func lineup(_ session: FriendlySession, _ round: FriendlyRound) -> some View {
        VStack(spacing: 4) {
            Text(PickText.warmupLineup(round, in: session))
                .font(.headline)
                .foregroundStyle(GlassTheme.text)
            if !round.sitOuts.isEmpty {
                Text("Sitting out: \(session.sitOutNames(in: round).joined(separator: ", "))")
                    .font(.footnote)
                    .foregroundStyle(GlassTheme.secondary)
            }
            ForEach(round.unkept, id: \.self) { rule in
                Label(PairingText.unkept(rule, in: session, offered: false), systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(GlassTheme.secondary)
            }
            if model.store.pairNeedsUpdate {
                Label(PairingText.watchNeedsUpdate, systemImage: "applewatch.slash")
                    .font(.footnote)
                    .foregroundStyle(GlassTheme.secondary)
            }
        }
        .multilineTextAlignment(.center)
    }

    private var workout: some View {
        Label {
            Text(model.workout.isPaused ? "Workout paused" : "Heart rate is on your watch")
        } icon: {
            Image(systemName: model.workout.isPaused ? "pause.fill" : "heart.fill")
                .foregroundStyle(model.workout.isPaused ? GlassTheme.secondary : .pink)
                .symbolEffect(.pulse, isActive: !model.workout.isPaused)
        }
        .font(.subheadline)
        .foregroundStyle(GlassTheme.secondary)
    }

    @ViewBuilder
    private var start: some View {
        if model.store.canRunRounds {
            Button {
                model.store.endWarmup()
            } label: {
                Label("Start game", systemImage: "play.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(GlassTheme.accentFill, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        } else {
            Text("The game starts when the host starts it.")
                .font(.footnote)
                .foregroundStyle(GlassTheme.secondary)
        }
    }
}
