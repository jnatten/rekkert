import RekkertCore
import SwiftUI

/// Where the list of courts is, in either look: which round is on screen, what is open over
/// it, and which question waits to be asked.
@MainActor @Observable
final class CourtsListModel {
    /// Which round is on screen. `nil` follows the newest one, so drawing a round moves
    /// the view along with it; browsing back pins it until you return to the end.
    var browsing: Int?
    var editing: CourtRef?
    var choosingSitOuts = false
    var showingWhosHere = false
    var showingEnd = false
    var showingCancel = false
    var showingWhistle = false
    var finishOffer: FinishOffer?
    private var offeredFinish: Set<FinishOffer> = []
    private var seededOffers = false

    func page(_ tournament: Tournament, _ model: AppModel) -> CourtsList {
        CourtsList(
            tournament: tournament,
            browsing: browsing,
            role: CourtsList.Role(
                canScore: model.store.canScore,
                canRunRounds: model.store.canRunRounds,
                canEndSession: model.store.canEndSession,
                canMarkAway: model.store.canMarkAway,
                pairNeedsUpdate: model.store.pairNeedsUpdate
            ),
            hasResults: model.store.state?.hasResults ?? false
        )
    }

    func showPrevious(of round: Round) {
        browsing = round.index - 1
    }

    func showNext(of round: Round, in tournament: Tournament) {
        let next = round.index + 1
        browsing = next == tournament.latestRoundIndex ? nil : next
    }

    func open(_ match: CourtMatch, in round: Round) {
        guard !round.isCancelled else { return }
        editing = CourtRef(round: round.index, court: match.courtIndex)
    }

    func perform(_ action: CourtsList.Action, _ model: AppModel) {
        switch action {
        case .finishTournament: showingEnd = true
        case .endRound: showingWhistle = true
        case .drawLadderRound, .drawNextRound:
            model.store.nextRound()
            browsing = nil
        case .cancelRound: showingCancel = true
        case .restoreRound(let index): model.store.setRoundCancelled(index, false)
        case .reopenRound(let index): model.store.setRoundConfirmed(index, false)
        case .backToCurrentRound: browsing = nil
        case .finishRound(let index, _, _), .drawAfterClosedRound(let index, _): playAnotherRound(after: index, model)
        case .drawFirstRound: model.store.nextRound()
        case .whosHere: showingWhosHere = true
        }
    }

    func playAnotherRound(after index: Int, _ model: AppModel) {
        model.store.setRoundConfirmed(index, true)
        model.store.nextRound()
        browsing = nil
    }

    func finishTournament(_ model: AppModel) {
        model.store.finish()
        model.finishSession()
    }

    /// The offer standing when the list first appears was made before, or is not worth making.
    func seedOffers(_ tournament: Tournament?) {
        guard !seededOffers else { return }
        seededOffers = true
        if let offer = tournament.flatMap(FinishOffer.init) { offeredFinish.insert(offer) }
    }

    func offer(_ offer: FinishOffer?, canEndSession: Bool) {
        guard let offer, canEndSession, !offeredFinish.contains(offer) else { return }
        offeredFinish.insert(offer)
        finishOffer = offer
    }

    /// Held back while a court or the bench is open over the list: the last point is usually
    /// scored in the court's sheet, and the question waits for it to close.
    func isOffering(_ model: AppModel) -> Bool {
        finishOffer != nil && editing == nil && !choosingSitOuts && !showingWhosHere && !model.showingBoard
    }
}

struct CourtRef: Identifiable, Hashable {
    let round: Int
    let court: Int
    var id: Self { self }
}

extension CourtsList.Action {
    var systemImage: String {
        switch self {
        case .finishTournament: "flag.checkered"
        case .endRound: "flag.pattern.checkered"
        case .drawLadderRound, .drawNextRound, .finishRound, .drawAfterClosedRound: "arrow.right.circle.fill"
        case .cancelRound: "xmark.circle"
        case .restoreRound: "arrow.uturn.backward.circle"
        case .reopenRound: "lock.open"
        case .backToCurrentRound: "forward.end"
        case .drawFirstRound: "dice"
        case .whosHere: "person.crop.circle.badge.xmark"
        }
    }

