import RekkertCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var newMatch: GameMode?
    @State private var editMode: EditMode = .inactive
    @State private var editingPreset: Preset?
    @State private var renaming = PresetRenaming()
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
                                } else {
                                    model.start(preset, orHoldIn: &pendingPreset)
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
                                Button("Rename…", systemImage: "pencil") { renaming.begin(preset) }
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
                            Text(PresetsFooter.text(editing: editMode.isEditing))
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
                                model.workout.toggleHold()
                            } label: {
                                Label {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(model.workout.holdTitle)
                                            .foregroundStyle(.primary)
                                        Text(model.workout.holdSubtitle)
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                } icon: {
                                    Image(systemName: model.workout.holdSymbol)
                                }
                            }
                        }
                        Button {
                            model.workout.startOrStop()
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(model.workout.homeTitle)
                                        .foregroundStyle(.primary)
                                    Text(model.workout.homeSubtitle)
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: model.workout.homeSymbol)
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
                        Text(model.workout.homeFooter)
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
            .presetStepOffConfirmation($pendingPreset)
            .sheet(item: $editingPreset) { preset in
                NewSessionView(editing: preset)
            }
            .presetRenameAlert($renaming)
            .task {
                #if DEBUG
                if let raw = DemoLaunch.newSession {
                    newMatch = GameMode(rawValue: raw)
                }
                model.openHomeDemos()
                #endif
            }
        }
    }
}
