import RekkertCore
import SwiftUI

enum HomeRoute: Hashable {
    case list
    /// By id rather than by value: a record whose names have been edited is a different
    /// value, and a path holding the old one would keep drawing the old names.
    case record(UUID)
    case voice
    case settings
    case appleHealth
    case workouts
    case workout(WorkoutRecord)
    case players
    case sharingRecord
    case player(PersonID)
}

struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look
    @State private var deleting: [UUID] = []

    var body: some View {
        List {
            ForEach(model.history) { record in
                NavigationLink(value: HomeRoute.record(record.id)) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.title).font(.headline)
                        HStack(spacing: 4) {
                            Image(systemName: record.state.modeSymbol)
                            Text(record.state.modeName)
                            Text("·")
                            Text(record.finishedAt, format: .dateTime.day().month().year().hour().minute())
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        summary(for: record.state)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let note = record.note {
                            Text("\(Image(systemName: "note.text")) \(note)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .onDelete { offsets in
                if look == .refreshed {
                    deleting = offsets.map { model.history[$0].id }
                } else {
                    for index in offsets { model.deleteHistory(model.history[index].id) }
                }
            }
        }
        .confirmationDialog(
            "Delete this match?",
            isPresented: Binding(get: { !deleting.isEmpty }, set: { if !$0 { deleting = [] } }),
            titleVisibility: .visible,
            presenting: deleting
        ) { ids in
            Button("Delete", role: .destructive) {
                for id in ids { model.deleteHistory(id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("It goes from History on this phone.")
        }
        .navigationTitle("History")
        .overlay {
            if model.history.isEmpty {
                ContentUnavailableView("No matches yet", systemImage: "clock", description: Text("Finished matches show up here."))
            }
        }
    }

    @ViewBuilder
    private func summary(for state: SessionState) -> some View {
        switch state {
        case .traditional:
            // The result's own score line, which counts the set in progress too — listing
            // only completed sets leaves a match stopped part-way with nothing to show.
            Text(SessionResult.make(from: state).score)
        case .tournament(let tournament):
            let standings = Leaderboard.standings(for: tournament)
            Text(standings.prefix(3).enumerated().map { "\($0.offset + 1). \($0.element.player.name) \($0.element.total)" }.joined(separator: " · "))
        case .winnerCourt(let session):
            Text("\(session.completedRounds.count) rounds · games \(session.totalGames.a)–\(session.totalGames.b)")
        case .pointCount(let session):
            Text("\(session.score.points.a)–\(session.score.points.b) · to \(session.rules.target)")
        case .friendly:
            // The result already counts the rounds and the people; no need to do it twice.
            Text(SessionResult.make(from: state).detail ?? "")
        }
    }
}
