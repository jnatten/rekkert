import RekkertCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var newMatch: GameMode?
    @State private var editMode: EditMode = .inactive
    @State private var editingPreset: Preset?
    @State private var renaming: Preset?
    @State private var renameText = ""
    @State private var pendingPreset: Preset?

    var body: some View {
        NavigationStack(path: Bindable(model).homePath) {
            List {
                if !model.store.presets.isEmpty {
                    Section {
                        ForEach(model.store.presets.presets) { preset in
                            Button {
                                if editMode.isEditing {
                                    editingPreset = preset
                                } else if model.store.startingOwnMatchLeavesSharing {
                                    pendingPreset = preset
                                } else {
                                    model.store.start(preset)
                                }
                            } label: {
                                Label {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(preset.name).foregroundStyle(.primary)
                                        Text(preset.configuration.summary)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                } icon: {
                                    Image(systemName: preset.configuration.symbol)
                                }
                            }
                            .contextMenu {
                                Button("Edit…", systemImage: "slider.horizontal.3") { editingPreset = preset }
                                Button("Rename…", systemImage: "pencil") {
                                    renameText = preset.name
                                    renaming = preset
                                }
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    model.store.removePreset(preset.id)
                                }
                            }
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { model.store.presets.presets[$0].id }
                            ids.forEach(model.store.removePreset)
                        }
                        .onMove { model.store.movePresets(fromOffsets: $0, toOffset: $1) }
                    } header: {
                        Text("Presets")
                    } footer: {
                        VStack(alignment: .leading, spacing: 4) {
                            SharedWithLine()
                            Text(editMode.isEditing
                                 ? "Drag to reorder. Tap one to change it."
                                 : AppModel.canPairWatch
                                 ? "Saved setups, ready on your Apple Watch in the same order. Press and hold one to edit or rename it."
                                 : "Saved setups. Press and hold one to edit or rename it.")
                        }
                    }
                }

                Section {
                    ForEach(GameMode.allCases) { mode in
                        Button {
                            newMatch = mode
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mode.title).foregroundStyle(.primary)
                                    Text(mode.subtitle).font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: mode.symbol)
                            }
                        }
                    }
                } header: {
                    Text("Start")
                } footer: {
                    SharedWithLine()
                }

                SharingSection()

                if model.workout.isAvailable {
                    Section {
                        if model.workout.isTracking {
                            Button {
                                model.workout.isPaused ? model.workout.resume() : model.workout.pause()
                            } label: {
                                Label {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(model.workout.isPaused ? "Pick it back up" : "Hold the workout")
                                            .foregroundStyle(.primary)
                                        Text(model.workout.isPaused
                                             ? "The clock is stopped and nothing is being collected"
                                             : "For a break that should not count towards it")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                } icon: {
                                    Image(systemName: model.workout.isPaused ? "play.circle" : "pause.circle")
                                }
                            }
                        }
                        Button {
                            model.workout.isTracking ? model.workout.stop() : model.workout.start()
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(workoutTitle)
                                        .foregroundStyle(.primary)
                                    Text(subtitle)
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: model.workout.isTracking ? "stop.circle" : "figure.tennis")
                            }
                        }
                        .disabled(model.workout.isStarting)
                    } header: {
                        HStack {
                            Text("Workout")
                            Spacer()
                            AppleHealthMark()
                        }
                    } footer: {
                        Text(model.workout.failure ?? "Records your heart rate and energy on your Apple Watch and saves it to Apple Health as tennis, the nearest thing Apple Health has to padel. It runs on its own: start it when you walk on, stop it when you walk off, and play as many matches in between as you like. Settings can have it start and stop with the match instead.")
                    }
                }

                if !model.history.isEmpty || model.hasWorkouts {
                    Section("History") {
                        if !model.history.isEmpty {
                            NavigationLink(value: HomeRoute.list) {
                                Label("Past matches", systemImage: "clock.arrow.circlepath")
                            }
                            NavigationLink(value: HomeRoute.players) {
                                Label("Players", systemImage: "person.2")
                            }
                        }
                        if model.hasWorkouts {
                            NavigationLink(value: HomeRoute.workouts) {
                                Label("Workouts", systemImage: "figure.tennis")
                            }
                        }
                    }
                }
            }
            .environment(\.editMode, $editMode)
            .onChange(of: model.store.presets.isEmpty) { _, isEmpty in
                if isEmpty { editMode = .inactive }
            }
            .navigationDestination(for: HomeRoute.self) { HomeRouteDestination(route: $0) }
            .navigationTitle("Rekkert")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    ConnectionBadge()
                    SharingBadge()
                }
                if !model.store.presets.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        if editMode.isEditing {
                            Button(role: .confirm) {
                                withAnimation { editMode = .inactive }
                            }
                        } else {
                            Button("Edit", systemImage: "pencil") {
                                withAnimation { editMode = .active }
                            }
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("How Rekkert works", systemImage: "questionmark.circle") {
                        model.showingHelp = true
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") { model.homePath.append(.settings) }
                }
            }
            .sheet(item: $newMatch) { mode in
                NewSessionView(mode: mode)
            }
            .stepOffConfirmation(isPresented: Binding(
                get: { pendingPreset != nil },
                set: { if !$0 { pendingPreset = nil } }
            )) {
                if let pendingPreset { model.store.start(pendingPreset) }
                pendingPreset = nil
            }
            .sheet(item: $editingPreset) { preset in
                NewSessionView(editing: preset)
            }
            .alert(
                "Rename preset",
                isPresented: Binding(
                    get: { renaming != nil },
                    set: { if !$0 { renaming = nil } }
                )
            ) {
                TextField("Name", text: $renameText)
                    .textInputAutocapitalization(.words)
                Button("Cancel", role: .cancel) {}
                Button("Save") { rename() }
            }
            .task {
                #if DEBUG
                if let raw = DemoLaunch.newSession {
                    newMatch = GameMode(rawValue: raw)
                }
                if DemoLaunch.openSettings {
                    model.homePath = [.settings]
                }
                if DemoLaunch.openAppleHealth {
                    model.homePath = [.settings, .appleHealth]
                }
                if DemoLaunch.scrollToAppleHealth {
                    model.homePath = [.settings]
                }
                if DemoLaunch.healthExplainer {
                    model.workout.pretendExplaining()
                }
                if DemoLaunch.openVoices {
                    model.announcer.isEnabled = true
                    model.homePath = [.settings, .voice]
                }
                if DemoLaunch.openWorkouts {
                    model.homePath = [.workouts]
                    if let index = DemoLaunch.openWorkoutRecord, model.workouts.indices.contains(index) {
                        model.homePath.append(.workout(model.workouts[index]))
                    }
                }
                if DemoLaunch.openPlayers {
                    model.homePath = [.players]
                    if let name = DemoLaunch.openPlayer { model.homePath.append(.player(.named(name))) }
                }
                if DemoLaunch.openHistory {
                    model.homePath = [.list]
                    if let index = DemoLaunch.openHistoryRecord, model.history.indices.contains(index) {
                        model.homePath.append(.record(model.history[index].id))
                    }
                }
                #endif
            }
        }
    }

    private func rename() {
        let name = renameText.trimmingCharacters(in: .whitespaces)
        guard let renaming, !name.isEmpty else { return }
        model.store.updatePreset(renaming.id) { $0.name = name }
    }

    private var workoutTitle: String {
        if model.workout.isTracking { return "Stop the workout" }
        return model.workout.isStarting ? "Starting a workout…" : "Start a workout"
    }

    private var subtitle: String {
        switch (model.workout.isTracking, model.workout.isPaused) {
        case (false, _): model.workout.isStarting ? "Waiting for your Apple Watch" : "On your Apple Watch"
        case (true, false): "Running on your Apple Watch"
        case (true, true): "Paused on your Apple Watch"
        }
    }
}
