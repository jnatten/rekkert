import Foundation
import Testing
@testable import RekkertCore

/// A buzz leaves nothing behind for a screenshot to catch, so the whole of the judgement is
/// here rather than on the wrist.
@Suite("Buzzing for a point")
struct HapticTests {
    private func preferences(
        _ mode: HapticMode,
        onlyOthers: Bool = false,
        strength: HapticStrength = .medium
    ) -> HapticPreferences {
        HapticPreferences(mode: mode, onlyWhenSomeoneElseScores: onlyOthers, strength: strength)
    }

    @Test func offSaysNothingWhoeverScored() {
        let off = preferences(.off)
        for team in TeamSide.allCases {
            for here in [true, false] {
                #expect(off.buzz(forTeam: team, mine: .a, scoredHere: here) == nil)
            }
        }
    }

    @Test func everyPointIsOneTapWhoeverWonIt() {
        let every = preferences(.everyPoint)
        #expect(every.buzz(forTeam: .a, mine: .a, scoredHere: false)?.taps == 1)
        #expect(every.buzz(forTeam: .b, mine: .a, scoredHere: false)?.taps == 1, "theirs too")
    }

    @Test func oneTapForYoursAndTwoForTheirs() {
        let byTeam = preferences(.byTeam)
        #expect(byTeam.buzz(forTeam: .a, mine: .a, scoredHere: false)?.taps == 1)
        #expect(byTeam.buzz(forTeam: .b, mine: .a, scoredHere: false)?.taps == 2)
    }

    /// Which team is yours is the wearer's own answer, so the same point reads differently on
    /// two wrists on opposite sides of the net.
    @Test func theSamePointReadsBothWaysOnTwoWrists() {
        let byTeam = preferences(.byTeam)
        #expect(byTeam.buzz(forTeam: .b, mine: .a, scoredHere: false)?.taps == 2)
        #expect(byTeam.buzz(forTeam: .b, mine: .b, scoredHere: false)?.taps == 1)
    }

    @Test func theFilterSkipsWhatThisDeviceScoredItself() {
        for mode in [HapticMode.everyPoint, .byTeam] {
            let filtered = preferences(mode, onlyOthers: true)
            #expect(filtered.buzz(forTeam: .a, mine: .a, scoredHere: true) == nil)
            #expect(filtered.buzz(forTeam: .b, mine: .a, scoredHere: true) == nil, "theirs too")
            #expect(filtered.buzz(forTeam: .a, mine: .a, scoredHere: false) != nil)
        }
    }

    /// The combination the two settings exist for: somebody else tapped it, and the wrist
    /// still wants telling which way it went.
    @Test func theFilterStillSaysWhichTeamItWas() {
        let filtered = preferences(.byTeam, onlyOthers: true)
        #expect(filtered.buzz(forTeam: .a, mine: .a, scoredHere: false)?.taps == 1)
        #expect(filtered.buzz(forTeam: .b, mine: .a, scoredHere: false)?.taps == 2)
    }

    @Test func withoutTheFilterYourOwnTapsCountToo() {
        let unfiltered = preferences(.everyPoint, onlyOthers: false)
        #expect(unfiltered.buzz(forTeam: .a, mine: .a, scoredHere: true)?.taps == 1)
    }

    @Test func theStrengthIsCarriedThrough() {
        for strength in HapticStrength.allCases {
            let chosen = preferences(.everyPoint, strength: strength)
            #expect(chosen.buzz(forTeam: .a, mine: .a, scoredHere: false)?.strength == strength)
        }
    }

    // MARK: - The value itself

    @Test func nothingBuzzesUntilSomebodyAsksForIt() {
        #expect(HapticPreferences().mode == .off)
        #expect(HapticPreferences().hasBeenSet == false)
    }

    @Test func settingOneLeavesTheOthersAlone() {
        let loud = HapticPreferences().setting(strength: .strong)
        let both = loud.setting(mode: .byTeam)

        #expect(both.strength == .strong, "the strength survives the mode")
        #expect(both.mode == .byTeam)
        #expect(both.onlyWhenSomeoneElseScores, "and the default filter is untouched")
        #expect(both.revision == 2, "each change is its own revision")
    }

    @Test func theNewerRevisionWinsWhicheverFieldChanged() {
        let mine = HapticPreferences().setting(mode: .everyPoint)
        let theirs = mine.setting(strength: .light)

        #expect(mine.adopting(theirs) == theirs)
        #expect(theirs.adopting(mine) == theirs, "and both devices settle on the same one")
    }

