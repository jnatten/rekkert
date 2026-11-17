import Foundation

/// Home's workout rows, worded once for either look.
extension WorkoutController {
    var homeTitle: String {
        if isTracking { return "Stop the workout" }
        return isStarting ? "Starting a workout…" : "Start a workout"
    }

    var homeSubtitle: String {
        switch (isTracking, isPaused) {
        case (false, _): isStarting ? "Waiting for your Apple Watch" : "On your Apple Watch"
        case (true, false): "Running on your Apple Watch"
        case (true, true): "Paused on your Apple Watch"
        }
    }

    var homeSymbol: String { isTracking ? "stop.circle" : "figure.tennis" }

    var holdTitle: String { isPaused ? "Pick it back up" : "Hold the workout" }

    var holdSubtitle: String {
        isPaused
            ? "The clock is stopped and nothing is being collected"
            : "For a break that should not count towards it"
    }

    var holdSymbol: String { isPaused ? "play.circle" : "pause.circle" }

    var homeFooter: String {
        failure ?? "Records your heart rate and energy on your Apple Watch and saves it to Apple Health as tennis, the nearest thing Apple Health has to padel. It runs on its own: start it when you walk on, stop it when you walk off, and play as many matches in between as you like. Settings can have it start and stop with the match instead."
    }

    func toggleHold() {
        isPaused ? resume() : pause()
    }

    func startOrStop() {
        isTracking ? stop() : start()
    }
}
