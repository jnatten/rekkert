import RekkertCore
import SwiftUI

struct CourtScoreboardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.teamPalette) private var base
    let round: Int
    let court: Int

    private var palette: TeamPalette { base.court(court) }

    @State private var draft: CourtEntryDraft
    @State private var fullscreen = false
    @FocusState private var typing: TeamSide?

    init(round: Int, court: Int) {
        self.round = round
        self.court = court
        _draft = State(initialValue: CourtEntryDraft(round: round, court: court))
    }

    var body: some View {
        NavigationStack {
            Group {
                if let snapshot = snapshot {
                    VStack(spacing: 0) {
                        ScoreboardView(
                            snapshot: snapshot,
                            layout: .phone(snapshot, model.store.display),
                            takesTaps: model.store.canScore,
                            onTap: { model.store.tap(round: round, court: court, team: $0) },
                            onUndo: { model.store.undoLast(round: round, court: court) }
                        )
                        if model.store.canScore {
                            if let tournament, tournament.isLadder {
                                ladderEntry(snapshot, tournament: tournament)
                            } else {
                                entry(snapshot)
                            }
                        }
                    }
                    .ignoresSafeArea(edges: .bottom)
                } else {
                    ContentUnavailableView("Court not in play", systemImage: "sportscourt")
                }
            }
            .announcesScore(snapshot)
            .fullScreenCover(isPresented: $fullscreen) {
                FullscreenScoreView(round: round, court: court)
            }
            .navigationTitle("Round \(round + 1) · Court \(court + 1)")
            .navigationBarTitleDisplayMode(.inline)
            .environment(\.teamPalette, palette)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    MatchOptionsMenu(round: round, court: court)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        commit()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Undo", systemImage: "arrow.uturn.backward") { model.store.undoLast(round: round, court: court) }
                        .disabled(!model.store.canUndo(round: round, court: court))
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Full screen", systemImage: "arrow.up.left.and.arrow.down.right") {
                        fullscreen = true
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Set") {
                        commit()
                        typing = nil
                    }
                }
            }
        }
    }

    private var snapshot: ScoreboardSnapshot? {
        model.store.state.flatMap { ScoreboardSnapshot.make(from: $0, round: round, court: court) }
    }

    private var tournament: Tournament? {
        guard case .tournament(let tournament)? = model.store.state else { return nil }
        return tournament
    }

    // MARK: - Ladder

    @ViewBuilder
    private func ladderEntry(_ snapshot: ScoreboardSnapshot, tournament: Tournament) -> some View {
        let status = tournament.status(round: round, court: court)
        let canSetGames = CourtEntry.setsGames(in: tournament, round: round)
        if snapshot.isSuddenDeath, !snapshot.isLocked {
            suddenDeathBanner(snapshot, deciding: status?.awaitsDecider == true)
        }
        if canSetGames {
            panel {
                Text("Games")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(TeamSide.allCases, id: \.self) { side in
                    entryRow(side, snapshot: snapshot)
                }
            }
        } else if snapshot.isLocked {
            panel {
                Label("This court is settled.", systemImage: "lock")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func panel(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 14, content: content)
            .padding(.horizontal)
            .padding(.top, 14)
            .padding(.bottom, 42)
            .background(.thinMaterial)
    }

    private func suddenDeathBanner(_ snapshot: ScoreboardSnapshot, deciding: Bool) -> some View {
        DecidingPointPicker(snapshot: snapshot, deciding: deciding) { model.store.chooseServeSide($0, round: round, court: court) }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(.orange.opacity(0.2))
    }

    // MARK: - Entry

    @ViewBuilder
    private func entry(_ snapshot: ScoreboardSnapshot) -> some View {
        VStack(spacing: 14) {
            if snapshot.isLocked {
                Label("This round is finished. Reopen it to change the score.", systemImage: "lock")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                ForEach(TeamSide.allCases, id: \.self) { side in
                    entryRow(side, snapshot: snapshot)
                }
                if let tournament, !CourtEntry.results(in: tournament).isEmpty {
                    quickPick(CourtEntry.results(in: tournament))
                }
            }
        }
        .padding(.horizontal)
        .padding(.top, 14)
        .padding(.bottom, 42)
        .background(.thinMaterial)
    }

    private func entryRow(_ side: TeamSide, snapshot: ScoreboardSnapshot) -> some View {
        HStack(spacing: 12) {
            Circle().fill(palette.color(side)).frame(width: 10, height: 10)
            Text(snapshot.teamNames[side])
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            TextField("0", value: binding(side), format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(.title3.bold().monospacedDigit())
                .frame(width: 64)
                .padding(.vertical, 6)
                .background(palette.color(side).opacity(0.12), in: .rect(cornerRadius: 8))
                .focused($typing, equals: side)
                .onSubmit(commit)

            Stepper("", value: binding(side), in: CourtEntry.range)
                .labelsHidden()
        }
    }

    /// In this mode both scores add up to the target, so one tap fixes a whole court.
    private func quickPick(_ results: [BySide<Int>]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Or pick a result")
                .font(.caption)
                .foregroundStyle(.secondary)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(results, id: \.self) { points in
                        Button("\(points.a)–\(points.b)") {
                            typing = nil
                            draft.pick(points, store: model.store)
                        }
                        .font(.callout.monospacedDigit())
                        .buttonStyle(.bordered)
                        .tint(draft.current(in: tournament) == points ? .accentColor : .secondary)
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Draft handling

    private func binding(_ side: TeamSide) -> Binding<Int> {
        draft.binding(side, in: tournament, store: model.store) { typing != nil }
    }

    private func commit() {
        draft.commit(model.store)
    }
}
