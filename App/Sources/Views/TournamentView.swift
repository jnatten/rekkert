import RekkertCore
import SwiftUI

struct TournamentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TabView {
            Tab("Courts", systemImage: "sportscourt") { CourtListView() }
            Tab("Standings", systemImage: "list.number") { StandingsView() }
            Tab("Rounds", systemImage: "clock.arrow.circlepath") { RoundsView() }
        }
    }

    static func tournament(_ model: AppModel) -> Tournament? {
        guard case .tournament(let value)? = model.store.state else { return nil }
        return value
    }
}

struct CourtListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var list = CourtsListModel()

    var body: some View {
        NavigationStack {
            Group {
                if let tournament = TournamentView.tournament(model) {
                    let page = list.page(tournament, model)
                    List {
                        if let round = page.round {
                            if let clock = page.countdown {
                                countdownSection(clock)
                            }
                            roundSections(tournament, round, page)
                        } else {
                            Section {
                                Text("No round has been drawn yet.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        managementSection(page)
                    }
                } else {
                    ContentUnavailableView("No tournament", systemImage: "sportscourt")
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    ConnectionBadge()
                    SharingBadge()
                    WorkoutBadge()
                    TVButton()
                }
                if sizeClass == .regular {
                    ToolbarItem(placement: .topBarTrailing) { BoardButton() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Undo", systemImage: "arrow.uturn.backward") { model.store.undoLast() }
                        .disabled(!model.store.canUndo)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Tournament options", systemImage: "ellipsis.circle") {
                        SharingMenuItems()
                        PlayingAsPicker()
                        Button("How Rekkert works", systemImage: "questionmark.circle") {
                            model.showingHelp = true
                        }
                    }
                }
            }
            .sheet(item: $list.editing) { ref in
                CourtScoreboardView(round: ref.round, court: ref.court)
            }
            .sheet(isPresented: $list.choosingSitOuts) {
                SitOutPickerView()
            }
            .sheet(isPresented: $list.showingWhosHere) {
                WhosHereView()
            }
            .tournamentDialogs(list)
        }
    }

    // MARK: - Rounds

    private func countdownSection(_ clock: RoundClock) -> some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: "timer")
                    .foregroundStyle(.secondary)
                RoundCountdownText(clock: clock)
                    .font(.title2.bold())
                if clock.isPaused {
                    Text("Paused").font(.subheadline).foregroundStyle(.secondary)
                } else if model.roundAlarm.timeIsUp {
                    Text("Time").font(.subheadline.bold()).foregroundStyle(.orange)
                }
                Spacer()
                if model.store.canRunRounds {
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
                    .buttonStyle(.borderless)
                    .font(.title2)
                }
            }
        }
    }

    @ViewBuilder
    private func roundSections(_ tournament: Tournament, _ round: Round, _ page: CourtsList) -> some View {
        Section {
            ForEach(round.matches) { match in
                CourtRow(court: CourtSummary(tournament: tournament, round: round, match: match))
                    .opacity(round.isCancelled ? 0.5 : 1)
                    .contentShape(.rect)
                    .onTapGesture { list.open(match, in: round) }
            }
        } header: {
            roundSwitcher(tournament, round)
        } footer: {
            if let note = page.roundNote {
                Text(note)
            }
        }

        if !round.sitOuts.isEmpty {
            Section {
                Text(round.sitOuts.compactMap { tournament.player($0)?.name }.joined(separator: ", "))
                    .foregroundStyle(.secondary)
                if page.canChangeSitOuts {
                    Button("Change who sits out", systemImage: "arrow.triangle.2.circlepath") {
                        list.choosingSitOuts = true
                    }
                }
            } header: {
                Text("Sitting out")
            } footer: {
                if let note = page.sitOutNote {
                    Text(note)
                }
            }
        }
    }

    private func roundSwitcher(_ tournament: Tournament, _ round: Round) -> some View {
        HStack {
            Button("Previous round", systemImage: "chevron.left") {
                list.showPrevious(of: round)
            }
            .disabled(round.index == 0)

            Spacer()
            Text("Round \(round.index + 1) of \(tournament.rounds.count)")
            Spacer()

            Button("Next round", systemImage: "chevron.right") {
                list.showNext(of: round, in: tournament)
            }
            .disabled(round.index >= tournament.latestRoundIndex)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .font(.body)
        .textCase(nil)
    }

    // MARK: - Actions

    /// Always rendered, whatever the tournament looks like — otherwise undoing the draw
    /// leaves the screen with no way out.
    private func managementSection(_ page: CourtsList) -> some View {
        Section {
            ForEach(page.actions, id: \.self) { action in
                Button(action.title, systemImage: action.systemImage, role: action.role) {
                    list.perform(action, model)
                }
                .fontWeight(action == .finishTournament ? .semibold : nil)
                .disabled(!action.isEnabled)
            }

            if let ending = page.ending {
                if ending == .leave {
                    // Somebody else's tournament: step off it rather than end it for them.
                    Button(ending.title, systemImage: ending.systemImage) {
                        model.sharing.stop()
                    }
                } else {
                    Button(ending.title, systemImage: ending.systemImage, role: .destructive) {
                        list.showingEnd = true
                    }
                }
            }
        } header: {
            if let progress = page.progress {
                Text(progress).textCase(nil)
            }
        } footer: {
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
        }
    }

    private var title: String {
        guard let tournament = TournamentView.tournament(model) else { return "Courts" }
        return tournament.name.isEmpty ? tournament.format.displayName : tournament.name
    }
}

