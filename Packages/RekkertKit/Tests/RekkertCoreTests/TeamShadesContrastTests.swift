import Testing
@testable import RekkertCore

@Suite("Team colours read in every light")
struct TeamShadesContrastTests {
    private let black = TeamShades.RGB(hex: 0x000000)

    @Test func thereIsAPairForEveryCourtIndex() {
        #expect(TeamShades.pairs.count == 8)
    }

    @Test(arguments: 0 ..< 8)
    func namesAndDigitsReadOnEveryShade(court: Int) {
        let pair = TeamShades.pairs[court]
        for shade in [pair.a, pair.b] {
            for fill in [shade.light, shade.dark] {
                #expect(TeamShades.contrast(shade.ink, fill) >= 4.5, "court \(court): ink on \(fill)")
            }
        }
    }

    @Test(arguments: 0 ..< 8)
    func blackoutNamesReadOnBlack(court: Int) {
        let pair = TeamShades.pairs[court]
        for shade in [pair.a, pair.b] {
            #expect(TeamShades.contrast(shade.blackoutInk, black) >= 4.5, "court \(court): \(shade.blackoutInk)")
        }
    }

    @Test(arguments: 0 ..< 8)
    func aPairDiffersInLightnessNotOnlyHue(court: Int) {
        let pair = TeamShades.pairs[court]
        #expect(TeamShades.contrast(pair.a.light, pair.b.light) >= 1.25)
        #expect(TeamShades.contrast(pair.a.dark, pair.b.dark) >= 1.25)
    }

    @Test func theFirstTwoCourtsAreTheOnesDrawn() {
        let first = TeamShades.pairs[0]
        #expect(first.a.light == TeamShades.RGB(hex: 0x0A56D0))
        #expect(first.b.light == TeamShades.RGB(hex: 0xC24E08))
        #expect(first.a.blackoutInk == TeamShades.RGB(hex: 0x3D7FF0))
        #expect(first.b.blackoutInk == TeamShades.RGB(hex: 0xE0661A))
        let second = TeamShades.pairs[1]
        #expect(second.a.light == TeamShades.RGB(hex: 0x7233BC))
        #expect(second.b.light == TeamShades.RGB(hex: 0x1A7F37))
        for shade in [first.a, first.b, second.a, second.b] {
            #expect(shade.ink == TeamShades.RGB(hex: 0xFFFFFF))
            #expect(shade.light == shade.dark)
        }
    }

    @Test func contrastIsTheWCAGRatio() {
        let white = TeamShades.RGB(hex: 0xFFFFFF)
        #expect(abs(TeamShades.contrast(white, black) - 21) < 0.01)
        #expect(abs(TeamShades.contrast(black, white) - 21) < 0.01)
        #expect(TeamShades.contrast(white, white) == 1)
    }
}
