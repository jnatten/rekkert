import SwiftUI

/// Americano, Mexicano and the ladder: the courts, the table and every round, on the
/// floating tab bar.
struct RefreshedTournamentView: View {
    private enum Page: String {
        case courts, standings, rounds
    }

    @State private var page = Page.courts

    var body: some View {
        TabView(selection: $page) {
            Tab("Courts", systemImage: "sportscourt", value: .courts) { RefreshedCourtsView() }
            Tab("Standings", systemImage: "list.number", value: .standings) { RefreshedStandingsView() }
            Tab("Rounds", systemImage: "clock.arrow.circlepath", value: .rounds) { RefreshedRoundsView() }
        }
        .task {
            #if DEBUG
            if let page = DemoLaunch.tab.flatMap(Page.init(rawValue:)) { self.page = page }
            #endif
        }
    }
}
