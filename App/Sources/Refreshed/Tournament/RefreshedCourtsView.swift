import RekkertCore
import SwiftUI

/// The round on the courts: a card per court, who sits out, and what comes next.
struct RefreshedCourtsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var list = CourtsListModel()
    @State private var confirmingLeave = false

    private var tournament: Tournament? { TournamentView.tournament(model) }

    var body: some View {
        NavigationStack {
            Group {
                if let tournament {
                    courts(tournament, list.page(tournament, model))
                } else {
                    ContentUnavailableView("No tournament", systemImage: "sportscourt")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassTheme.background.ignoresSafeArea())
            .navigationTitle(model.store.state?.title ?? "Courts")
            .toolbar { toolbar }
            .sheet(item: $list.editing) { ref in
                RefreshedCourtSheet(round: ref.round, court: ref.court)
            }
            .sheet(isPresented: $list.choosingSitOuts) {
                RefreshedSitOutPicker()
            }
            .sheet(isPresented: $list.showingWhosHere) {
                RefreshedWhosHereView()
            }
            .tournamentDialogs(list)
            .confirmationDialog("Leave this tournament?", isPresented: $confirmingLeave, titleVisibility: .visible) {
                Button("Leave", role: .destructive) { model.sharing.stop() }
                Button("Stay", role: .cancel) {}
            } message: {
                Text("The tournament goes on for everybody else. This phone stops following it.")
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            ConnectionBadge()
            SharingBadge()
            WorkoutBadge()
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Undo", systemImage: "arrow.uturn.backward") { model.store.undoLast() }
                .disabled(!model.store.canUndo)
        }
        ToolbarSpacer(.fixed, placement: .topBarTrailing)
        ToolbarItemGroup(placement: .topBarTrailing) {
            if sizeClass == .regular { BoardButton() }
            TVButton()
            menu
        }
    }

    private var menu: some View {
        @Bindable var announcer = model.announcer
        return Menu {
            SharingMenuItems()
            PlayingAsPicker()
            Toggle(isOn: $announcer.isEnabled) {
                Label("Call the score", systemImage: "speaker.wave.2")
            }
            Button("Swap colours", systemImage: "circle.lefthalf.filled") {
                model.store.toggleTeamColors()
            }
            Button("How Rekkert works", systemImage: "questionmark.circle") {
                model.showingHelp = true
            }
            Divider()
            SettingsAndHistoryItems()
        } label: {
            Label("Tournament options", systemImage: "ellipsis")
        }
    }

    // MARK: - Content

    private func courts(_ tournament: Tournament, _ page: CourtsList) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GlassTheme.cardSpacing) {
                if let clock = page.countdown {
                    countdown(clock)
                }
                if let round = page.round {
                    roundHeader(tournament, round)
                    ForEach(round.matches) { match in
                        CourtCard(
                            court: CourtSummary(tournament: tournament, round: round, match: match),
                            isCancelled: round.isCancelled,
                            canScore: model.store.canScore
                        ) {
                            list.open(match, in: round)
                        }
                    }
                    if !round.sitOuts.isEmpty {
                        sitOutRow(tournament, round, page)
                    }
                    notes([round.sitOuts.isEmpty ? nil : page.sitOutNote, page.roundNote].compactMap(\.self))
                } else {
                    Text("No round has been drawn yet.")
                        .foregroundStyle(GlassTheme.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(18)
                        .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
                }
                actions(page)
            }
            .padding(.horizontal, GlassTheme.margin)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
    }

    private func roundHeader(_ tournament: Tournament, _ round: Round) -> some View {
        HStack(spacing: 12) {
            RoundSwitcher(
                index: round.index,
                count: tournament.rounds.count,
                onPrevious: { list.showPrevious(of: round) },
                onNext: { list.showNext(of: round, in: tournament) }
            )
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .layoutPriority(1)
            if let left = CourtsList.pointsToPlay(in: round, of: tournament) {
                Text("\(left) to play")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(GlassTheme.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }

    private func countdown(_ clock: RoundClock) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "timer")
                .foregroundStyle(GlassTheme.secondary)
                .accessibilityHidden(true)
            RoundCountdownText(clock: clock)
                .font(.title3.weight(.bold))
                .fontDesign(.rounded)
            if clock.isPaused {
                Text("Paused").font(.subheadline).foregroundStyle(GlassTheme.secondary)
            } else if model.roundAlarm.timeIsUp {
                Text("Time").font(.subheadline.bold()).foregroundStyle(.orange)
            }
            if model.store.canRunRounds {
                Spacer(minLength: 4)
                Group {
                    if clock.isPaused {
                        Button("Resume", systemImage: "play.fill") { model.store.resumeRound() }
                    } else {
                        Button("Pause", systemImage: "pause.fill") { model.store.pauseRound() }
                    }
                    Menu("Add time", systemImage: "plus.circle") {
                        ForEach([1, 2, 5], id: \.self) { minutes in
                            Button("\(minutes) min") { model.store.snoozeRound(minutes: minutes) }
                        }
                    }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .font(.title3.weight(.semibold))
                .foregroundStyle(GlassTheme.text)
                .frame(minWidth: GlassTheme.control, minHeight: GlassTheme.control)
                .contentShape(.rect)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, model.store.canRunRounds ? 4 : 16)
        .frame(minHeight: GlassTheme.control)
        .glassSurface(in: Capsule())
    }

    @ViewBuilder
    private func sitOutRow(_ tournament: Tournament, _ round: Round, _ page: CourtsList) -> some View {
        let names = round.sitOuts.compactMap { tournament.player($0)?.name }.joined(separator: ", ")
        let points = CourtsList.sitOutPoints(in: tournament)
        let row = HStack(spacing: 10) {
            Text("Sitting out")
                .font(.subheadline)
                .foregroundStyle(GlassTheme.secondary)
            Text(names)
                .font(.body.weight(.semibold))
                .foregroundStyle(GlassTheme.text)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            if let points {
                Text("+\(points)")
                    .font(.title3.weight(.bold))
                    .fontDesign(.rounded)
                    .monospacedDigit()
                    .foregroundStyle(GlassTheme.text)
            }
            if page.canChangeSitOuts {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(GlassTheme.secondary)
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(GlassTheme.card, in: .rect(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sitting out: \(names)")
        .accessibilityValue(points.map { "\($0) points each" } ?? "")

        if page.canChangeSitOuts {
            Button { list.choosingSitOuts = true } label: { row.contentShape(.rect) }
                .buttonStyle(.plain)
                .accessibilityHint("Change who sits out")
        } else {
            row
        }
    }

    private func notes(_ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(lines, id: \.self) { line in
                Text(line)
            }
        }
        .font(.footnote)
        .foregroundStyle(GlassTheme.secondary)
        .padding(.horizontal, 8)
    }

    // MARK: - Actions

    @ViewBuilder
    private func actions(_ page: CourtsList) -> some View {
        let primary = page.actions.first(where: \.isStepForward)
        VStack(spacing: 10) {
            if let progress = page.progress {
                Text(progress)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(GlassTheme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
            }
            ForEach(page.actions, id: \.self) { action in
                if action == primary {
                    PrimaryCapsuleButton(title: action.title, isEnabled: action.isEnabled) { list.perform(action, model) }
                } else if action == .cancelRound {
                    endingButton(action.title) { list.perform(action, model) }
                } else {
                    secondary(action)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                if let footer = page.footer {
                    Text(footer)
                }
                if let away = page.awayNote {
                    Text(away)
                }
                if page.showsWatchNeedsUpdate {
                    Label(AwayText.watchNeedsUpdate, systemImage: "applewatch.slash")
                }
            }
            .font(.footnote)
            .foregroundStyle(GlassTheme.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
        }
        .padding(.top, 4)

        if let ending = page.ending {
            endingButton(ending.title) {
                if ending == .leave { confirmingLeave = true } else { list.showingEnd = true }
            }
            .padding(.vertical, 24)
        }
    }

    /// Red text, and a question before anything is ended.
    private func endingButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(role: .destructive, action: action) {
            Text(title)
                .font(.body)
                .foregroundStyle(GlassTheme.destructive)
                .frame(maxWidth: .infinity, minHeight: GlassTheme.control)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func secondary(_ action: CourtsList.Action) -> some View {
        Button {
            list.perform(action, model)
        } label: {
            Label(action.title, systemImage: action.systemImage)
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(action.isWhistle ? GlassTheme.destructive : GlassTheme.accentText)
        .disabled(!action.isEnabled)
    }
}

private extension CourtsList.Action {
    /// What moves the evening on, drawn filled.
    var isStepForward: Bool {
        switch self {
        case .finishTournament, .finishRound, .drawLadderRound, .drawNextRound, .drawAfterClosedRound, .drawFirstRound: true
        default: false
        }
    }

    var isWhistle: Bool {
        if case .endRound = self { return true }
        return false
    }
}

/// The one filled button on a screen: the step forward.
struct PrimaryCapsuleButton: View {
    let title: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(isEnabled ? Color.white : GlassTheme.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 50)
                .padding(.horizontal, 16)
                .background(isEnabled ? GlassTheme.accentFill : GlassTheme.raised, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}
