import Foundation
import Testing
@testable import RekkertCore

@Suite("Which look a phone and its watch draw")
struct AppearancePreferenceTests {
    private let early = Date(timeIntervalSince1970: 1_000)
    private let late = Date(timeIntervalSince1970: 2_000)

    @Test func aFreshValueHasNotBeenChosen() {
        let fresh = AppearancePreference()
        #expect(fresh.revision == 0)
        #expect(!fresh.hasBeenSet)
        #expect(fresh.effectiveLook == Look.default)
    }

    @Test func anUnchosenValueFollowsTheDefaultWhateverItHolds() {
        let unchosen = AppearancePreference(look: .classic, revision: 0)
        #expect(unchosen.effectiveLook == .refreshed, "a phone that never chose gets the new look")
    }

    @Test func aPhoneThatChoseClassicKeepsIt() throws {
        let chosen = AppearancePreference().choosing(.classic, at: early)
        let saved = try JSONCoding.decoder.decode(AppearancePreference.self, from: JSONCoding.encoder.encode(chosen))
        #expect(saved.effectiveLook == .classic, "a choice made before the default moved outlasts the update")
    }

    @Test func choosingCountsUpAndIsWhatIsDrawn() {
        let first = AppearancePreference().choosing(.refreshed, at: early)
        #expect(first.revision == 1)
        #expect(first.hasBeenSet)
        #expect(first.effectiveLook == .refreshed)

        let second = first.choosing(.classic, at: late)
        #expect(second.revision == 2)
        #expect(second.effectiveLook == .classic)

        let again = second.choosing(.classic, at: late)
        #expect(again.revision == 3, "a choice is absolute, so making it again is still a choice")
        #expect(again.look == .classic)
    }

    @Test func theHigherRevisionWinsEitherWayRound() {
        let older = AppearancePreference().choosing(.refreshed, at: late)
        let newer = older.choosing(.classic, at: early)
        #expect(older.adopting(newer) == newer)
        #expect(newer.adopting(older) == newer)
    }

    @Test func aTieGoesToTheLaterChoice() {
        let one = AppearancePreference(look: .classic, revision: 4, updatedAt: early)
        let other = AppearancePreference(look: .refreshed, revision: 4, updatedAt: late)
        #expect(one.adopting(other) == other)
        #expect(other.adopting(one) == other)
    }

    @Test func aDuplicateChangesNothing() {
        let chosen = AppearancePreference().choosing(.refreshed, at: early)
        #expect(chosen.adopting(chosen) == chosen)
    }

    @Test func itRoundTrips() throws {
        let chosen = AppearancePreference().choosing(.refreshed, at: late)
        let data = try JSONCoding.encoder.encode(chosen)
        #expect(try JSONCoding.decoder.decode(AppearancePreference.self, from: data) == chosen)
    }

    @Test func missingFieldsReadAsNeverChosen() throws {
        let decoded = try JSONCoding.decoder.decode(AppearancePreference.self, from: Data(#"{"look":"refreshed"}"#.utf8))
        #expect(decoded.revision == 0)
        #expect(decoded.updatedAt == .distantPast)
        #expect(decoded.effectiveLook == Look.default)
    }

    @Test func anUnknownLookInsideReadsAsClassic() throws {
        let decoded = try JSONCoding.decoder.decode(
            AppearancePreference.self, from: Data(#"{"look":"sparkly","revision":3}"#.utf8)
        )
        #expect(decoded.look == .classic)
        #expect(decoded.revision == 3)
    }

    // MARK: - On disk

    private func scratch() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appending(path: "appearance-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    @Test func aMissingFileReadsAsNeverChosen() throws {
        let store = SessionStore(directory: try scratch())
        #expect(store.loadAppearance() == AppearancePreference())
    }

    @Test func anUnreadableFileReadsAsNeverChosen() throws {
        let directory = try scratch()
        try Data("not json".utf8).write(to: directory.appending(path: "appearance.json"))
        #expect(SessionStore(directory: directory).loadAppearance() == AppearancePreference())
    }

    @Test func aSavedChoiceComesBack() throws {
        let directory = try scratch()
        let chosen = AppearancePreference().choosing(.refreshed, at: late)
        try SessionStore(directory: directory).save(chosen)
        #expect(SessionStore(directory: directory).loadAppearance() == chosen)
    }
}
