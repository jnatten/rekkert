#if DEBUG
import Foundation

extension AppModel {
    /// Opens what the demo switches ask Home to open, in either look.
    func openHomeDemos() {
        if DemoLaunch.openSettings {
            homePath = [.settings]
        }
        if DemoLaunch.openAppleHealth {
            homePath = [.settings, .appleHealth]
        }
        if DemoLaunch.scrollToAppleHealth {
            homePath = [.settings]
        }
        if DemoLaunch.healthExplainer {
            workout.pretendExplaining()
        }
        if DemoLaunch.openVoices {
            announcer.isEnabled = true
            homePath = [.settings, .voice]
        }
        if DemoLaunch.openWorkouts {
            homePath = [.workouts]
            if let index = DemoLaunch.openWorkoutRecord, workouts.indices.contains(index) {
                homePath.append(.workout(workouts[index]))
            }
        }
        if DemoLaunch.openPlayers {
            homePath = [.players]
            if let name = DemoLaunch.openPlayer { homePath.append(.player(.named(name))) }
        }
        if DemoLaunch.openHistory {
            homePath = [.list]
            if let index = DemoLaunch.openHistoryRecord, history.indices.contains(index) {
                homePath.append(.record(history[index].id))
            }
        }
    }
}
#endif
