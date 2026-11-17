import RekkertCore
import SwiftUI

struct NewSessionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.teamPalette) private var palette
    @Environment(\.look) private var look
    let mode: GameMode
    private let editing: Preset?

    /// Starts the form filled in from a tournament that has already been played, for
    /// running the same group again. The players are copied by name only, so this is a new
    /// tournament rather than a second handle on the old one.
    init(mode: GameMode, from played: Tournament? = nil) {
        self.mode = mode
        editing = nil
        _warmup = State(initialValue: UserDefaults.standard.bool(forKey: Self.warmupKey))
        // A friendly plays a whole match every round and then redraws, so one set is the
        // sane default where a Match wants best of three.
        if mode == .friendly {
            _rules = State(initialValue: TraditionalRules(setsToWin: 1))
        }
        #if DEBUG
        if let names = DemoLaunch.newPlayers {
            let named = names.map { Player(name: $0) }
            _players = State(initialValue: named)
            var demoRules: [PairingRule] = []
            if let apart = DemoLaunch.newApart, apart >= 2, apart <= named.count {
                demoRules.append(PairingRule(kind: .apart, players: named.prefix(apart).map(\.id)))
            }
            if DemoLaunch.newTogether, named.count >= 2 {
                demoRules.append(PairingRule(kind: .together, players: named.prefix(2).map(\.id)))
            }
            _pairingRules = State(initialValue: demoRules)
        }
        #endif
        guard let played else { return }
        _players = State(initialValue: played.players.map { Player(name: $0.name) })
        _sessionName = State(initialValue: played.name)
        _config = State(initialValue: played.config)
        if let ladder = played.ladder {
            _allCourts = State(initialValue: true)
            _ladder = State(initialValue: ladder)
        }
    }

    init(editing preset: Preset) {
        mode = GameMode(preset.configuration)
        editing = preset
        _presetName = State(initialValue: preset.name)
        _warmup = State(initialValue: preset.warmsUp)
        switch preset.configuration {
        case .traditional(let rules, let teams):
            _rules = State(initialValue: rules)
            seed(teams)
        case .pointCount(let rules, let teams):
            _pointRules = State(initialValue: rules)
            seed(teams)
        case .winnerCourt(let rules, let teams):
            _winnerCourtRules = State(initialValue: rules)
            seed(teams)
        case .friendly(let name, let players, let rules, let pairing):
            _sessionName = State(initialValue: name)
            _players = State(initialValue: players)
            _rules = State(initialValue: rules)
            _pairingRules = State(initialValue: pairing ?? [])
        case .tournament(let format, let name, let players, let config):
            _sessionName = State(initialValue: name)
            _players = State(initialValue: players)
            _config = State(initialValue: config)
            if format == .winnerCourt {
                _allCourts = State(initialValue: true)
                _ladder = State(initialValue: config.ladder ?? LadderRules())
            }
        }
    }

    private mutating func seed(_ teams: BySide<TeamInfo>) {
        func slots(_ players: [String]) -> [String] {
            players + Array(repeating: "", count: max(0, 2 - players.count))
        }
        _singles = State(initialValue: teams.a.isSingles || teams.b.isSingles)
        _teamA = State(initialValue: teams.a.isSingles ? TeamInfo.home.name : teams.a.name)
        _teamB = State(initialValue: teams.b.isSingles ? TeamInfo.away.name : teams.b.name)
        _playersA = State(initialValue: slots(teams.a.players))
        _playersB = State(initialValue: slots(teams.b.players))
    }

    @State private var confirmingStepOff = false
    @State private var rules = TraditionalRules()
    @State private var singles = false
    @State private var teamA = "Us"
    @State private var teamB = "Them"
    @State private var playersA = ["", ""]
    @State private var playersB = ["", ""]

    @State private var sessionName = ""
    @State private var winnerCourtRules = WinnerCourtRules()
    @State private var allCourts = false
    @State private var ladder = LadderRules()
    @State private var pointRules = PointCountRules()
    @State private var presetName = ""
    @State private var config = TournamentConfig()
    @State private var plannedRounds = 7
    @State private var players: [Player] = (0 ..< 4).map { _ in Player(name: "") }
    @State private var friendlyID = FriendlyID()
    @State private var pairingRules: [PairingRule] = []
    @State private var editingRule: PairingRuleEdit?
    @State private var warmup = false
    @State private var forgetting: String?
    @FocusState private var focused: Field?

    private static let warmupKey = "newSessionWarmup"

    private enum Field: Hashable {
        case presetName
        case sessionName
        case player(PlayerID)
        case teamName(TeamSide)
        case teamPlayer(TeamSide, Int)
    }

    var body: some View {
        NavigationStack {
            Form {
                if editing == nil, model.sharing.code != nil {
                    Section { SharedWithLine() }
                }
                if editing != nil { presetSection }
                switch mode {
                case .traditional: traditionalSections
                case .pointCount: pointCountSections
                case .winnerCourt: winnerCourtSections
                case .friendly: friendlySections
                case .americano, .mexicano: tournamentSections
                }
                warmupSection
                if editing == nil { presetSection }
            }
            .navigationTitle(mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .pairingRuleSheet($editingRule, rules: $pairingRules, players: namedPlayers)
            .onChange(of: namedPlayers.map(\.id)) { _, ids in
                pairingRules = pairingRules.pruned(to: ids)
            }
            .stepOffConfirmation(isPresented: $confirmingStepOff) { start() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if editing == nil {
                        Button("Start") {
                            if model.store.startingOwnMatchLeavesSharing { confirmingStepOff = true } else { start() }
                        }
                        .disabled(!canStart)
                    } else {
                        Button("Save", action: save).disabled(!canStart || trimmedPresetName.isEmpty)
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    suggestionBar
                }
            }
        }
    }

    // MARK: - Traditional

    @ViewBuilder
    private var traditionalSections: some View {
        sportSection

        teamsSection

        scoringSection
        formatSection
    }

    // MARK: - Match rules, shared with Friendly

    @ViewBuilder
    private var sportSection: some View {
        Section("Sport") {
            Picker("Sport", selection: $rules.sport) {
                ForEach(Sport.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    @ViewBuilder
    private var scoringSection: some View {
        Section("Scoring") {
            Picker("At 40–40", selection: $rules.deuceRule) {
                ForEach(DeuceRule.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Text(deuceExplanation)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var formatSection: some View {
        Section {
            formatRows($rules)
            Picker("Swap sides", selection: $rules.changeEnds) {
                ForEach(ChangeEndsRule.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
        } header: {
            Text("Format")
        } footer: {
            // Only once somebody has asked for it: a line explaining a board that never
            // moves is noise under every match anybody sets up.
            if let changeEndsExplanation {
                Text(changeEndsExplanation)
            }
        }
    }

    private var changeEndsExplanation: String? {
        switch rules.changeEnds {
        case .off:
            nil
        case .oddGames:
            "Swap after the first game and every odd game after it, and every six points in a tiebreak. The board turns over with you."
        case .everySet:
            rules.setsToWin == 1
                ? "Swap at the end of every set — which a match of a single set never reaches."
                : "Swap at the end of every set. The board turns over with you."
        }
    }

    private func teamRows(name: Binding<String>, players: Binding<[String]>, side: TeamSide) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Circle().fill(palette.color(side)).frame(width: 10, height: 10)
                TextField("Team name", text: name)
                    .font(.headline)
                    .focused($focused, equals: .teamName(side))
                    .submitLabel(.next)
                    .onSubmit { focused = .teamPlayer(side, 0) }
            }
            ForEach(0 ..< 2, id: \.self) { index in
                TextField("Player \(index + 1)", text: players[index])
                    .focused($focused, equals: .teamPlayer(side, index))
                    .submitLabel(side == .b && index == 1 ? .done : .next)
                    .onSubmit { advanceFromTeamPlayer(side, index) }
            }
        }
        .textInputAutocapitalization(.words)
    }

    private func singlesRow(player: Binding<[String]>, side: TeamSide) -> some View {
        HStack {
            Circle().fill(palette.color(side)).frame(width: 10, height: 10)
            TextField("Player \(side == .a ? 1 : 2)", text: player[0])
                .focused($focused, equals: .teamPlayer(side, 0))
                .submitLabel(side == .b ? .done : .next)
                .onSubmit { advanceFromTeamPlayer(side, 0) }
        }
        .textInputAutocapitalization(.words)
    }

    private var teamsSection: some View {
        Section {
            Picker("Format", selection: $singles) {
                Text("Doubles").tag(false)
                Text("Singles").tag(true)
            }
            .pickerStyle(.segmented)
            if singles {
                singlesRow(player: $playersA, side: .a)
                singlesRow(player: $playersB, side: .b)
            } else {
                teamRows(name: $teamA, players: $playersA, side: .a)
                teamRows(name: $teamB, players: $playersB, side: .b)
            }
        } header: {
            Text(singles ? "Players" : "Teams")
        } footer: {
            Text(singles ? "Player 1 serves first." : "Player 1 serves first for their side.")
        }
    }

    private func advanceFromTeamPlayer(_ side: TeamSide, _ index: Int) {
        if singles {
            focused = side == .a ? .teamPlayer(.b, 0) : nil
        } else if index == 0 {
            focused = .teamPlayer(side, 1)
        } else if side == .a {
            focused = .teamName(.b)
        } else {
            focused = nil
        }
    }

    @ViewBuilder
    private func formatRows(_ rules: Binding<TraditionalRules>) -> some View {
        let value = rules.wrappedValue
        Stepper("Sets to win: \(value.setsToWin)", value: rules.setsToWin, in: 1 ... 5)
        Stepper("Games per set: \(value.gamesPerSet)", value: rules.gamesPerSet, in: 1 ... 9)
        Toggle("Tiebreak at \(value.gamesPerSet)–\(value.gamesPerSet)", isOn: tiebreakBinding(rules))
        Toggle("Super tiebreak in deciding set", isOn: superTiebreakBinding(rules))
            .disabled(value.setsToWin < 2)
    }

    private func tiebreakBinding(_ rules: Binding<TraditionalRules>) -> Binding<Bool> {
        Binding(
            get: { rules.wrappedValue.tiebreakAtGames != nil },
            set: { rules.wrappedValue.tiebreakAtGames = $0 ? rules.wrappedValue.gamesPerSet : nil }
        )
    }

    private func superTiebreakBinding(_ rules: Binding<TraditionalRules>) -> Binding<Bool> {
        Binding(
            get: { if case .superTiebreak = rules.wrappedValue.decidingSet { true } else { false } },
            set: { rules.wrappedValue.decidingSet = $0 ? .standardSuperTiebreak : .normal }
        )
    }

    private var deuceExplanation: String { deuceExplanation(rules.deuceRule) }

    private func deuceExplanation(_ rule: DeuceRule) -> String {
        switch rule {
        case .advantage: "Deuces repeat until a team wins two points in a row."
        case .goldenPoint: "The first 40–40 is a single deciding point. The receiving team picks the side."
        case .starPoint: "Two deuces are played out; the third 40–40 is a deciding point."
        }
    }

    // MARK: - Points

    @ViewBuilder
    private var pointCountSections: some View {
        teamsSection

        Section {
            Picker("Play to", selection: $pointRules.target) {
                ForEach(PointCountRules.commonTargets, id: \.self) { Text("\($0)").tag($0) }
                if !PointCountRules.commonTargets.contains(pointRules.target) {
                    Text("\(pointRules.target)").tag(pointRules.target)
                }
            }
            Stepper("Target: \(pointRules.target)", value: $pointRules.target, in: 2 ... 99)
            Picker("Ends when", selection: $pointRules.targetKind) {
                ForEach(TargetKind.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Stepper("Serves each: \(pointRules.servesPerTeam)", value: $pointRules.servesPerTeam, in: 1 ... 5)
        } header: {
            Text("Points")
        } footer: {
            Text("\(pointExplanation) \(servesExplanation(pointRules))")
        }
    }

    private var pointExplanation: String {
        switch pointRules.targetKind {
        case .totalPointsPlayed:
            "Both scores add up to \(pointRules.target), so the round always lasts exactly that many points."
        case .firstToTarget:
            "The round ends as soon as one team reaches \(pointRules.target)."
        }
    }

    private func servesExplanation(_ rules: PointCountRules) -> String {
        rules.servesPerTeam == 1
            ? "Service changes hands every point."
            : "Each player serves \(rules.servesPerTeam) points in a row before it passes to the other side."
    }

    private var warmupSection: some View {
        Section {
            Toggle("Warm-up", isOn: $warmup)
        } footer: {
            Text("Opens on a timer with no score, until you start the game.")
        }
    }

    // MARK: - Presets

    @ViewBuilder
    private var presetSection: some View {
        Section {
            TextField("Preset name", text: $presetName)
                .textInputAutocapitalization(.words)
                .focused($focused, equals: .presetName)
                .submitLabel(.done)
                .onSubmit { focused = nil }
        } header: {
            Text(editing == nil ? "Save as preset" : "Name")
        } footer: {
            if editing != nil {
                if AppModel.canPairWatch { Text("Changes reach your Apple Watch too.") }
            } else if !AppModel.canPairWatch {
                Text(trimmedPresetName.isEmpty ? "Name this setup to save it." : "“\(presetName)” will be saved.")
            } else {
                Text(trimmedPresetName.isEmpty
                     ? "Name this setup to save it. Saved presets can be started from your Apple Watch without reaching for the phone."
                     : "“\(presetName)” will be saved and can be started from either device.")
            }
        }
    }

    private var trimmedPresetName: String {
        presetName.trimmingCharacters(in: .whitespaces)
    }

    private var configuration: PresetConfiguration {
        switch mode {
        case .traditional:
            .traditional(rules: rules, teams: teams)
        case .pointCount:
            .pointCount(rules: pointRules, teams: teams)
        case .winnerCourt where allCourts:
            .tournament(format: .winnerCourt, name: sessionName, players: namedPlayers, config: ladderConfig)
        case .winnerCourt:
            .winnerCourt(rules: winnerCourtRules, teams: teams)
        case .friendly:
            .friendly(
                name: sessionName, players: namedPlayers, rules: rules,
                pairing: pairingRules.isEmpty ? nil : pairingRules.pruned(to: namedPlayers.map(\.id))
            )
        case .americano, .mexicano:
            .tournament(
                format: format,
                name: sessionName,
                players: namedPlayers,
                config: config
            )
        }
    }

    private func savePresetIfNamed() {
        let name = trimmedPresetName
        guard !name.isEmpty else { return }
        model.store.savePreset(Preset(name: name, configuration: configuration, warmsUp: warmup))
    }

    private func save() {
        guard let editing else { return }
        let name = trimmedPresetName
        let configuration = configuration
        let warmup = warmup
        model.store.updatePreset(editing.id) {
            $0.name = name
            $0.configuration = configuration
            $0.warmsUp = warmup
        }
        dismiss()
    }

    // MARK: - Winner court

    @ViewBuilder
    private var winnerCourtSections: some View {
        Section {
            Picker("Courts", selection: $allCourts) {
                Text("Our court").tag(false)
                Text("All courts").tag(true)
            }
            .pickerStyle(.segmented)
        } footer: {
            Text(allCourts
                 ? "Runs every court: winners move up, losers move down, and the table is kept."
                 : "Keeps just your side of the net, round after round.")
        }

        if allCourts {
            ladderSections
        } else {
            ourCourtSections
        }
    }

    @ViewBuilder
    private var ourCourtSections: some View {
        Section("Sport") {
            Picker("Sport", selection: $winnerCourtRules.sport) {
                ForEach(Sport.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)
        }

        teamsSection

        Section {
            Picker("At 40–40", selection: $winnerCourtRules.deuceRule) {
                ForEach(DeuceRule.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Text(deuceExplanation(winnerCourtRules.deuceRule))
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text("Scoring")
        } footer: {
            Text("Games run on and on; there is no set to win. Blow the whistle to end a round and the games so far are banked, then a new round starts at nil-nil.")
        }
    }

    @ViewBuilder
    private var ladderSections: some View {
        playersSection(footer: ladderFooter, inPairs: ladder.partners == .fixed)

        Section {
            TextField("Name", text: $sessionName)
                .focused($focused, equals: .sessionName)
                .submitLabel(.next)
                .onSubmit { focused = players.first.map { .player($0.id) } }
            Stepper("Courts: \(config.courtCount)", value: $config.courtCount, in: 1 ... 8)
            Picker("Partners", selection: $ladder.partners) {
                ForEach(LadderPartners.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Picker("First round", selection: $ladder.start) {
                ForEach(LadderStart.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
        } header: {
            Text("Winner court")
        } footer: {
            Text(ladder.partners == .fixed
                 ? "Pairs are taken from the list two at a time and stay together. Court 1 is the top court."
                 : "After every round the two pairs on a court are split, so partners who just won together face each other. Court 1 is the top court.")
        }

        Section("Sport") {
            Picker("Sport", selection: $ladder.rules.sport) {
                ForEach(Sport.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)
        }

        Section {
            Picker("Rounds", selection: timedBinding) {
                Text("Timed").tag(true)
                Text("A match").tag(false)
            }
            .pickerStyle(.segmented)
            if let minutes = ladder.roundMinutes {
                Stepper("Round length: \(minutes) min", value: minutesBinding, in: 1 ... 60)
            } else {
                formatRows($ladder.rules)
            }
            Picker("At 40–40", selection: $ladder.rules.deuceRule) {
                ForEach(DeuceRule.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Text(deuceExplanation(ladder.rules.deuceRule))
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text("Scoring")
        } footer: {
            Text(ladder.isTimed
                 ? "Games run until the round is ended. The game cut off goes to whoever leads it, and a court still level plays one deciding point."
                 : "Every court plays a match, and the next round is drawn once all of them are won.")
        }
    }

    private var timedBinding: Binding<Bool> {
        Binding(
            get: { ladder.isTimed },
            set: { ladder.roundMinutes = $0 ? LadderRules.defaultRoundMinutes : nil }
        )
    }

    private var minutesBinding: Binding<Int> {
        Binding(
            get: { ladder.roundMinutes ?? LadderRules.defaultRoundMinutes },
            set: { ladder.roundMinutes = $0 }
        )
    }

    private var ladderConfig: TournamentConfig {
        var ladderConfig = config
        ladderConfig.ladder = ladder
        return ladderConfig
    }

    private var ladderFooter: String {
        let count = namedPlayers.count
        guard count >= 4 else { return "At least 4 players are needed." }
        if ladder.partners == .fixed, !count.isMultiple(of: 2) {
            return "Fixed pairs need an even number of players."
        }
        let benched = count - min(config.courtCount, count / 4) * 4
        guard benched > 0 else { return "Everyone plays every round." }
        let who = ladder.partners == .fixed
            ? "\(benched / 2) pair\(benched == 2 ? "" : "s") sit out"
            : "\(benched) player\(benched == 1 ? "" : "s") sit out"
        return "\(who) each round, rotating fairly, and come back in on the bottom court."
    }

    // MARK: - Friendly

    @ViewBuilder
    private var friendlySections: some View {
        Section("Friendly") {
            TextField("Name", text: $sessionName)
                .focused($focused, equals: .sessionName)
                .submitLabel(.next)
                .onSubmit { focused = players.first.map { .player($0.id) } }
        }

        playersSection(footer: friendlyFooter)

        PairingRulesSection(
            rules: $pairingRules, editing: $editingRule, players: namedPlayers,
            forecast: FriendlySession(
                id: friendlyID, name: sessionName, rules: rules, players: namedPlayers,
                pairingRules: pairingRules.pruned(to: namedPlayers.map(\.id))
            ).forecast()
        )

        sportSection
        scoringSection
        formatSection
    }

    private var friendlyFooter: String {
        let count = namedPlayers.count
        guard count >= 2 else {
            return "At least 2 players are needed. Two or three play singles; four or more play doubles."
        }
        let kind = count >= 4 ? "Doubles" : "Singles"
        let sitting = count - (count >= 4 ? 4 : 2)
        return sitting == 0
            ? "\(kind), and everyone plays every round."
            : "\(kind), so \(sitting) sit\(sitting == 1 ? "s" : "") out each round — whoever has sat out least plays next."
    }

    // MARK: - Player entry, shared with Tournament

    @ViewBuilder
    private func playersSection(footer: String, inPairs: Bool = false) -> some View {
        Section {
            ForEach($players) { $player in
                HStack {
                    TextField("Player name", text: $player.name)
                        .textInputAutocapitalization(.words)
                        .focused($focused, equals: .player(player.id))
                        .submitLabel(.next)
                        .onSubmit { advanceFromPlayer(player.id) }
                    if inPairs, let index = namedPlayers.firstIndex(where: { $0.id == player.id }) {
                        Text("Pair \(index / 2 + 1)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { players.remove(atOffsets: $0) }

            Button("Add player", systemImage: "plus") { addPlayer() }
        } header: {
            Text("Players (\(namedPlayers.count))")
        } footer: {
            Text(footer)
        }

        if !quickAdd.isEmpty {
            Section {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(quickAdd) { known in
                            // A menu with a primary action rather than a button with a
                            // context menu: tap still adds, press and hold still offers to
                            // forget, but the menu belongs to this chip rather than to the
                            // row. The whole scroller is one row, and a row resolves a
                            // long press to the first context menu anywhere inside it — so
                            // every chip offered to forget whoever came first.
                            Menu {
                                Button("Forget \(known.name)", systemImage: "trash", role: .destructive) {
                                    if look == .refreshed { forgetting = known.name } else { model.forgetPlayer(known.name) }
                                }
                            } label: {
                                Text(known.name)
                            } primaryAction: {
                                add(known.name)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                .confirmationDialog(
                    forgetting.map { "Forget \($0)?" } ?? "",
                    isPresented: Binding(get: { forgetting != nil }, set: { if !$0 { forgetting = nil } }),
                    titleVisibility: .visible,
                    presenting: forgetting
                ) { name in
                    Button("Forget", role: .destructive) { model.forgetPlayer(name) }
                    Button("Cancel", role: .cancel) {}
                } message: { _ in
                    Text("They come off Played before. Their matches stay in History.")
                }
            } header: {
                Text("Played before")
            } footer: {
                Text("Tap to add. Press and hold to forget someone.")
            }
        }
    }

    // MARK: - Tournament

    @ViewBuilder
    private var tournamentSections: some View {
        playersSection(footer: playerFooter)

        Section("Tournament") {
            TextField("Name", text: $sessionName)
                .focused($focused, equals: .sessionName)
                .submitLabel(.next)
                .onSubmit { focused = players.first.map { .player($0.id) } }
            Stepper("Courts: \(config.courtCount)", value: $config.courtCount, in: 1 ... 8)
        }

        Section {
            Picker("Length", selection: lengthBinding) {
                Text("Open").tag(0)
                if mode == .americano { Text("Full rotation").tag(1) }
                Text("Set rounds").tag(2)
            }
            if case .rounds(let count)? = config.length {
                Stepper("Rounds: \(count)", value: plannedRoundsBinding, in: 1 ... 30)
            }
        } footer: {
            Text(lengthExplanation)
        }

        Section {
            Picker("Play to", selection: $config.pointRules.target) {
                ForEach(PointCountRules.commonTargets, id: \.self) { Text("\($0)").tag($0) }
                if !PointCountRules.commonTargets.contains(config.pointRules.target) {
                    Text("\(config.pointRules.target)").tag(config.pointRules.target)
                }
            }
            Stepper("Target: \(config.pointRules.target)", value: $config.pointRules.target, in: 4 ... 99)
            Picker("Ends when", selection: $config.pointRules.targetKind) {
                ForEach(TargetKind.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Stepper(
                "Serves each: \(config.pointRules.servesPerTeam)",
                value: $config.pointRules.servesPerTeam, in: 1 ... 5
            )
        } header: {
            Text("Points")
        } footer: {
            Text("\(targetExplanation) \(servesExplanation(config.pointRules))")
        }

        Section("Sit-outs") {
            Picker("Compensation", selection: compensationBinding) {
                Text("None").tag(0)
                Text("Half the target (\(config.pointRules.target / 2))").tag(1)
                Text("Full target (\(config.pointRules.target))").tag(2)
            }
            Text("Players benched for a round still score this many points.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        if mode == .mexicano {
            Section("Pairing") {
                Picker("Each court", selection: $config.mexicanoPairing) {
                    ForEach(MexicanoPairing.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
            }
        }
    }

    // MARK: - Player entry

    /// Enter moves to the next name, adding a row when there is not one yet, so a group
    /// can be typed in without reaching for the screen between names.
    private func advanceFromPlayer(_ id: PlayerID) {
        guard let index = players.firstIndex(where: { $0.id == id }) else { return }
        if index + 1 < players.count {
            focused = .player(players[index + 1].id)
        } else {
            addPlayer()
        }
    }

    private func addPlayer() {
        let player = Player(name: "")
        players.append(player)
        focused = .player(player.id)
    }

    /// Familiar names not already in this tournament.
    private var quickAdd: [KnownPlayer] {
        model.roster.suggestions(excluding: players.map(\.name), limit: 12)
    }

    private func add(_ name: String) {
        if let slot = players.firstIndex(where: { $0.name.trimmingCharacters(in: .whitespaces).isEmpty }) {
            players[slot].name = name
        } else {
            players.append(Player(name: name))
        }
    }

    /// Suggestions for whichever name field is being typed into, shown above the keyboard.
    @ViewBuilder
    private var suggestionBar: some View {
        let matches = suggestions
        if matches.isEmpty {
            Spacer()
            Button("Done") { focused = nil }
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(matches) { known in
                        Button(known.name) { fill(known.name) }
                            .buttonStyle(.bordered)
                    }
                }
            }
            .scrollIndicators(.hidden)
            Button("Done") { focused = nil }
        }
    }

    private var suggestions: [KnownPlayer] {
        guard let focused else { return [] }
        switch focused {
        case .sessionName, .teamName, .presetName:
            return []
        case .player(let id):
            guard let player = players.first(where: { $0.id == id }) else { return [] }
            return model.roster.suggestions(matching: player.name, excluding: players.map(\.name), limit: 8)
        case .teamPlayer(let side, let index):
            let entered = singles ? [playersA[0], playersB[0]] : playersA + playersB
            let typed = (side == .a ? playersA : playersB)[index]
            return model.roster.suggestions(matching: typed, excluding: entered.filter { $0 != typed }, limit: 8)
        }
    }

    /// Puts a chosen name into the field being typed into, then moves on.
    private func fill(_ name: String) {
        guard let focused else { return }
        switch focused {
        case .sessionName, .teamName, .presetName:
            break
        case .player(let id):
            guard let index = players.firstIndex(where: { $0.id == id }) else { return }
            players[index].name = name
            advanceFromPlayer(id)
        case .teamPlayer(let side, let index):
            if side == .a { playersA[index] = name } else { playersB[index] = name }
            advanceFromTeamPlayer(side, index)
        }
    }

    private var compensationBinding: Binding<Int> {
        Binding(
            get: {
                switch config.sitOutCompensation {
                case .none: 0
                case .half: 1
                case .full: 2
                case .fixed: 3
                }
            },
            set: {
                config.sitOutCompensation = switch $0 {
                case 0: .none
                case 2: .full
                default: .half
                }
            }
        )
    }

    private var format: TournamentFormat { mode == .mexicano ? .mexicano : .americano }

    private var lengthBinding: Binding<Int> {
        Binding(
            get: {
                switch config.length(for: format) {
                case nil: 0
                case .fullRotation?: 1
                case .rounds?: 2
                }
            },
            set: {
                if case .rounds(let count)? = config.length { plannedRounds = count }
                config.length = switch $0 {
                case 1: .fullRotation
                case 2: .rounds(plannedRounds)
                default: nil
                }
            }
        )
    }

    private var plannedRoundsBinding: Binding<Int> {
        Binding(
            get: {
                if case .rounds(let count)? = config.length { count } else { plannedRounds }
            },
            set: { config.length = .rounds($0) }
        )
    }

    private var lengthExplanation: String {
        switch config.length(for: format) {
        case nil:
            return "Rounds go on until you finish the tournament."
        case .rounds(let count)?:
            return "After round \(count) you're asked whether to finish, and can always play on."
        case .fullRotation?:
            let courts = config.courtCount == 1 ? "1 court" : "\(config.courtCount) courts"
            let fewest = TournamentPlan.fewestRounds(players: namedPlayers.count, courts: config.courtCount)
                .map { " At least \($0) rounds with \(namedPlayers.count) players on \(courts), more if some sit out." } ?? ""
            return "Ends once everyone has partnered everyone.\(fewest) You're asked whether to finish, and can always play on."
        }
    }

    private var targetExplanation: String {
        switch config.pointRules.targetKind {
        case .totalPointsPlayed:
            "Both scores add up to \(config.pointRules.target), so every court finishes at the same time."
        case .firstToTarget:
            "The round ends as soon as one team reaches \(config.pointRules.target)."
        }
    }

    private var teams: BySide<TeamInfo> {
        if singles {
            return BySide(a: solo(playersA[0], else: teamA), b: solo(playersB[0], else: teamB))
        }
        return BySide(
            a: TeamInfo(name: teamA, players: lineUp(playersA)),
            b: TeamInfo(name: teamB, players: lineUp(playersB))
        )
    }

    /// A singles side is called by its player, and left blank it keeps the side's own name.
    private func solo(_ entered: String, else teamName: String) -> TeamInfo {
        let name = entered.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? TeamInfo(name: teamName) : .singles(name)
    }

    /// Kept where they were typed: the rotation picks the server out of this list by position,
    /// so Player 1 serves first for their side whether or not Player 2 is named. Only blanks
    /// after the last name go — the rule a rename follows too.
    private func lineUp(_ entered: [String]) -> [String] {
        var names = entered.map { $0.trimmingCharacters(in: .whitespaces) }
        while names.last?.isEmpty == true { names.removeLast() }
        return names
    }

    private var namedPlayers: [Player] {
        players.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    private var playerFooter: String {
        let count = namedPlayers.count
        guard count >= 4 else { return "At least 4 players are needed." }
        let benched = count - min(config.courtCount, count / 4) * 4
        return benched == 0
            ? "Everyone plays every round."
            : "\(benched) player\(benched == 1 ? "" : "s") sit out each round, rotating fairly."
    }

    // MARK: - Start

    private var canStart: Bool {
        switch mode {
        case .winnerCourt where allCourts:
            namedPlayers.count >= 4 && (ladder.partners == .split || namedPlayers.count.isMultiple(of: 2))
        case .traditional, .pointCount, .winnerCourt: true
        case .friendly: namedPlayers.count >= 2 && pairingRules.pruned(to: namedPlayers.map(\.id)).conflicts.isEmpty
        case .americano, .mexicano: namedPlayers.count >= 4
        }
    }

    private func start() {
        savePresetIfNamed()
        UserDefaults.standard.set(warmup, forKey: Self.warmupKey)

        switch mode {
        case .traditional:
            model.remember(players: namedTeamPlayers)
            model.store.configure(.traditional(rules: rules, teams: teams), warmup: warmup)

        case .pointCount:
            model.remember(players: namedTeamPlayers)
            model.store.configure(.pointCount(rules: pointRules, teams: teams), warmup: warmup)

        case .winnerCourt where allCourts:
            model.remember(players: namedPlayers.map(\.name))
            model.store.configure(.tournament(Tournament(
                name: sessionName,
                format: .winnerCourt,
                players: namedPlayers,
                config: ladderConfig
            )), warmup: warmup)
            model.store.nextRound()

        case .winnerCourt:
            model.remember(players: namedTeamPlayers)
            model.store.configure(.winnerCourt(rules: winnerCourtRules, teams: teams), warmup: warmup)

        case .friendly:
            model.remember(players: namedPlayers.map(\.name))
            model.store.configure(.friendly(FriendlySession(
                id: friendlyID,
                name: sessionName,
                rules: rules,
                players: namedPlayers,
                pairingRules: pairingRules.pruned(to: namedPlayers.map(\.id))
            )), warmup: warmup)
            // Nothing to score until there is a round, exactly as a tournament works.
            model.store.nextRound()

        case .americano, .mexicano:
            model.remember(players: namedPlayers.map(\.name))
            model.store.configure(.tournament(Tournament(
                name: sessionName,
                format: format,
                players: namedPlayers,
                config: config
            )), warmup: warmup)
            model.store.nextRound()
        }
        dismiss()
    }

    private var namedTeamPlayers: [String] {
        (teams.a.players + teams.b.players).filter { !$0.isEmpty }
    }
}
