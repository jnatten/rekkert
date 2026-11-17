import Foundation
import Observation

/// How the full-screen board is drawn, kept on this phone alone: the watch has no full
/// screen, and the other phones on a shared match sit in their own light.
@MainActor
@Observable
final class FullscreenPreferences {
    /// Both halves black, the names in the team colours: white on black is what still reads
    /// on a phone propped up in the sun.
    var isBlackout: Bool {
        didSet {
            guard isBlackout != oldValue else { return }
            UserDefaults.standard.set(isBlackout, forKey: Self.blackoutKey)
        }
    }

    /// The serve drawn as the two service boxes rather than the small badge. The new look only.
    var showsServiceBoxes: Bool {
        didSet {
            guard showsServiceBoxes != oldValue else { return }
            UserDefaults.standard.set(showsServiceBoxes, forKey: Self.serviceBoxesKey)
        }
    }

    private static let blackoutKey = "fullscreenBlackout"
    private static let serviceBoxesKey = "showsServiceBoxes"

    init() {
        isBlackout = UserDefaults.standard.bool(forKey: Self.blackoutKey)
        showsServiceBoxes = UserDefaults.standard.bool(forKey: Self.serviceBoxesKey)
        #if DEBUG
        if DemoLaunch.serviceBoxes { showsServiceBoxes = true }
        #endif
    }
}
