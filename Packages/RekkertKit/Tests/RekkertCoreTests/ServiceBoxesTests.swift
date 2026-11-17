import Testing
@testable import RekkertCore

@Suite("Which service box is lit")
struct ServiceBoxesTests {
    /// The classic full screen's own answer, as `FullscreenScoreView.servesFromTheTop` gave it
    /// before the rule moved here.
    private func classicServesFromTheTop(side: TeamSide, court: ServeCourt, isMirrored: Bool) -> Bool {
        let order: [TeamSide] = isMirrored ? [.b, .a] : [.a, .b]
        return order.first == side ? court == .ad : court == .deuce
    }

    @Test(arguments: [TeamSide.a, .b], [ServeCourt.deuce, .ad])
    func sideBySideMatchesTheClassicFullScreen(side: TeamSide, court: ServeCourt) {
        for isMirrored in [false, true] {
            let order: [TeamSide] = isMirrored ? [.b, .a] : [.a, .b]
            let placement: ServiceBoxes.Placement = order.first == side ? .left : .right
            let lit = ServiceBoxes.lit(court: court, placement: placement)
            #expect(
                (lit == .first) == classicServesFromTheTop(side: side, court: court, isMirrored: isMirrored),
                "side \(side), \(court) court, mirrored \(isMirrored)"
            )
            #expect(lit != nil)
        }
    }

    @Test func theFarTeamsRightIsTheViewersLeft() {
        #expect(ServiceBoxes.lit(court: .deuce, placement: .top) == .first)
        #expect(ServiceBoxes.lit(court: .ad, placement: .top) == .second)
    }

    @Test func theNearTeamsRightIsTheViewersRight() {
        #expect(ServiceBoxes.lit(court: .deuce, placement: .bottom) == .second)
        #expect(ServiceBoxes.lit(court: .ad, placement: .bottom) == .first)
    }

    @Test func nothingIsLitForTheTeamNotServing() {
        for placement in [ServiceBoxes.Placement.left, .right, .top, .bottom] {
            #expect(ServiceBoxes.lit(court: nil, placement: placement) == nil)
        }
    }
}
