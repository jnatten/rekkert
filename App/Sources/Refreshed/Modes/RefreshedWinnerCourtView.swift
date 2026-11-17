import RekkertCore
import SwiftUI

struct RefreshedWinnerCourtView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.refreshedPalette) private var palette
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var showingEnd = false
    @State private var confirmingWhistle = false
    @State private var fullscreen = false

    private var snapshot: ScoreboardSnapshot? {
        model.store.state.flatMap { ScoreboardSnapshot.make(from: $0) }
    }

    private var session: WinnerCourtSession? {
        guard case .winnerCourt(let value)? = model.store.state else { return nil }
        return value
    }

    var body: some View {
        BoardChrome(
            title: "Winner court",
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
                        onTap: { model.store.tap(team: $0) },
                        onUndo: { model.store.undoLast() }
                    )
                    if snapshot.isSuddenDeath {
                        DecidingPointPicker(snapshot: snapshot) { model.store.chooseServeSide($0) }
                            .refreshedCard()
                    }
                    roundCard(session, snapshot)
                }
            }
        }
        .fullScreenCover(isPresented: $fullscreen) { RefreshedFullscreen() }
        .task {
            #if DEBUG
            if DemoLaunch.fullscreen { fullscreen = true }
            #endif
        }
        .announcesScore(snapshot)
        .endMatchDialog(isPresented: $showingEnd)
    }

    @ViewBuilder
    private func roundCard(_ session: WinnerCourtSession, _ snapshot: ScoreboardSnapshot) -> some View {
        let tallies = HStack(spacing: 18) {
            tally("Rounds won", session.roundsWon, snapshot)
            Rectangle().fill(GlassTheme.hairline).frame(width: 1, height: 30)
            tally("Games won", session.totalGames, snapshot)
        }
        Group {
            if verticalSizeClass == .compact {
                HStack(spacing: 16) {
                    tallies
                    Spacer(minLength: 0)
                    whistle(session, fills: false)
                }
            } else {
                VStack(spacing: 12) {
                    tallies
                    whistle(session, fills: true)
                }
            }
        }
        .refreshedCard()
    }

    private func tally(_ label: String, _ value: BySide<Int>, _ snapshot: ScoreboardSnapshot) -> some View {
        let order = ScoreboardLayout.phone(snapshot, model.store.display).order
        return VStack(spacing: 3) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(GlassTheme.secondary)
            HStack(spacing: 6) {
                dot(order[0])
                Text("\(value[order[0]])")
                Text(verbatim: "–").foregroundStyle(GlassTheme.secondary)
                Text("\(value[order[1]])")
                dot(order[1])
            }
            .font(.title3.weight(.semibold).monospacedDigit())
            .fontDesign(.rounded)
            .foregroundStyle(GlassTheme.text)
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(snapshot.teamNames.a) \(value.a), \(snapshot.teamNames.b) \(value.b)")
    }

    private func dot(_ side: TeamSide) -> some View {
        Circle().fill(palette.color(side)).frame(width: 9, height: 9)
    }

    @ViewBuilder
    private func whistle(_ session: WinnerCourtSession, fills: Bool) -> some View {
        if model.store.canRunRounds {
            Button {
                confirmingWhistle = true
            } label: {
                Label("Whistle — end round \(session.roundNumber)", systemImage: "flag.pattern.checkered")
                    .font(.headline)
                    .frame(maxWidth: fills ? .infinity : nil)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(GlassTheme.destructive)
            .disabled(!session.roundWasPlayed)
            .confirmationDialog("Blow the whistle?", isPresented: $confirmingWhistle, titleVisibility: .visible) {
                Button("End round \(session.roundNumber)", role: .destructive) { model.store.endRound() }
                Button("Keep playing", role: .cancel) {}
            } message: {
                Text("Round \(session.roundNumber) ends where it stands. The game in progress goes to whoever leads it; a level one doesn't count.")
            }
        }
    }
}
