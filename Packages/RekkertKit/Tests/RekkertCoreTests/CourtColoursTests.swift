import Foundation
import Testing
@testable import RekkertCore

@Suite("A court's own colours")
struct CourtColoursTests {
    @Test func aCourtTurnsAgainstTheWholeMatch() {
        let plain = DisplayPreferences()
        #expect(!plain.isSwapped(court: 1))
        #expect(plain.setting(court: 1, swapped: true).isSwapped(court: 1))
        #expect(!plain.setting(court: 1, swapped: true).isSwapped(court: 0), "the other courts stay as they were")

        let phoneSwapped = plain.setting(colorsSwapped: true)
        #expect(phoneSwapped.isSwapped(court: 1))
        #expect(!phoneSwapped.setting(court: 1, swapped: true).isSwapped(court: 1), "a court the watch turned reads the other way from the rest")
        #expect(phoneSwapped.setting(court: 1, swapped: true).isSwapped(court: 0))
    }

    @Test func theBlueSideFollowsTheCourt() {
        let swapped = DisplayPreferences().setting(court: 2, swapped: true)
        #expect(swapped.blueSide(court: 2) == .b)
        #expect(swapped.blueSide(court: 0) == .a)
        #expect(swapped.blueSide == swapped.blueSide(court: 0))
        #expect(DisplayPreferences().setting(court: 0, swapped: true).blueSide == .b, "a single court is court 0")
    }

    @Test func theCourtsAreKeptTidy() {
        let display = DisplayPreferences()
            .setting(court: 3, swapped: true)
            .setting(court: 1, swapped: true)
            .setting(court: 3, swapped: true)
            .setting(court: -1, swapped: true)
        #expect(display.swappedCourts == [1, 3])
        #expect(display.revision == 4, "every press is a revision, even one that changes nothing")
        #expect(display.setting(court: 1, swapped: false).swappedCourts == [3])
    }

    @Test func theOtherSettersKeepTheCourts() {
        let display = DisplayPreferences().setting(court: 1, swapped: true)
        #expect(display.setting(mirrored: true).swappedCourts == [1])
        #expect(display.setting(colorsSwapped: true).swappedCourts == [1])
    }

    @Test func aSwappedCourtIsNotTheDefaultAndANewMatchClearsIt() {
        let display = DisplayPreferences().setting(court: 1, swapped: true)
        #expect(!display.isDefault)
        let reset = display.reset()
        #expect(reset.isDefault)
        #expect(reset.swappedCourts.isEmpty)
        #expect(reset.revision == display.revision + 1)
    }

    @Test func noCourtsAreWrittenUntilOneIsSwapped() throws {
        let plain = try JSONSerialization.jsonObject(with: JSONCoding.encoder.encode(DisplayPreferences().setting(mirrored: true))) as! [String: Any]
        #expect(plain["swappedCourts"] == nil)
        let swapped = try JSONSerialization.jsonObject(with: JSONCoding.encoder.encode(DisplayPreferences().setting(court: 2, swapped: true))) as! [String: Any]
        #expect(swapped["swappedCourts"] as? [Int] == [2])
    }

    @Test func aValueFromBeforeCourtsReadsWithNone() throws {
        let json = #"{"isMirrored":true,"areColorsSwapped":true,"revision":3,"updatedAt":0}"#
        let display = try JSONCoding.decoder.decode(DisplayPreferences.self, from: Data(json.utf8))
        #expect(display.swappedCourts.isEmpty)
        #expect(display.areColorsSwapped)
        #expect(display.revision == 3)
    }

    @Test func theNewerRevisionBringsItsCourts() {
        let phone = DisplayPreferences().setting(court: 1, swapped: true, at: Date(timeIntervalSince1970: 1_000))
        let watch = phone.setting(court: 2, swapped: true, at: Date(timeIntervalSince1970: 990))
        #expect(phone.adopting(watch).swappedCourts == [1, 2])
        #expect(watch.adopting(phone).swappedCourts == [1, 2])

        let tiedEarly = DisplayPreferences().setting(court: 1, swapped: true, at: Date(timeIntervalSince1970: 1_000))
        let tiedLate = DisplayPreferences().setting(court: 2, swapped: true, at: Date(timeIntervalSince1970: 1_001))
        #expect(tiedEarly.adopting(tiedLate).swappedCourts == [2])
        #expect(tiedLate.adopting(tiedEarly).swappedCourts == [2], "both settle on the same one")
    }
}
