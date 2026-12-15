import Foundation

public enum PickText {
    public static let pickTeams = "Pick teams"
    public static let undoPick = "Undo pick"
    public static let hint = "Tap two players to swap them."

    public static func sheetTitle(_ pickable: PickableRound) -> String {
        "Teams for round \(pickable.index + 1)"
    }

    public static func confirm(_ pickable: PickableRound) -> String {
        switch pickable {
        case .inPlay: "Use these teams"
        case .next(let index): "Start round \(index + 1)"
        }
    }

    public static func turnsAway(_ phones: Int) -> String? {
        switch phones {
        case ...0: nil
        case 1: "Picking turns away 1 phone on an older Rekkert."
        default: "Picking turns away \(phones) phones on an older Rekkert."
        }
    }

    public static func refused(_ refusal: PickRefusal, round: Int) -> String {
        switch refusal {
        case .roundStarted: "Round \(round + 1) had already started, so your teams weren't used."
        case .listChanged: "The players changed, so your teams weren't used. Pick again."
        }
    }

    public static func option(_ option: PairingOption, in session: FriendlySession) -> String {
        lineup(option.teams, in: session)
    }

    public static func swapped(_ one: PlayerID, _ other: PlayerID, in session: FriendlySession) -> String {
        "\(session.name(one)) and \(session.name(other)) swapped"
    }

    public static func warmupLineup(_ round: FriendlyRound, in session: FriendlySession) -> String {
        "Round \(round.index + 1) · \(lineup(round.teams, in: session))"
    }

    static func lineup(_ teams: BySide<[PlayerID]>, in session: FriendlySession) -> String {
        TeamSide.allCases.map { teams[$0].map(session.name).joined(separator: " & ") }.joined(separator: " vs ")
    }
}
