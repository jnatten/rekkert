import RekkertCore
import RekkertSync
import SwiftUI

/// The new look's page deck: the workout, the courts, settings and the standings, with each
/// court's match actions above it and its own settings below. The selection, and everything
/// that moves it on its own, stays with `WatchRootView`.
struct RefreshedWatchRoot: View {
    @Environment(AppModel.self) private var model
    @Binding var selection: Int

    var body: some View {
        if let since = model.store.state?.warmingUpSince {
            TabView(selection: $selection) {
                workoutPage
                RefreshedWatchActionsAbove(isShown: selection == 0) {
                    RefreshedWatchWarmupPage(since: since)
                }
                .tag(0)
                RefreshedWatchSettings().tag(WatchDeck.settings)
            }
            .tabViewStyle(.page)
        } else {
            playing
        }
    }

    @ViewBuilder
    private var playing: some View {
        switch model.store.state {
        case .none:
            if let result = model.store.lastResult {
                RefreshedWatchResult(state: result)
            } else {
                TabView(selection: $selection) {
                    workoutPage
                    RefreshedWatchIdlePage().tag(0)
                    RefreshedWatchPresetsPage().tag(WatchDeck.presets)
                    RefreshedWatchSettings().tag(WatchDeck.settings)
                }
                .tabViewStyle(.page)
                .task {
                    if ![0, WatchDeck.presets, WatchDeck.settings, WatchDeck.workout].contains(selection) { selection = 0 }
                    openDemoPage()
                }
            }

        case .traditional, .winnerCourt, .pointCount:
            TabView(selection: $selection) {
                workoutPage
                RefreshedWatchCourtPage(court: 0, onShowWorkout: showWorkout, isShown: selection == 0).tag(0)
                RefreshedWatchSettings().tag(WatchDeck.settings)
            }
            .tabViewStyle(.page)
            .task { openDemoPage() }

        case .friendly(let session):
            TabView(selection: $selection) {
                workoutPage
                RefreshedWatchCourtPage(round: session.currentIndex, court: 0, onShowWorkout: showWorkout, isShown: selection == 0).tag(0)
                RefreshedWatchSettings().tag(WatchDeck.settings)
            }
            .tabViewStyle(.page)
            .task { openDemoPage() }

        case .tournament(let tournament):
            if let round = tournament.currentRound {
                TabView(selection: $selection) {
                    workoutPage
                    ForEach(round.matches) { match in
                        RefreshedWatchCourtPage(
                            round: round.index,
                            court: match.courtIndex,
                            onShowWorkout: showWorkout,
                            isShown: selection == match.courtIndex
                        )
                        .tag(match.courtIndex)
                    }
                    RefreshedWatchSettings().tag(WatchDeck.settings)
                    RefreshedWatchStandingsPage(tournament: tournament).tag(WatchDeck.standings)
                }
                .tabViewStyle(.page)
                .task {
                    showMyCourt(tournament, round: round.index)
                    openDemoPage()
                }
                .onChange(of: round.index) { showMyCourt(tournament, round: round.index) }
                .onChange(of: model.store.me) { showMyCourt(tournament, round: round.index) }
            } else {
                TabView(selection: $selection) {
                    workoutPage
                    RefreshedWatchActionsAbove(isShown: selection == 0) {
                        RefreshedWatchNoRoundPage(tournament: tournament)
                    }
                    .tag(0)
                    RefreshedWatchSettings().tag(WatchDeck.settings)
                }
                .tabViewStyle(.page)
                .task {
                    if ![0, WatchDeck.settings, WatchDeck.workout].contains(selection) { selection = 0 }
                    openDemoPage()
                }
            }
        }
    }

    @ViewBuilder
    private var workoutPage: some View {
        if model.workout.isTracking {
            RefreshedWatchWorkoutPage().tag(WatchDeck.workout)
        }
    }

    private func showWorkout() { selection = WatchDeck.workout }

    private func showMyCourt(_ tournament: Tournament, round: Int) {
        guard let me = model.store.me, let court = tournament.court(of: me, round: round) else { return }
        selection = court
    }

    private func openDemoPage() {
        #if DEBUG
        switch WatchDemoLaunch.page {
        case "presets": selection = WatchDeck.presets
        case "settings", "menu", "menu-sides", "code": selection = WatchDeck.settings
        case "standings": selection = WatchDeck.standings
        case "workout": selection = WatchDeck.workout
        default: break
        }
        if WatchDemoLaunch.healthExplainer { model.workout.pretendExplaining() }
        #endif
    }
}

/// The deck's fixed tags, the same numbers `WatchRootView` keeps, so a page keeps its place
/// whatever the court count and whichever look is drawing it.
enum WatchDeck {
    static let standings = 1_000
    /// The classic look's menu sits at the same place.
    static let settings = 1_001
    static let workout = 1_002
    static let presets = 1_003
}
