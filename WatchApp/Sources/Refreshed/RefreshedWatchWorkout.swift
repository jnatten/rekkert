import RekkertCore
import SwiftUI
import WatchKit

/// Starting, holding and stopping the workout, as glass rows. Absent where Health is not.
struct RefreshedWatchWorkoutRows: View {
    @Environment(AppModel.self) private var model
    var alignment: Alignment = .leading

    var body: some View {
        if model.workout.isAvailable {
            VStack(spacing: 6) {
                if model.workout.isTracking {
                    WatchGlassRow(
                        model.workout.isPaused ? "Resume workout" : "Pause workout",
                        systemImage: model.workout.isPaused ? "play.circle" : "pause.circle",
                        alignment: alignment,
                        action: toggleHold
                    )
                }
                WatchGlassRow(
                    model.workout.isTracking ? "Stop workout" : "Start workout",
                    systemImage: model.workout.isTracking ? "stop.circle" : "figure.tennis",
                    tint: model.workout.isTracking ? .pink : nil,
                    alignment: alignment,
                    action: toggle
                )
                if let line = RefreshedWatchWorkoutToggle.line(model.workout) {
                    Text(line)
                        .watchFont(11, relativeTo: .caption2)
                        .foregroundStyle(GlassTheme.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    private func toggleHold() {
        if model.workout.isPaused {
            WKInterfaceDevice.current().play(.start)
            model.workout.resume()
        } else {
            WKInterfaceDevice.current().play(.stop)
            model.workout.pause()
        }
    }

    private func toggle() { RefreshedWatchWorkoutToggle.toggle(model.workout) }
}

/// Starting and stopping the workout, wherever the button for it is: the start screen and the
/// settings page say the same thing and do the same thing.
@MainActor
enum RefreshedWatchWorkoutToggle {
    static func toggle(_ workout: WorkoutController) {
        if workout.isTracking {
            WKInterfaceDevice.current().play(.stop)
            workout.stop()
        } else {
            workout.acknowledgeFailure()
            WKInterfaceDevice.current().play(.start)
            workout.start()
        }
    }

    /// Apple Health named beside every way to start one (spec 002), or why the last try failed.
    static func line(_ workout: WorkoutController) -> String? {
        if let failure = workout.failure { return failure }
        return workout.isTracking ? nil : "Saves to Apple Health"
    }
}

/// The workout following the match: counting down to its stop, or asking whether to.
struct RefreshedWatchWorkoutFollowCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let stopsAt = model.follower.stopsAt {
            VStack(spacing: 6) {
                HStack(spacing: 3) {
                    Text("Stopping workout in")
                    Text(timerInterval: Date.now ... max(.now, stopsAt), countsDown: true)
                        .monospacedDigit()
                }
                .watchFont(12, relativeTo: .caption2)
                .foregroundStyle(GlassTheme.secondary)
                keepGoing
            }
            .watchCard(padding: 8)
        } else if model.follower.isAskingToStop {
            VStack(spacing: 6) {
                Text("Stop the workout?")
                    .watchFont(13, weight: .semibold, relativeTo: .caption2)
                    .frame(maxWidth: .infinity)
                WatchGlassRow("Stop workout", systemImage: "stop.circle", tint: .pink, alignment: .center) {
                    WKInterfaceDevice.current().play(.stop)
                    model.follower.answerStop(true)
                }
                keepGoing
            }
            .watchCard(padding: 8)
        }
    }

    private var keepGoing: some View {
        WatchGlassRow("Keep going", systemImage: "figure.tennis", alignment: .center) {
            WKInterfaceDevice.current().play(.click)
            model.follower.keepGoing()
        }
    }
}

/// The workout on a page of its own, read in one look: nothing scrolls.
struct RefreshedWatchWorkoutPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            elapsed
            RefreshedWatchHeartRate()
            if let zones = model.workout.zones { zoneBar(zones) }
            figures
            Text("Saving to Apple Health")
                .watchFont(11, relativeTo: .caption2)
                .foregroundStyle(GlassTheme.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 4)
        .containerBackground(GlassTheme.background, for: .tabView)
    }

    @ViewBuilder
    private var elapsed: some View {
        Group {
            switch model.workout.clock {
            case .running(let from):
                Text(timerInterval: from ... .distantFuture, countsDown: false)
            case .paused(let at):
                Text(WorkoutFormat.duration(at))
            case nil:
                Text(verbatim: "0:00")
            }
        }
        .watchFont(28, weight: .semibold, design: .rounded, relativeTo: .title2)
        .monospacedDigit()
        .foregroundStyle(model.workout.isPaused ? GlassTheme.secondary : .yellow)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityLabel(model.workout.isPaused ? "Workout time, paused" : "Workout time")
    }

    private func zoneBar(_ zones: HeartRateZones) -> some View {
        let current = model.workout.heartRate.map { zones.number(for: $0) }
        let times = model.workout.zoneTimes
        return VStack(alignment: .leading, spacing: 4) {
            GeometryReader { proxy in
                let widths = Self.widths(across: proxy.size.width, count: zones.count, times: times)
                HStack(spacing: Self.zoneGap) {
                    ForEach(1 ... zones.count, id: \.self) { number in
                        Capsule()
                            .fill(HeartRateZoneStyle.color(number, of: zones.count))
                            .opacity(number == current ? 1 : 0.3)
                            .frame(width: widths[number - 1])
                    }
                }
            }
            .frame(height: 6)

            HStack(spacing: 4) {
                Text(current.map { zoneLabel(zones, current: $0) } ?? " ")
                Spacer(minLength: 2)
                if let spent = times.first(where: { $0.zone == current })?.duration, spent > 0 {
                    Text(WorkoutFormat.duration(spent))
                        .monospacedDigit()
                }
            }
            .watchFont(11, relativeTo: .caption2)
            .foregroundStyle(GlassTheme.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }

    private static let zoneGap: CGFloat = 2

    /// Each zone as wide as the time gone into it, keeping a sliver so none reads as absent;
    /// equal widths where the watch keeps no tally.
    private static func widths(across total: CGFloat, count: Int, times: [HeartRateZoneTime]) -> [CGFloat] {
        let available = max(total - zoneGap * CGFloat(count - 1), 0)
        let equal = [CGFloat](repeating: available / CGFloat(count), count: count)
        let seconds = times.reduce(0) { $0 + $1.duration }
        let sliver = min(3, available / CGFloat(count))
        let spare = available - sliver * CGFloat(count)
        guard seconds > 0, spare > 0 else { return equal }
        return (1 ... count).map { number in
            let share = times.first { $0.zone == number }?.duration ?? 0
            return sliver + spare * CGFloat(share / seconds)
        }
    }

    private func zoneLabel(_ zones: HeartRateZones, current: Int) -> String {
        let range = WorkoutFormat.zoneRange(lower: zones.lowerBound(of: current), upper: zones.upperBound(of: current))
        return "Zone \(current) · \(range)"
    }

    @ViewBuilder
    private var figures: some View {
        VStack(spacing: 3) {
            if let energy = model.workout.activeEnergyKilocalories {
                if let total = model.workout.totalEnergyKilocalories {
                    figure("Active / Total", WorkoutFormat.energy(active: energy, total: total), systemImage: "flame.fill", tint: .orange)
                        .accessibilityLabel("\(Int(energy.rounded())) active, \(Int(total.rounded())) total kilocalories")
                } else {
                    figure("Active", WorkoutFormat.energy(energy), systemImage: "flame.fill", tint: .orange)
                }
            }
            if let average = model.workout.heartRateAverage {
                figure("Average", WorkoutFormat.beats(average), systemImage: "waveform.path.ecg", tint: .pink)
            }
            if let maximum = model.workout.heartRateMaximum {
                figure("Highest", WorkoutFormat.beats(maximum), systemImage: "arrow.up.heart.fill", tint: .pink)
            }
        }
    }

    private func figure(_ title: String, _ value: String, systemImage: String, tint: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .watchFont(10, relativeTo: .caption2)
                .foregroundStyle(tint)
                .frame(width: 14)
            Text(title)
                .watchFont(11, relativeTo: .caption2)
                .foregroundStyle(GlassTheme.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(value)
                .watchFont(13, weight: .semibold, design: .rounded, relativeTo: .caption2)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Dashes until the first reading lands; a pulsing heart while the workout runs.
struct RefreshedWatchHeartRate: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Image(systemName: "heart.fill")
                .watchFont(13, relativeTo: .caption2)
                .symbolEffect(.pulse, isActive: !model.workout.isPaused)
            Text(model.workout.heartRate.map { "\(Int($0.rounded()))" } ?? "––")
                .watchFont(28, weight: .semibold, design: .rounded, relativeTo: .title2)
                .monospacedDigit()
            Text("BPM")
                .watchFont(11, weight: .semibold, relativeTo: .caption2)
                .foregroundStyle(.pink.opacity(0.7))
        }
        .foregroundStyle(.pink)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            model.workout.heartRate.map { "\(Int($0.rounded())) beats per minute" }
                ?? "Heart rate, waiting for a reading"
        )
    }
}

struct RefreshedWatchHealthExplainer: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                AppleHealthMark()
                    .font(.footnote)
                Text("Rekkert works with Apple Health")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                Text("Workouts you start are saved to Apple Health. While one runs, Rekkert reads your heart rate and energy. Nothing leaves your watch and iPhone.")
                    .font(.footnote)
                    .foregroundStyle(GlassTheme.secondary)
                    .multilineTextAlignment(.center)
                    .watchCard(padding: 10)
                Button("Continue") { model.workout.answerExplainer(true) }
                    .watchPrimaryButton()
                WatchGlassRow("Not now", alignment: .center) {
                    model.workout.answerExplainer(false)
                }
            }
            .padding(.horizontal, 2)
        }
    }
}
