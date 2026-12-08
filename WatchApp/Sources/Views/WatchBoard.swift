import RekkertCore
import RekkertSync
import SwiftUI
import WatchKit

/// One court as this wrist reads and scores it: which end is the wearer's, which way round it
/// is drawn, what the notice line says, and the store calls a tap makes. Both looks read it.
@MainActor
struct WatchBoard {
    let model: AppModel
    var round = 0
    let court: Int

    var snapshot: ScoreboardSnapshot? {
        model.store.state.flatMap { ScoreboardSnapshot.make(from: $0, round: round, court: court) }
    }

    /// The board this page is showing, which is what an answer about sides belongs to.
    var board: WatchSidePreferences.Board {
        WatchSidePreferences.Board(session: model.store.log.sessionID, round: round, court: court)
    }

    var playingAs: TeamSide? {
        guard let me = model.store.meChoice, let state = model.store.state else { return nil }
        return MeRoster.side(of: me, in: state, round: round, court: court)
    }

    /// The team of whoever the wearer said they are, when they are on this court; otherwise
    /// the answer given for this board.
    var nearTeam: TeamSide {
        playingAs ?? model.sides.nearTeam(display: model.store.display, board: board)
    }

    /// Whichever way this wrist has asked to read the court. Blue reads first by default:
    /// the watch is glanced at rather than studied, and on a screen this size the colour you
    /// are is the thing you are looking for — so swapping the colours swaps the sides with
    /// them, and a court that turns over moves nothing until somebody says it should.
    func layout(_ snapshot: ScoreboardSnapshot?) -> ScoreboardLayout {
        model.sides.layout(
            court: snapshot?.endsSwapped ?? false,
            display: model.store.display,
            session: model.store.log.sessionID,
            courtIndex: court
        )
    }

    var tapsAnywhere: Bool {
        #if DEBUG
        if WatchDemoLaunch.tapAnywhere { return true }
        #endif
        return model.store.haptics.tapAnywhere
    }

    var linkNotice: String? {
        #if DEBUG
        if WatchDemoLaunch.link == "reconnecting" { return WatchStandIn.Status.lookingForTheMatch.line }
        if WatchDemoLaunch.link == "down" { return WatchStandIn.Status.phoneOutOfReach.line }
        if WatchDemoLaunch.phonesMatchElsewhere != nil { return WatchCourt.phonesMatch(host: nil) }
        #endif
        return WatchCourt.notice(
            linkTrouble: model.standIn.statuses.first(where: { $0 != .onTheHostsPhone })?.line,
            isPhoneOnAnotherMatch: model.standIn.phonesMatchElsewhere != nil,
            phonesHostName: model.standIn.phonesHostName,
            canEndSession: model.store.canEndSession,
            hosting: model.standIn.hosting
        )
    }

    /// The new look's warning beside the court status: only trouble, never how many are on.
    var linkTrouble: String? {
        #if DEBUG
        if WatchDemoLaunch.link == "reconnecting" { return WatchStandIn.Status.lookingForTheMatch.line }
        if WatchDemoLaunch.link == "down" { return WatchStandIn.Status.phoneOutOfReach.line }
        if WatchDemoLaunch.phonesMatchElsewhere != nil { return WatchCourt.phonesMatch(host: nil) }
        #endif
        return WatchCourt.linkTrouble(
            linkTrouble: model.standIn.statuses.first(where: { $0 != .onTheHostsPhone })?.line,
            isPhoneOnAnotherMatch: model.standIn.phonesMatchElsewhere != nil,
            phonesHostName: model.standIn.phonesHostName
        )
    }

    private var isOneOfSeveralCourts: Bool { WatchCourt.isOneOfSeveralCourts(in: model.store.state) }

    var canUndo: Bool {
        isOneOfSeveralCourts ? model.store.canUndo(round: round, court: court) : model.store.canUndo
    }

    func score(_ side: TeamSide) {
        guard model.store.canScore else { return }
        // Silent when the buzz is on: it lands a moment later and says more, and a click in
        // front of it is the same news twice.
        if model.haptics.clicksOnTap { WKInterfaceDevice.current().play(.click) }
        model.store.tap(round: round, court: court, team: side)
    }

    func undo() {
        WKInterfaceDevice.current().play(.retry)
        if isOneOfSeveralCourts { model.store.undoLast(round: round, court: court) } else { model.store.undoLast() }
    }

    func chooseServeSide(_ side: ServeCourt) {
        if isOneOfSeveralCourts {
            model.store.chooseServeSide(side, round: round, court: court)
        } else {
            model.store.chooseServeSide(side)
        }
    }

    func canCorrect(_ snapshot: ScoreboardSnapshot) -> Bool {
        WatchCourt.canCorrect(snapshot, in: model.store.state, canScore: model.store.canScore)
    }

    func points(_ snapshot: ScoreboardSnapshot) -> BySide<Int> {
        BySide(a: Int(snapshot.primary.a) ?? 0, b: Int(snapshot.primary.b) ?? 0)
    }

    func pointsBinding(_ side: TeamSide, snapshot: ScoreboardSnapshot) -> Binding<Int> {
        Binding(
            get: { points(snapshot)[side] },
            set: { newValue in
                var updated = points(snapshot)
                updated[side] = newValue
                model.store.setScore(round: round, court: court, points: updated)
            }
        )
    }
}
