#if DEBUG
import Foundation
import RekkertCore
import RekkertSync

/// `-rekkert-demo-watch-page menu|standings|controls|workout|presets|code|follow-phone` opens
/// straight onto a page that otherwise needs a swipe, so screens can be captured from `simctl`.
enum WatchDemoLaunch {
    static var page: String? { value(after: "-rekkert-demo-watch-page") }

    /// `-rekkert-demo-watch-page follow-phone` puts up the banner a guest's watch shows when its
    /// phone is on a shared match the wrist is not, which otherwise takes a guest phone and a
    /// match of the watch's own.
    static var phonesMatchElsewhere: WatchStandIn.PhonesMatch? { page == "follow-phone" ? .canFollow : nil }

    /// `-rekkert-demo-watch-sides fixed|followPhone|manual` picks the side mode, which
    /// otherwise takes a tap on the menu page.
    static var sides: String? { value(after: "-rekkert-demo-watch-sides") }

    /// `-rekkert-demo-watch-mine orange|blue` says which of the two the wearer is, which
    /// otherwise takes a tap on the controls page.
    static var isMineSwapped: Bool? {
        switch value(after: "-rekkert-demo-watch-mine") {
        case "orange": true
        case "blue": false
        default: nil
        }
    }

    /// `-rekkert-demo-watch-join CODE` opens the join sheet with the code already in it and
    /// submits, which is the watch counterpart of the phone's `-rekkert-share-join`. `simctl`
    /// cannot tap, so it is the only way the wrist's half of a join gets exercised.
    static var joinCode: String? { value(after: "-rekkert-demo-watch-join") }

    /// `-rekkert-demo-watch-link reconnecting|down` puts the scoreboard's notice up, which
    /// otherwise takes somebody else's match and a phone walking away with it.
    static var link: String? { value(after: "-rekkert-demo-watch-link") }

    static var look: Look? { value(after: "-rekkert-demo-look").flatMap(Look.init(rawValue:)) }

    /// `-rekkert-demo-paired` shows the wrist's iPhone as connected on the start screen and the
    /// settings page, which otherwise takes a booted phone paired to the watch, and that phone
    /// wakes in the background, keeps the match it is sent and hands it to the next launch.
    static var paired: Bool { ProcessInfo.processInfo.arguments.contains("-rekkert-demo-paired") }

    /// `-rekkert-demo-watch-layout stacked` and `-rekkert-demo-watch-serve boxes`.
    static var watchLayout: String? { value(after: "-rekkert-demo-watch-layout") }
    static var watchServe: String? { value(after: "-rekkert-demo-watch-serve") }

    /// `-rekkert-demo-watch-me ⟨player name | a | b⟩` says who the wearer is, which otherwise
    /// takes a tap on the settings page.
    static var me: String? { value(after: "-rekkert-demo-watch-me") }

    /// `-rekkert-demo-watch-hosting 3/8` pretends the wrist is sharing with that many on, for
    /// the start screen and the settings page, which otherwise takes a host and guests.
    static var hosting: (count: Int, limit: Int)? {
        guard let parts = value(after: "-rekkert-demo-watch-hosting")?.split(separator: "/"), parts.count == 2,
              let count = Int(parts[0]), let limit = Int(parts[1]) else { return nil }
        return (count, limit)
    }

    /// `-rekkert-demo-watch-guest Eve` puts up the start screen of a guest waiting on Eve's
    /// sharing for the next match.
    static var guestOf: String? { value(after: "-rekkert-demo-watch-guest") }

    static var tapAnywhere: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-tap-anywhere")
    }

    static var healthExplainer: Bool {
        ProcessInfo.processInfo.arguments.contains("-rekkert-demo-health-explainer")
    }

    private static func value(after flag: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }
}
#endif