/// Who this phone plays as in a tournament. The watch acts on it: your court buzzes, and your
/// team follows you through the draw. On somebody else's match it is who the host sees.
struct PlayingAsPicker: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let tournament = TournamentView.tournament(model) {
            Picker("I'm playing as", systemImage: "person.crop.circle", selection: me) {
                Text("Nobody").tag(PlayerID?.none)
                ForEach(tournament.players) { player in
                    Text(player.name).tag(Optional(player.id))
                }
            }
            .pickerStyle(.menu)
        }
    }

    private var me: Binding<PlayerID?> {
        Binding(get: { model.store.me }, set: { model.store.setMe($0) })
    }
}

private struct CourtRow: View {
    @Environment(\.teamPalette) private var base
    let court: CourtSummary

    private var palette: TeamPalette { base.court(court.court) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                CourtSwatch(index: court.court, size: 12)
                Text("Court \(court.court + 1)").font(.headline)
                Spacer()
                if court.status.awaitsDecider {
                    Text("Deciding point").font(.caption.weight(.semibold)).foregroundStyle(.orange)
                }
                if court.isConfirmed {
                    Image(systemName: "lock.fill").foregroundStyle(.secondary).font(.caption)
                }
            }
            ForEach(TeamSide.allCases, id: \.self) { side in
                HStack {
                    Circle().fill(palette.color(side)).frame(width: 8, height: 8)
                    names(side)
                        .lineLimit(1)
                        .accessibilityLabel(court.spokenNames(side))
                    Spacer()
                    if let sets = court.sets {
                        ladderScore(side, sets)
                    } else {
                        Text("\(court.status.line[side])")
                            .font(.title3.bold().monospacedDigit())
                            .foregroundStyle(palette.color(side))
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    /// The games of each set, the last one large, then the point in play — or, once the
    /// court is settled, which way each side is going.
    private func ladderScore(_ side: TeamSide, _ sets: [BySide<Int>]) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(sets.enumerated()), id: \.offset) { index, games in
                if index == sets.count - 1 {
                    Text("\(games[side])").font(.title3.bold()).foregroundStyle(palette.color(side))
                } else {
                    Text("\(games[side])").foregroundStyle(.secondary)
                }
            }
            if let winner = court.status.winner {
                Image(systemName: winner == side ? "arrow.up" : "arrow.down")
                    .foregroundStyle(winner == side ? palette.color(side) : .secondary)
                    .accessibilityLabel(winner == side ? "Moves up" : "Moves down")
            } else if let point = court.pointInPlay {
                Text(point[side]).font(.callout).foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
    }

    /// The pair, with the server in bold.
    private func names(_ side: TeamSide) -> Text {
        let names = court.teams[side].map { player in
            player.id == court.server ? Text(player.name).bold() : Text(player.name)
        }
        return names.dropFirst().reduce(names.first ?? Text("")) { line, name in
            Text("\(line) & \(name)")
        }
    }
}
