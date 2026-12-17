#if DEBUG
import Foundation
import RekkertCore

/// Lets a launch argument put the UI into a state that normally needs tapping, so screens
/// can be captured from `simctl`, which has no way to touch the screen.
///
///     -rekkert-demo-browse-round 0
///     -rekkert-demo-open-court 0,1        // round, court
enum DemoLaunch {
    /// Opens the new-session sheet: -rekkert-demo-new americano
    static var newSession: String? { value(for: "-rekkert-demo-new") }

    /// `-rekkert-demo-look classic|refreshed` draws that look for this launch without choosing it.
    static var look: Look? { value(for: "-rekkert-demo-look").flatMap(Look.init(rawValue:)) }

    /// `-rekkert-demo-paired` shows this phone's watch as connected, which otherwise takes a
    /// simulator watch paired to it, and every match the phone keeps would then reach that watch.
    static var paired: Bool { ProcessInfo.processInfo.arguments.contains("-rekkert-demo-paired") }

    /// `-rekkert-demo-flip-look` chooses the other look four seconds in, as the switch in
    /// Settings would; `-rekkert-demo-settings-over-board` opens Settings over a match.
    static var flipLook: Bool { ProcessInfo.processInfo.arguments.contains("-rekkert-demo-flip-look") }
    static var settingsOverBoard: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-settings-over-board")
    }

    static var serviceBoxes: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-service-boxes")
    }

    /// Turns the phone on its side. simctl cannot rotate and Xcode ships no Simulator app
    /// to do it from, so landscape has to be asked for at launch like everything else here.
    static var isLandscape: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-landscape")
    }

    static var isPortrait: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-portrait")
    }

    /// Opens straight into the full-screen scoreboard.
    static var fullscreen: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-fullscreen")
    }

    /// Opens the board a TV would show, on this screen.
    static var board: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-board")
    }

    static var tvShot: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-tv-shot")
    }

    static var tvGuide: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-tv-guide")
    }

    /// Opens History, and with a value the detail for that row: -rekkert-demo-history 0
    static var openHistory: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-history")
    }

    static var openHistoryRecord: Int? {
        value(for: "-rekkert-demo-history").flatMap(Int.init)
    }

    /// Seeds a few weeks of history and opens Players, and with a name that player's page:
    /// -rekkert-demo-players Jonas
    static var openPlayers: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-players")
    }

    static var openPlayer: String? {
        value(for: "-rekkert-demo-players").flatMap { $0.hasPrefix("-") ? nil : $0 }
    }

    static var customPeriod: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-custom-period")
    }

    /// Opens a sheet on that player's page: -rekkert-demo-player-sheet merge|separate
    static var playerSheet: String? { value(for: "-rekkert-demo-player-sheet") }

    /// Seeds a couple of workouts and opens the list. Nothing can start a real one on a
    /// simulator — there is no wrist — so the only way to photograph the screen is to put
    /// the records there directly.
    static var openWorkouts: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-workouts")
    }

    /// With a value, the detail for that row: -rekkert-demo-workouts 0
    static var openWorkoutRecord: Int? {
        value(for: "-rekkert-demo-workouts").flatMap(Int.init)
    }

    /// Opens the voice picker, which otherwise takes a toggle and a tap to reach.
    static var openVoices: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-voices")
    }

    /// Opens the help, and with a page id on that page: -rekkert-demo-help watch.score
    static var help: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-help")
    }

    static var helpPage: String? {
        value(for: "-rekkert-demo-help").flatMap { $0.hasPrefix("-") ? nil : $0 }
    }

    /// Opens the settings screen.
    static var openSettings: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-settings")
    }

    static var openAppleHealth: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-apple-health")
    }

    /// Opens Settings scrolled to the Apple Health section, for App Review's screenshot.
    static var scrollToAppleHealth: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-settings-apple-health")
    }

    static var healthExplainer: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-health-explainer")
    }

    /// Opens the new look's Presets sheet from Home.
    static var editPresets: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-edit-presets")
    }

    /// Opens a friendly's rounds-and-standings sheet.
    static var openRounds: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-rounds-sheet")
    }

    /// Opens the sheet for putting a filed match's names right.
    static var editNames: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-edit-names")
    }

    /// Opens the sheet for running a past tournament's players again.
    static var rematch: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-rematch")
    }

    /// `-rekkert-demo-sit-outs` puts a ninth player in the demo tournament so somebody sits
    /// out, and with a name opens the sheet for changing who, that player already picked.
    static var sitOutPick: String? { value(for: "-rekkert-demo-sit-outs") }

    /// `-rekkert-share-host 482915` starts sharing on a pinned code, and
    /// `-rekkert-share-join 482915` opens the join sheet with it already filled in. Between
    /// them two simulators can be driven through the whole flow without a tap.
    static var hostCode: String? { value(for: "-rekkert-share-host") }
    static var joinCode: String? { value(for: "-rekkert-share-join") }
    static var joinAs: String? { value(for: "-rekkert-share-as") }

    static var browseRound: Int? {
        value(for: "-rekkert-demo-browse-round").flatMap(Int.init)
    }

    static var openCourt: CourtRef? {
        guard let raw = value(for: "-rekkert-demo-open-court") else { return nil }
        let parts = raw.split(separator: ",").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return CourtRef(round: parts[0], court: parts[1])
    }

    /// Opens a tournament on another tab: -rekkert-demo-tab standings|rounds
    static var tab: String? { value(for: "-rekkert-demo-tab") }

    /// Asks whether to finish as if the planned last round had just been played out.
    static var finishOffer: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-finish-offer")
    }

    /// Fills the new-session sheet's players: -rekkert-demo-new-players Ada,Bob,Cy,Dan,Eve
    static var newPlayers: [String]? {
        value(for: "-rekkert-demo-new-players").map { $0.split(separator: ",").map(String.init) }
    }

    /// Keeps that many of them apart from the start: -rekkert-demo-new-apart 3
    static var newApart: Int? { value(for: "-rekkert-demo-new-apart").flatMap(Int.init) }

    /// Keeps the first two together as well, which with -rekkert-demo-new-apart makes a clash.
    static var newTogether: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-new-together")
    }

    /// Opens the sheet for one pairing rule over the setup: -rekkert-demo-rule-sheet apart
    static var ruleSheet: String? { value(for: "-rekkert-demo-rule-sheet") }

    /// Opens a friendly's pairing rules from the match menu.
    static var pairingRules: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-pairing-rules")
    }

    private static func value(for flag: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }
}
#endif
