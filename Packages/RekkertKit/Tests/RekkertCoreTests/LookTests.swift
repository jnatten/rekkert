import Foundation
import Testing
@testable import RekkertCore

@Suite("The look")
struct LookTests {
    @Test func rawValuesAreStable() {
        #expect(Look.classic.rawValue == "classic")
        #expect(Look.refreshed.rawValue == "refreshed")
    }

    @Test func anUnknownLookReadsAsClassic() throws {
        let look = try JSONDecoder().decode(Look.self, from: Data("\"sparkly\"".utf8))
        #expect(look == .classic)
    }

    @Test func aKnownLookRoundTrips() throws {
        for look in Look.allCases {
            let data = try JSONEncoder().encode(look)
            #expect(try JSONDecoder().decode(Look.self, from: data) == look)
        }
    }

    @Test func classicIsTheDefaultWhileTheNewLookIsBuilt() {
        #expect(Look.default == .classic)
    }
}
