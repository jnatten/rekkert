import Foundation
import RekkertCore
import Testing
@testable import RekkertSync

@Suite("The look stays between a phone and its own watch")
struct AppearanceScopeTests {
    private let chosen = AppearancePreference().choosing(.refreshed, at: Date(timeIntervalSince1970: 5_000))

    @Test func itIsNeverCarriedToSomebodyElsesPhone() {
        #expect(!FanOutTransport.Scope.sharedSession.carries(.appearance(chosen)))
    }

    @Test func itIsCarriedToYourOwnWatch() {
        #expect(FanOutTransport.Scope.pairedDevice.carries(.appearance(chosen)))
    }
}
