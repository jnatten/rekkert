import RekkertCore
import RekkertSync
import SwiftUI

/// A tournament court's score as it is being typed in. Committed on submit or when focus
/// leaves, so a three-digit typo does not become three synced events.
@MainActor @Observable
final class CourtEntryDraft {
    let round: Int
    let court: Int
    private var draft: BySide<Int>?

    init(round: Int, court: Int) {
        self.round = round
        self.court = court
    }

    func current(in tournament: Tournament?) -> BySide<Int> {
        if let draft { return draft }
        return tournament.map { CourtEntry.entered(in: $0, round: round, court: court) } ?? BySide(both: 0)
    }

    func binding(_ side: TeamSide, in tournament: Tournament?, store: MatchStore, isTyping: @escaping () -> Bool) -> Binding<Int> {
        Binding(
            get: { self.current(in: tournament)[side] },
            set: { newValue in
                var points = self.current(in: tournament)
                points[side] = CourtEntry.clamped(newValue)
                self.draft = points
                // A stepper tap is a finished edit; typing waits for submit.
                if !isTyping() { self.commit(store) }
            }
        )
    }

    /// A result picked whole, which drops whatever was being typed.
    func pick(_ points: BySide<Int>, store: MatchStore) {
        draft = nil
        store.setScore(round: round, court: court, points: points)
    }

    func commit(_ store: MatchStore) {
        guard let points = draft else { return }
        draft = nil
        store.setScore(round: round, court: court, points: points)
    }
}
