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
    let since: Date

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
                Spacer()
                start
            }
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
