import RekkertCore
import SwiftUI

/// Home in the new look: presets that start in one tap, the six modes, joining and sharing,
/// the workout, and the way into History.
struct RefreshedHomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var newMatch: GameMode?
    @State private var editingPreset: Preset?
    @State private var renaming = PresetRenaming()
    @State private var pendingPreset: Preset?
    @State private var deletingPreset: Preset?
    @State private var editingPresets = false
    @ScaledMetric(relativeTo: .body) private var presetWidth: CGFloat = 226

    var body: some View {
        NavigationStack(path: Bindable(model).homePath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if !model.store.presets.isEmpty {
                        presets
                    }
                    start
                    let playTogether = PlayTogether(model)
                    if case .notSharing = playTogether {
                        join
                    }
                    PlayTogetherCard(state: playTogether)
                    if model.workout.isAvailable {
                        HomeWorkoutCard()
                    }
                    history
                }
                .padding(.bottom, 32)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .background(GlassTheme.background.ignoresSafeArea())
            .navigationTitle("Rekkert")
            .navigationBarTitleDisplayMode(.large)
            .toolbar { toolbar }
            .navigationDestination(for: HomeRoute.self) { HomeRouteDestination(route: $0) }
            .sheet(item: $newMatch) { mode in
                NewSessionView(mode: mode)
            }
            .presetStepOffConfirmation($pendingPreset)
            .sheet(item: $editingPreset) { preset in
                NewSessionView(editing: preset)
            }
            .sheet(isPresented: $editingPresets) {
                EditPresetsSheet()
            }
            .presetRenameAlert($renaming)
            .presetDeleteConfirmation($deletingPreset)
            .task {
                #if DEBUG
                if let raw = DemoLaunch.newSession {
                    newMatch = GameMode(rawValue: raw)
                }
                model.openHomeDemos()
                if DemoLaunch.editPresets { editingPresets = true }
                #endif
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            ConnectionBadge()
            SharingBadge()
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("How Rekkert works", systemImage: "questionmark") {
                model.showingHelp = true
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Settings", systemImage: "gearshape") { model.homePath.append(.settings) }
        }
        if !model.store.presets.isEmpty {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { editingPresets = true }
                    .fontWeight(.semibold)
                    .accessibilityLabel("Edit presets")
            }
        }
    }

    private var presets: some View {
        VStack(alignment: .leading, spacing: 0) {
            HomeHeading("Presets")
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: GlassTheme.cardSpacing) {
                    ForEach(model.store.presets.presets) { preset in
                        PresetCard(
                            preset: preset,
                            onStart: { model.start(preset, orHoldIn: &pendingPreset) },
                            onEdit: { editingPreset = preset },
                            onRename: { renaming.begin(preset) },
                            onDelete: { deletingPreset = preset }
                        )
                        .containerRelativeFrame(.horizontal) { length, _ in min(presetWidth, length * 0.85) }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .contentMargins(.horizontal, GlassTheme.margin, for: .scrollContent)
            .scrollIndicators(.hidden)
            HomeFooter {
                SharedWithLine()
                Text(PresetsFooter.text(editing: false))
            }
        }
    }

    private var start: some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        let modes = GameMode.allCases
        return VStack(alignment: .leading, spacing: 0) {
            HomeHeading("Start")
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(Array(stride(from: 0, to: modes.count, by: columns)), id: \.self) { first in
                    GridRow {
                        ForEach(modes[first..<min(first + columns, modes.count)]) { mode in
                            ModeTile(mode: mode) { newMatch = mode }
                        }
                    }
                }
            }
            .padding(.horizontal, GlassTheme.margin)
            if model.sharing.code != nil {
                HomeFooter {
                    SharedWithLine()
                }
            }
        }
    }

    private var join: some View {
        Button {
            model.showingJoin = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "qrcode.viewfinder")
                    .font(.title3)
                    .foregroundStyle(GlassTheme.accentText)
                Text("Join a match")
                    .font(.headline)
                    .foregroundStyle(GlassTheme.text)
                Spacer(minLength: 8)
                if !dynamicTypeSize.isAccessibilitySize {
                    Text("Scan or enter code")
                        .font(.subheadline)
                        .foregroundStyle(GlassTheme.secondary)
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 20)
            .padding(.vertical, 12)
            .frame(minHeight: 50)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Join a match")
        .accessibilityHint("Scan or enter code")
        .glassSurface(in: Capsule())
        .padding(.horizontal, GlassTheme.margin)
        .padding(.top, 20)
    }

    @ViewBuilder
    private var history: some View {
        let hasHistory = !model.history.isEmpty
        let hasWorkouts = model.hasWorkouts
        if hasHistory || hasWorkouts {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 0))
                : AnyLayout(HStackLayout(spacing: 0))
            HomeHeading("History")
            layout {
                if hasHistory {
                    historyLink("Past matches", symbol: "clock.arrow.circlepath", route: .list)
                    historyLink("Players", symbol: "person.2", route: .players)
                }
                if hasWorkouts {
                    historyLink("Workouts", symbol: "figure.tennis", route: .workouts)
                }
            }
            .homeCard()
        }
    }

    private func historyLink(_ title: String, symbol: String, route: HomeRoute) -> some View {
        NavigationLink(value: route) {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(GlassTheme.accentText)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(GlassTheme.text)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.vertical, 6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Starting, holding and stopping the watch's workout from Home. Only where there is a watch
/// that can record one.
private struct HomeWorkoutCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let workout = model.workout
        VStack(spacing: 0) {
            HomeHeading(title: "Workout") {
                AppleHealthMark()
                    .font(.subheadline)
                    .foregroundStyle(GlassTheme.secondary)
            }
            VStack(spacing: 0) {
                if workout.isTracking {
                    Button {
                        workout.toggleHold()
                    } label: {
                        HomeCardRow(title: workout.holdTitle, subtitle: workout.holdSubtitle, symbol: workout.holdSymbol)
                    }
                    HomeCardDivider()
                }
                Button {
                    workout.startOrStop()
                } label: {
                    HomeCardRow(title: workout.homeTitle, subtitle: workout.homeSubtitle, symbol: workout.homeSymbol)
                }
                .disabled(workout.isStarting)
            }
            .buttonStyle(.plain)
            .homeCard()
            HomeFooter {
                Text(workout.homeFooter)
            }
        }
    }
}