    /// The counter rather than the clock decides, so a press made a moment later on a device
    /// running behind is not thrown away.
    @Test func aChangeIsNotLostToATrailingClock() {
        let earlier = HapticPreferences().setting(mode: .byTeam, at: Date())
        let later = earlier.setting(strength: .strong, at: earlier.updatedAt - 60)

        #expect(earlier.adopting(later) == later)
    }

    @Test func aStoredValueFromBeforeTheBuzzExistedStillReads() throws {
        let legacy = #"{"revision":3}"#
        let decoded = try JSONCoding.decoder.decode(HapticPreferences.self, from: Data(legacy.utf8))

        #expect(decoded.mode == .off, "staying quiet until somebody asks")
        #expect(decoded.strength == .medium)
        #expect(decoded.onlyWhenSomeoneElseScores)
        #expect(decoded.tapAnywhere == false, "and the watch still scores with its buttons")
        #expect(decoded.workoutOnMatchStart == .off, "and no workout starts that nobody asked for")
        #expect(decoded.workoutOnMatchEnd == .off)
        #expect(decoded.revision == 3)
    }

    @Test func aTournamentPlayerIsFoundOnTheirOwnCourtOnly() {
        let players = (0 ..< 9).map { Player(name: "\($0)") }
        let id = players.map(\.id)
        let round = Round(index: 0, matches: [
            CourtMatch(courtIndex: 0, teams: BySide(a: [id[0], id[1]], b: [id[2], id[3]])),
            CourtMatch(courtIndex: 1, teams: BySide(a: [id[4], id[5]], b: [id[6], id[7]])),
        ], sitOuts: [id[8]])
        let tournament = Tournament(format: .americano, players: players, rounds: [round])

        #expect(tournament.side(of: id[6], round: 0, court: 1) == .b)
        #expect(tournament.side(of: id[6], round: 0, court: 0) == nil, "not their court")
        #expect(tournament.court(of: id[6], round: 0) == 1)
        #expect(tournament.court(of: id[8], round: 0) == nil, "sitting out")
    }

    @Test func whoYouArePassesThroughTheOtherSettings() throws {
        let me = Me(session: UUID(), player: PlayerID())
        let chosen = HapticPreferences().setting(mode: .byTeam).choosing(me: me)
        #expect(chosen.setting(strength: .strong).me == me)
        #expect(chosen.revision == 2)

        let decoded = try JSONCoding.decoder.decode(
            HapticPreferences.self, from: JSONCoding.encoder.encode(chosen)
        )
        #expect(decoded == chosen)
    }

    @Test func tappingAnywhereLeavesTheOtherSettingsAlone() throws {
        let me = Me(session: UUID(), player: PlayerID())
        let before = HapticPreferences().setting(mode: .byTeam, strength: .strong).choosing(me: me)
        let after = before.setting(tapAnywhere: true)

        #expect(after.tapAnywhere)
        #expect(after.mode == .byTeam)
        #expect(after.strength == .strong)
        #expect(after.me == me)
        #expect(after.revision == before.revision + 1)
        #expect(after.setting(mode: .off).tapAnywhere, "and later changes keep it")

        let decoded = try JSONCoding.decoder.decode(
            HapticPreferences.self, from: JSONCoding.encoder.encode(after)
        )
        #expect(decoded == after)
    }

    /// The phone was updated first and the switch flipped while the watch was still on a
    /// build that had never heard of it. The watch took the new revision, saved it without
    /// the field, and came back after its own update holding the same revision with the
    /// switch off.
    @Test func aCopySavedByABuildThatPredatesTappingAnywhereGivesWay() throws {
        let set = HapticPreferences().setting(mode: .byTeam).setting(tapAnywhere: true)
        let full = try JSONSerialization.jsonObject(with: JSONCoding.encoder.encode(set)) as! [String: Any]
        let before = ["mode", "onlyWhenSomeoneElseScores", "strength", "me", "revision", "updatedAt"]
        let phone = try decode(full.filter { before.contains($0.key) || $0.key == "tapAnywhere" })
        let watch = try decode(full.filter { before.contains($0.key) })
        #expect(watch.tapAnywhere == false)

        #expect(watch.adopting(phone).tapAnywhere, "the watch takes the one that carries it")
        #expect(phone.adopting(watch).tapAnywhere, "and the phone keeps it")
        #expect(watch.adopting(phone).mode == .byTeam)
    }

    @Test func theWorkoutCuesLeaveTheOtherSettingsAlone() throws {
        let me = Me(session: UUID(), player: PlayerID())
        let before = HapticPreferences().setting(mode: .byTeam, tapAnywhere: true).choosing(me: me)
        let after = before.setting(workoutOnMatchStart: .ask, workoutOnMatchEnd: .automatic)

        #expect(after.workoutOnMatchStart == .ask)
        #expect(after.workoutOnMatchEnd == .automatic)
        #expect(after.mode == .byTeam)
        #expect(after.tapAnywhere)
        #expect(after.me == me)
        #expect(after.revision == before.revision + 1)
        #expect(after.setting(mode: .off).workoutOnMatchEnd == .automatic, "and later changes keep them")

        let decoded = try JSONCoding.decoder.decode(
            HapticPreferences.self, from: JSONCoding.encoder.encode(after)
        )
        #expect(decoded == after)
    }