    var role: ButtonRole? {
        self == .cancelRound ? .destructive : nil
    }
}

extension CourtsList.Ending {
    var systemImage: String {
        switch self {
        case .finish: "flag.checkered"
        case .discard: "trash"
        case .leave: "rectangle.portrait.and.arrow.right"
        }
    }
}

/// The questions the list of courts asks, the same in either look.
struct TournamentDialogs: ViewModifier {
    @Environment(AppModel.self) private var model
    @Bindable var list: CourtsListModel

    private var tournament: Tournament? { TournamentView.tournament(model) }

    /// Nothing has been played, so there is nothing worth keeping in history.
    private var hasResults: Bool { model.store.state?.hasResults ?? false }

    func body(content: Content) -> some View {
        content
            .task {
                #if DEBUG
                if let round = DemoLaunch.browseRound { list.browsing = round }
                if let ref = DemoLaunch.openCourt { list.editing = ref }
                if DemoLaunch.sitOutPick != nil { list.choosingSitOuts = true }
                if DemoLaunch.finishOffer { list.finishOffer = tournament.flatMap(FinishOffer.init) }
                #endif
            }
            .onAppear { list.seedOffers(tournament) }
            .onChange(of: tournament.flatMap(FinishOffer.init)) { _, offer in
                list.offer(offer, canEndSession: model.store.canEndSession)
            }
            .confirmationDialog(FinishOffer.title(for: tournament), isPresented: Binding(
                get: { list.isOffering(model) },
                set: { if !$0 { list.finishOffer = nil } }
            ), titleVisibility: .visible) {
                Button("Finish tournament") { list.finishTournament(model) }
                Button("Play another round") {
                    if let round = tournament?.currentRound { list.playAnotherRound(after: round.index, model) }
                }
                Button("Not yet", role: .cancel) {}
            } message: {
                Text("Finish now and the table is final, or play on and finish whenever you like.")
            }
            .confirmationDialog(
                hasResults ? "Finish the tournament?" : "Discard this tournament?",
                isPresented: $list.showingEnd,
                titleVisibility: .visible
            ) {
                if hasResults {
                    if let round = tournament?.unfinishedRound {
                        Button("Leave out round \(round.index + 1) and save", role: .destructive) {
                            model.store.setRoundCancelled(round.index)
                            model.store.finish()
                            model.finishSession()
                        }
                    }
                    Button(
                        tournament?.unfinishedRound.map { "Save with round \($0.index + 1) as it stands" } ?? "Save to history",
                        role: .destructive
                    ) {
                        list.finishTournament(model)
                    }
                } else {
                    Button("Discard", role: .destructive) { model.discard() }
                }
                Button("Keep playing", role: .cancel) {}
            } message: {
                if hasResults, let round = tournament?.unfinishedRound {
                    Text("Round \(round.index + 1) isn't finished. Leaving it out means nobody gets points for it, including the players sitting out.")
                }
            }
            .confirmationDialog(
                "End round \(tournament?.rounds.count ?? 0)?",
                isPresented: $list.showingWhistle,
                titleVisibility: .visible
            ) {
                Button("End round", role: .destructive) { model.store.endRound() }
                Button("Keep playing", role: .cancel) {}
            } message: {
                Text("Every court stops where it stands. The game in progress goes to whoever leads it, and a court still level plays one deciding point.")
            }
            .confirmationDialog(
                "Cancel round \(tournament?.rounds.count ?? 0)?",
                isPresented: $list.showingCancel,
                titleVisibility: .visible
            ) {
                Button("Cancel round", role: .destructive) {
                    if let round = tournament?.currentRound {
                        model.store.setRoundCancelled(round.index)
                    }
                }
                Button("Keep round", role: .cancel) {}
            } message: {
                Text("Its scores won't count, and nobody gets sit-out points for it.")
            }
    }
}

extension View {
    func tournamentDialogs(_ list: CourtsListModel) -> some View {
        modifier(TournamentDialogs(list: list))
    }
}
