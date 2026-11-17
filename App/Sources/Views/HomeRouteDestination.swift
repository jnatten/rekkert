import SwiftUI

struct HomeRouteDestination: View {
    let route: HomeRoute

    var body: some View {
        switch route {
        case .list: HistoryView()
        case .record(let id): HistoryDetailView(id: id)
        case .voice: VoicePickerView()
        case .settings: SettingsView()
        case .appleHealth: AppleHealthView()
        case .workouts: WorkoutsView()
        case .workout(let workout): WorkoutDetailView(workout: workout)
        case .players: PlayersView()
        case .player(let person): PlayerStatsView(person: person)
        case .sharingRecord: SharingRecordView()
        }
    }
}

/// Settings or History over a board, with the same places to go as from Home.
struct HomeRouteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let root: HomeRoute

    var body: some View {
        NavigationStack {
            HomeRouteDestination(route: root)
                .navigationDestination(for: HomeRoute.self) { HomeRouteDestination(route: $0) }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}
