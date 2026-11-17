import RekkertCore
import SwiftUI

/// One court of a tournament: its board, and under it the score set by hand.
struct RefreshedCourtSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.refreshedPalette) private var base
    let round: Int
    let court: Int

    @State private var draft: CourtEntryDraft
    @State private var fullscreen = false
    @FocusState private var typing: TeamSide?

    init(round: Int, court: Int) {
        self.round = round
        self.court = court
        _draft = State(initialValue: CourtEntryDraft(round: round, court: court))
    }

    private var palette: RefreshedPalette { base.court(court) }

    private var snapshot: ScoreboardSnapshot? {
        model.store.state.flatMap { ScoreboardSnapshot.make(from: $0, round: round, court: court) }
    }

    private var tournament: Tournament? { TournamentView.tournament(model) }

    var body: some View {
        NavigationStack {
            Group {
                if let snapshot {
                    VStack(spacing: 10) {
                        RefreshedScoreboard(
                            snapshot: snapshot,
                            takesTaps: model.store.canScore,
                            onTap: { model.store.tap(round: round, court: court, team: $0) },
                            onUndo: { model.store.undoLast(round: round, court: court) }
                        )
                        if model.store.canScore, let tournament {
                            if tournament.isLadder {
                                ladderEntry(snapshot, tournament)
                            } else {
                                entry(snapshot, tournament)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                } else {
                    ContentUnavailableView("Court not in play", systemImage: "sportscourt")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassTheme.background.ignoresSafeArea())
            .announcesScore(snapshot)
            .fullScreenCover(isPresented: $fullscreen) {
                RefreshedFullscreen(round: round, court: court)
            }
            .navigationTitle("Court \(court + 1)")
            .navigationSubtitle("Round \(round + 1)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Undo", systemImage: "arrow.uturn.backward") { model.store.undoLast(round: round, court: court) }
                        .disabled(!model.store.canUndo(round: round, court: court))
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Full screen", systemImage: "arrow.up.left.and.arrow.down.right") {
                        fullscreen = true
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    MatchOptionsMenu(round: round, court: court, trailing: AnyView(ServiceBoxesToggle()))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        commit()
                        dismiss()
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
        .environment(\.refreshedPalette, palette)
    }

    // MARK: - Ladder

    @ViewBuilder
    private func ladderEntry(_ snapshot: ScoreboardSnapshot, _ tournament: Tournament) -> some View {
        let status = tournament.status(round: round, court: court)
        if snapshot.isSuddenDeath, !snapshot.isLocked {
            DecidingPointPicker(snapshot: snapshot, deciding: status?.awaitsDecider == true) {
                model.store.chooseServeSide($0, round: round, court: court)
            }
            .refreshedCard()
        }
        if CourtEntry.setsGames(in: tournament, round: round) {
            card {
                Text("Games")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GlassTheme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(TeamSide.allCases, id: \.self) { side in
                    entryRow(side, snapshot, tournament)
                }
            }
        } else if snapshot.isLocked {
            card {
                locked("This court is settled.")
            }
        }
    }

    // MARK: - Entry

    private func entry(_ snapshot: ScoreboardSnapshot, _ tournament: Tournament) -> some View {
        card {
            if snapshot.isLocked {
                locked("This round is finished. Reopen it to change the score.")
            } else {
                ForEach(TeamSide.allCases, id: \.self) { side in
                    entryRow(side, snapshot, tournament)
                }
                let results = CourtEntry.results(in: tournament)
                if !results.isEmpty {
                    resultsList(results, tournament)
                }
            }
        }
    }

    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 12, content: content)
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(GlassTheme.card, in: .rect(cornerRadius: GlassTheme.cardRadius, style: .continuous))
    }

    private func locked(_ text: String) -> some View {
        Label(text, systemImage: "lock")
            .font(.footnote)
            .foregroundStyle(GlassTheme.secondary)
            .multilineTextAlignment(.center)
    }

    private func entryRow(_ side: TeamSide, _ snapshot: ScoreboardSnapshot, _ tournament: Tournament) -> some View {
        HStack(spacing: 12) {
            Circle().fill(palette.color(side)).frame(width: 10, height: 10)
                .accessibilityHidden(true)
            Text(snapshot.teamNames[side])
                .foregroundStyle(GlassTheme.text)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            TextField("0", value: binding(side, tournament), format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(.title3.weight(.bold).monospacedDigit())
                .fontDesign(.rounded)
                .frame(width: 64)
                .padding(.vertical, 6)
                .background(GlassTheme.raised, in: .rect(cornerRadius: 10, style: .continuous))
                .focused($typing, equals: side)
                .onSubmit(commit)
                .accessibilityLabel(snapshot.teamNames[side])

            Stepper("", value: binding(side, tournament), in: CourtEntry.range)
                .labelsHidden()
        }
    }

    /// Both scores add up to the target, so one tap sets the whole court.
    private func resultsList(_ results: [BySide<Int>], _ tournament: Tournament) -> some View {
        let current = draft.current(in: tournament)
        return VStack(alignment: .leading, spacing: 6) {
            Text("Or pick a result")
                .font(.caption.weight(.semibold))
                .foregroundStyle(GlassTheme.secondary)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(results, id: \.self) { points in
                        let isCurrent = current == points
                        Button {
                            typing = nil
                            draft.pick(points, store: model.store)
                        } label: {
                            Text("\(points.a)–\(points.b)")
                                .font(.callout.weight(.semibold).monospacedDigit())
                                .fontDesign(.rounded)
                                .foregroundStyle(isCurrent ? .white : GlassTheme.text)
                                .padding(.horizontal, 14)
                                .frame(minHeight: GlassTheme.control)
                                .background(isCurrent ? GlassTheme.accentFill : GlassTheme.raised, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isCurrent ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Draft handling

    private func binding(_ side: TeamSide, _ tournament: Tournament) -> Binding<Int> {
        draft.binding(side, in: tournament, store: model.store) { typing != nil }
    }

    private func commit() {
        draft.commit(model.store)
    }
}
