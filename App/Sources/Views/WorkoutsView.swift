import RekkertCore
import SwiftUI

/// The workouts the watch recorded, newest first. A list of its own rather than something
/// folded into the match history: a workout is not a match, and one can exist with no
/// matches in it at all.
struct WorkoutsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look
    @State private var deleting: [UUID] = []

    var body: some View {
        List {
            Section {
                ForEach(model.workouts) { workout in
                    NavigationLink(value: HomeRoute.workout(workout)) {
                        WorkoutRow(workout: workout, matches: model.matches(during: workout).count)
                    }
                }
                .onDelete { offsets in
                    if look == .refreshed {
                        deleting = offsets.map { model.workouts[$0].id }
                    } else {
                        for index in offsets {
                            model.deleteWorkout(model.workouts[index].id)
                        }
                    }
                }
            } footer: {
                if !model.workouts.isEmpty {
                    Text("Deleting one here removes Rekkert's copy. The workout itself stays in Apple Health.")
                }
            }
        }
        .confirmationDialog(
            "Delete this workout?",
            isPresented: Binding(get: { !deleting.isEmpty }, set: { if !$0 { deleting = [] } }),
            titleVisibility: .visible,
            presenting: deleting
        ) { ids in
            Button("Delete", role: .destructive) {
                for id in ids { model.deleteWorkout(id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Rekkert's copy goes from this phone. The workout itself stays in Apple Health.")
        }
        .navigationTitle("Workouts")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if model.workouts.isEmpty {
                ContentUnavailableView(
                    "No workouts yet",
                    systemImage: "figure.tennis",
                    description: Text("Start one from your Apple Watch and it shows up here and in Apple Health.")
                )
            }
        }
    }
}

struct WorkoutRow: View {
    let workout: WorkoutRecord
    let matches: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(workout.startedAt.formatted(.dateTime.weekday(.wide).day().month()))
                .font(.headline)

            HStack(spacing: 4) {
                Image(systemName: "figure.tennis")
                Text(workout.startedAt.formatted(date: .omitted, time: .shortened))
                Text("–")
                Text(workout.endedAt.formatted(date: .omitted, time: .shortened))
                Text("·")
                Text(WorkoutFormat.duration(workout.duration))
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if let summary = WorkoutFormat.summary(of: workout, matches: matches) {
                Text(summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
