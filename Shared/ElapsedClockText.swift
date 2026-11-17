import SwiftUI

/// How long the round on the board has been going. Counted by the system rather than by
/// a ticking `State`, which is what keeps it moving on a wrist that has dimmed — the same
/// reason the workout clock is drawn this way. It cannot be told to stop, and does not
/// need to be: a board that is over carries no start.
///
/// Clamped to now, because the start is the stamp the device that drew the round wrote,
/// and a device whose clock runs behind that one would otherwise be handed a future.
struct ElapsedClockText: View {
    let start: Date

    var body: some View {
        Text(timerInterval: min(start, Date()) ... .distantFuture, countsDown: false)
            .monospacedDigit()
            .foregroundStyle(.secondary)
    }
}
