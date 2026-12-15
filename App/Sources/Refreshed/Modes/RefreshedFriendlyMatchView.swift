import RekkertCore
import SwiftUI

struct RefreshedFriendlyMatchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.refreshedPalette) private var palette
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var showingEnd = false
    @State private var showingRounds = false
    @State private var confirmingEndRound = false
    @State private var fullscreen = false
    @State private var pickingTeams = false

    private var session: FriendlySession? {
        guard case .friendly(let value)? = model.store.state else { return nil }
        return value
    }

    private var snapshot: ScoreboardSnapshot? {
        guard let session else { return nil }
        return ScoreboardSnapshot.make(from: .friendly(session), round: session.currentIndex)
    }

    var body: some View {
        BoardChrome(
            title: model.store.state?.title ?? "Friendly",
            round: session?.currentIndex,
            onShowRounds: { showingRounds = true },
            scopesUndo: false,
            endTitle: "Finish",
            endSymbol: "stop.circle",
            onFullscreen: { fullscreen = true },
            onEnd: { showingEnd = true }
        ) {
            if let session, let snapshot {
                VStack(spacing: 10) {
                    RefreshedScoreboard(
                        snapshot: snapshot,
                        takesTaps: model.store.canScore,
                        onTap: { model.store.tap(round: session.currentIndex, court: 0, team: $0) },
                        onUndo: { model.store.undoLast() }
                    )
                    if snapshot.isSuddenDeath {
                        DecidingPointPicker(snapshot: snapshot) { model.store.chooseServeSide($0) }
                            .refreshedCard()
                    }
                    if let round = session.currentRound {
                        roundCard(session, round)
                    }
                }
            } else if let session, session.rounds.isEmpty {
                emptyBoard
            }
        }
        .fullScreenCover(isPresented: $fullscreen) { RefreshedFullscreen() }
        .sheet(isPresented: $showingRounds) {
            if let session { RefreshedFriendlyRoundsSheet(session: session) }
        }
        .sheet(isPresented: $pickingTeams) { RefreshedPickTeamsSheet() }
        .task {
            #if DEBUG
            if DemoLaunch.fullscreen { fullscreen = true }
            if DemoLaunch.openRounds { showingRounds = true }
            #endif
        }
        .announcesScore(snapshot)
        .endMatchDialog(isPresented: $showingEnd)
    }

    private var emptyBoard: some View {
        ContentUnavailableView {
            Label("Nothing on the board", systemImage: "sportscourt")
        } description: {
            Text("The first round was taken back.")
        } actions: {
            if model.store.canRunRounds {
                Button("Start round 1", systemImage: "play.fill") { model.store.nextRound() }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(GlassTheme.accentFill)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func roundCard(_ session: FriendlySession, _ round: FriendlyRound) -> some View {
        VStack(spacing: 10) {
            if model.store.pairNeedsUpdate {
                Label(PairingText.watchNeedsUpdate, systemImage: "applewatch.slash")
                    .font(.footnote)
                    .foregroundStyle(GlassTheme.secondary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.5)
            }
            refusedPick
            if round.isFinished {
                upNext(session, after: round)
            } else {
                inPlay(session, round)
            }
        }
        .refreshedCard()
    }

    @ViewBuilder
    private func inPlay(_ session: FriendlySession, _ round: FriendlyRound) -> some View {
        let hasNotes = !round.sitOuts.isEmpty || !round.unkept.isEmpty
        let notes = VStack(spacing: 6) {
            bench(session, in: round)
            unkept(session, in: round, offered: false)
        }
        if verticalSizeClass == .compact {
            HStack(spacing: 16) {
                if hasNotes { notes.frame(maxWidth: .infinity) }
                pickTeamsButton(fills: false)
                endRoundButton(round, fills: !hasNotes && !model.store.canPickTeams)
            }
        } else {
            VStack(spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        pickTeamsButton(fills: true)
                        endRoundButton(round, fills: true)
                    }
                    VStack(spacing: 10) {
                        pickTeamsButton(fills: true)
                        endRoundButton(round, fills: true)
                    }
                }
                if hasNotes { notes }
            }
        }
    }

    @ViewBuilder
    private func upNext(_ session: FriendlySession, after round: FriendlyRound) -> some View {
        let offer = VStack(spacing: 4) {
            if let next = session.nextDraw() {
                Text("Up next")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GlassTheme.secondary)
                HStack(spacing: 8) {
                    pair(.a, session.names(.a, in: next))
                    Text("vs").foregroundStyle(GlassTheme.secondary)
                    pair(.b, session.names(.b, in: next))
                }
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .lineLimit(2)
                bench(session, in: next)
                unkept(session, in: next, offered: true)
            }
        }
        if verticalSizeClass == .compact {
            HStack(spacing: 16) {
                offer.frame(maxWidth: .infinity)
                VStack(spacing: 6) {
                    startButton(round, fills: false)
                    pickNextButton
                }
            }
        } else {
            VStack(spacing: 10) {
                offer
                startButton(round, fills: true)
                pickNextButton
            }
        }
    }

    @ViewBuilder
    private func pickTeamsButton(fills: Bool) -> some View {
        if model.store.canPickTeams {
            Button {
                pickingTeams = true
            } label: {
                Label(PickText.pickTeams, systemImage: "person.line.dotted.person")
                    .font(.headline)
                    .frame(maxWidth: fills ? .infinity : nil)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
    }

    @ViewBuilder
    private var pickNextButton: some View {
        if model.store.canPickTeams {
            Button(PickText.pickTeams, systemImage: "person.line.dotted.person") { pickingTeams = true }
                .buttonStyle(.borderless)
                .foregroundStyle(GlassTheme.accentText)
        }
    }

    @ViewBuilder
    private var refusedPick: some View {
        if let refused = model.store.refusedPick {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Label(PickText.refused(refused.refusal, round: refused.round), systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(GlassTheme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Dismiss", systemImage: "xmark.circle.fill") { model.store.dismissRefusedPick() }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(GlassTheme.secondary)
            }
        }
    }

    private func pair(_ side: TeamSide, _ names: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(palette.color(side)).frame(width: 9, height: 9)
                .accessibilityHidden(true)
            Text(names).foregroundStyle(GlassTheme.text)
        }
    }

    @ViewBuilder
    private func endRoundButton(_ round: FriendlyRound, fills: Bool) -> some View {
        if model.store.canRunRounds {
            Button {
                confirmingEndRound = true
            } label: {
                Label("End round \(round.index + 1) now", systemImage: "flag.pattern.checkered")
                    .font(.headline)
                    .frame(maxWidth: fills ? .infinity : nil)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(GlassTheme.destructive)
            .disabled(!round.wasPlayed)
            .confirmationDialog("End round \(round.index + 1) now?", isPresented: $confirmingEndRound, titleVisibility: .visible) {
                Button("End round \(round.index + 1)", role: .destructive) { model.store.endRound() }
                Button("Keep playing", role: .cancel) {}
            } message: {
                Text("The round stops where it stands. The games played still count, and nobody wins it.")
            }
        }
    }

    @ViewBuilder
    private func startButton(_ round: FriendlyRound, fills: Bool) -> some View {
        if model.store.canRunRounds {
            Button {
                model.store.nextRound()
            } label: {
                Label("Start round \(round.index + 2)", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: fills ? .infinity : nil)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(GlassTheme.accentFill)
        }
    }

    @ViewBuilder
    private func bench(_ session: FriendlySession, in round: FriendlyRound) -> some View {
        if !round.sitOuts.isEmpty {
            Text("Sitting out: \(session.sitOutNames(in: round).joined(separator: ", "))")
                .font(.footnote)
                .foregroundStyle(GlassTheme.secondary)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder
    private func unkept(_ session: FriendlySession, in round: FriendlyRound, offered: Bool) -> some View {
        ForEach(round.unkept, id: \.self) { rule in
            Label(PairingText.unkept(rule, in: session, offered: offered), systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(GlassTheme.secondary)
                .multilineTextAlignment(.center)
                // Live, it shrinks rather than stopping short; the offer may stop short, since it
                // is said in full once its round starts.
                .minimumScaleFactor(offered ? 1 : 0.5)
        }
    }
}
