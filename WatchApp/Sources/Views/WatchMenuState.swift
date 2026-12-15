import RekkertCore
import RekkertSync
import WatchKit

/// The menu page's offers and questions for the match on the wrist, and the store calls its
/// rows make. Both looks read it.
@MainActor
struct WatchMenuState {
    let model: AppModel

    var menu: WatchMenu {
        WatchMenu(
            state: model.store.state, canRunRounds: model.store.canRunRounds, canEndSession: model.store.canEndSession,
            canPickTeams: model.store.canPickTeams
        )
    }

    func question(_ pending: WatchMenu.Confirmation) -> String { menu.question(pending) }

    var leaveQuestion: String { WatchMenu.leaveQuestion(host: model.store.hostName) }

    /// Does what a round row says, or hands back the question to ask first.
    func tap(_ action: WatchMenu.RoundAction) -> WatchMenu.Confirmation? {
        if let confirmation = action.confirmation { return confirmation }
        WKInterfaceDevice.current().play(.click)
        switch action {
        case .pause: model.store.pauseRound()
        case .resume: model.store.resumeRound()
        case .addTime(let minutes): model.store.snoozeRound(minutes: minutes)
        case .endRound, .finish, .nextRound, .pickTeams: break
        }
        return nil
    }

    /// The same for a row of the new look's match actions. Leaving asks its own question, so
    /// it is the page's to ask.
    func tap(_ action: WatchMenu.Action) -> WatchMenu.Confirmation? {
        if let confirmation = action.confirmation { return confirmation }
        switch action {
        case .pause:
            WKInterfaceDevice.current().play(.click)
            model.store.pauseRound()
        case .resume:
            WKInterfaceDevice.current().play(.click)
            model.store.resumeRound()
        case .addTime(let minutes):
            WKInterfaceDevice.current().play(.click)
            model.store.snoozeRound(minutes: minutes)
        case .nextRound, .endRound, .pickTeams, .finish, .discard, .callOff, .leave:
            break
        }
        return nil
    }

    /// One of the three pairings of four, picked from the wrist. Turned away at once, because a
    /// point got there first, it says so the only way a wrist can.
    func pick(_ option: PairingOption) {
        model.store.pickTeams(option)
        guard case .friendly(let session)? = model.store.state, session.currentRound?.teams == option.teams else {
            WKInterfaceDevice.current().play(.failure)
            return
        }
        WKInterfaceDevice.current().play(.click)
    }

    func perform(_ action: WatchMenu.Confirmation) {
        WKInterfaceDevice.current().play(.success)
        switch action {
        case .endRound:
            model.store.endRound()
        case .nextRound:
            if let round = menu.roundSettledByNext { model.store.setRoundConfirmed(round, true) }
            model.store.nextRound()
        case .finish:
            model.finishSession()
        case .discard:
            model.discard()
        }
    }

    /// The match's own link, apart from the phone's, which the line above already says.
    var matchStatuses: [WatchStandIn.Status] {
        model.standIn.statuses.filter { $0 != .phoneOutOfReach }
    }

    /// What the scoreboard page is drawing now, so "Swap sides" turns the board the wearer
    /// is actually looking at rather than one worked out a second way.
    var layout: ScoreboardLayout {
        let board = WatchBoard(model: model, round: currentRoundIndex, court: 0)
        return board.layout(board.snapshot)
    }

    private var currentRoundIndex: Int {
        guard case .friendly(let session)? = model.store.state else { return 0 }
        return session.currentIndex
    }

    var sidesHint: String {
        switch model.sides.mode {
        case .fixed: "Blue stays on the left"
        case .followPhone: "Turns over whenever the phone does"
        case .manual: "Turns over only when you say so"
        }
    }
}

extension WatchMenu.RoundAction {
    var symbol: String {
        switch self {
        case .pause: "pause.fill"
        case .resume: "play.fill"
        case .addTime: "plus.circle"
        case .endRound: "flag.pattern.checkered"
        case .finish: "stop.circle"
        case .nextRound: "arrow.right.circle.fill"
        case .pickTeams: "person.line.dotted.person"
        }
    }
}

extension WatchMenu.Ending {
    var symbol: String {
        switch self {
        case .finish: "stop.circle"
        case .discard, .callOff: "trash"
        case .leave: "rectangle.portrait.and.arrow.right"
        }
    }
}

extension WatchMenu.Action {
    var symbol: String {
        switch self {
        case .nextRound: "arrow.right.circle.fill"
        case .endRound: "flag.pattern.checkered"
        case .pickTeams: "person.line.dotted.person"
        case .pause: "pause.fill"
        case .resume: "play.fill"
        case .addTime: "plus.circle"
        case .finish: "stop.circle"
        case .discard, .callOff: "trash"
        case .leave: "rectangle.portrait.and.arrow.right"
        }
    }
}
