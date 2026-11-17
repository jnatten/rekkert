import RekkertCore
import SwiftUI

extension EnvironmentValues {
    @Entry var look: Look = .classic
}

/// Draws one of two views by the look in the environment.
struct LookSwitch<Classic: View, Refreshed: View>: View {
    @Environment(\.look) private var look
    private let classic: () -> Classic
    private let refreshed: () -> Refreshed

    init(@ViewBuilder classic: @escaping () -> Classic, @ViewBuilder refreshed: @escaping () -> Refreshed) {
        self.classic = classic
        self.refreshed = refreshed
    }

    var body: some View {
        switch look {
        case .classic: classic()
        case .refreshed: refreshed()
        }
    }
}