    /// An older watch keeps the schema number it was handed and drops the cues.
    @Test func aCopySavedByABuildThatPredatesTheWorkoutCuesGivesWay() throws {
        let set = HapticPreferences().setting(tapAnywhere: true).setting(workoutOnMatchStart: .automatic)
        let full = try JSONSerialization.jsonObject(with: JSONCoding.encoder.encode(set)) as! [String: Any]
        let phone = try decode(full)
        let watch = try decode(full.filter { !$0.key.hasPrefix("workout") })
        #expect(watch.workoutOnMatchStart == .off)
        #expect(watch.revision == phone.revision)

        #expect(watch.adopting(phone).workoutOnMatchStart == .automatic, "the watch takes the one that carries it")
        #expect(phone.adopting(watch).workoutOnMatchStart == .automatic, "and the phone keeps it")
        #expect(watch.adopting(phone).tapAnywhere)
    }

    @Test func aCueFromALaterBuildIsDroppedOnItsOwn() throws {
        let set = HapticPreferences().setting(mode: .byTeam, workoutOnMatchEnd: .ask)
        var json = try JSONSerialization.jsonObject(with: JSONCoding.encoder.encode(set)) as! [String: Any]
        json["workoutOnMatchStart"] = "whenTheBallIsHit"
        let decoded = try decode(json)

        #expect(decoded.workoutOnMatchStart == .off)
        #expect(decoded.workoutOnMatchEnd == .ask, "the one this build knows survives")
        #expect(decoded.mode == .byTeam, "and so does the buzz")
    }

    @Test func aTeamAsMePassesThroughTheOtherSettings() throws {
        let mine = MySide(session: UUID(), side: .b, name: "Kari")
        let chosen = HapticPreferences().setting(mode: .byTeam).choosing(side: mine)
        #expect(chosen.mySide == mine)
        #expect(chosen.setting(strength: .strong).mySide == mine, "a buzz change keeps it")
        #expect(chosen.revision == 2)

        let decoded = try JSONCoding.decoder.decode(HapticPreferences.self, from: JSONCoding.encoder.encode(chosen))
        #expect(decoded == chosen)
    }

    @Test func aPlayerAndATeamAreNeverBothMe() {
        let player = Me(session: UUID(), player: PlayerID())
        let team = MySide(session: UUID(), side: .a, name: nil)
        let asTeam = HapticPreferences().choosing(me: player).choosing(side: team)
        #expect(asTeam.me == nil)
        #expect(asTeam.mySide == team)
        let asPlayer = asTeam.choosing(me: player)
        #expect(asPlayer.mySide == nil)
        #expect(asPlayer.me == player)
    }

    @Test func aCopySavedBeforeATeamCouldBeMeStillReads() throws {
        let set = HapticPreferences().setting(mode: .byTeam, workoutOnMatchEnd: .ask)
        let full = try JSONSerialization.jsonObject(with: JSONCoding.encoder.encode(set)) as! [String: Any]
        #expect(full.keys.contains("mySide"), "always written, so its absence marks an older build")
        let older = try decode(full.filter { $0.key != "mySide" }.merging(["schema": 2]) { _, new in new })
        #expect(older.mySide == nil)
        #expect(older.mode == .byTeam)
        #expect(older.workoutOnMatchEnd == .ask)
    }

    /// An older watch keeps the schema number it was handed and drops the team.
    @Test func aCopySavedByABuildThatPredatesTeamsAsMeGivesWay() throws {
        let set = HapticPreferences().setting(mode: .byTeam).choosing(side: MySide(session: UUID(), side: .b, name: nil))
        let full = try JSONSerialization.jsonObject(with: JSONCoding.encoder.encode(set)) as! [String: Any]
        let phone = try decode(full)
        let watch = try decode(full.filter { $0.key != "mySide" })
        #expect(watch.mySide == nil)
        #expect(watch.revision == phone.revision)

        #expect(watch.adopting(phone).mySide?.side == .b, "the watch takes the one that carries it")
        #expect(phone.adopting(watch).mySide?.side == .b, "and the phone keeps it")
    }

    private func decode(_ json: [String: Any]) throws -> HapticPreferences {
        try JSONCoding.decoder.decode(HapticPreferences.self, from: JSONSerialization.data(withJSONObject: json))
    }
}
