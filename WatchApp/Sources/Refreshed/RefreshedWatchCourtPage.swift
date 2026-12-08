import RekkertCore
import RekkertSync
import SwiftUI
import WatchKit

/// The court in the new look: the match's actions one page up, the score, and the court's
/// own settings one page down. It comes back to the score whenever it is looked at again.
struct RefreshedWatchCourtPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.refreshedPalette) private var base
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    var round = 0
    let court: Int
    var onShowWorkout: (() -> Void)?
    /// Whether the deck is on this court. A court left for another opens on its score again.
    var isShown = true
    @State private var page = RefreshedWatchCourtPage.startPage

    private var watchBoard: WatchBoard { WatchBoard(model: model, round: round, court: court) }
    private var palette: RefreshedPalette { base.court(court) }

    var body: some View {
        content
            .containerBackground(GlassTheme.background, for: .tabView)
            .environment(\.refreshedPalette, palette)
            .environment(\.nearTeam, watchBoard.nearTeam)
    }

    @ViewBuilder
    private var content: some View {
        if let snapshot = watchBoard.snapshot {
            TabView(selection: $page) {
                RefreshedWatchMatchActions(returnToScore: returnToScore)
                    .tag(-1)
                RefreshedWatchScoreboard(board: watchBoard, snapshot: snapshot, onShowWorkout: onShowWorkout)
                    .tag(0)
                RefreshedWatchCourtControls(board: watchBoard, snapshot: snapshot, returnToScore: returnToScore)
                    .tag(1)
            }
            .tabViewStyle(.verticalPage)
            .onChange(of: round) { page = 0 }
            .onChange(of: scenePhase) { if scenePhase != .active { page = 0 } }
            .onChange(of: isLuminanceReduced) { if isLuminanceReduced { page = 0 } }
            .onChange(of: isShown) { if !isShown { page = 0 } }
        } else {
            ProgressView()
        }
    }

    private func returnToScore() { page = 0 }

    private static var startPage: Int {
        #if DEBUG
        switch WatchDemoLaunch.page {
        case "controls": 1
        case "actions": -1
        default: 0
        }
        #else
        0
        #endif
    }
}

private struct RefreshedWatchScoreboard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.refreshedPalette) private var palette
    let board: WatchBoard
    let snapshot: ScoreboardSnapshot
    let onShowWorkout: (() -> Void)?

    private var layout: ScoreboardLayout { board.layout(snapshot) }
    private var tapsAnywhere: Bool { board.tapsAnywhere }
    private var isStacked: Bool { model.sides.boardLayout == .stacked }
    private var showsServiceBoxes: Bool { model.sides.serveStyle == .serviceBoxes }
    private var near: TeamSide { board.nearTeam }

    var body: some View {
        if tapsAnywhere {
            page
                .contentShape(.rect)
                .onTapGesture(count: 2) { scoreAnywhere(near.other) }
                .onTapGesture { scoreAnywhere(near) }
                .onLongPressGesture(perform: board.undo)
        } else {
            page
        }
    }

    private func scoreAnywhere(_ side: TeamSide) {
        if !snapshot.isLocked { board.score(side) }
    }

    private var page: some View {
        VStack(spacing: 4) {
            header
            panels
                .frame(maxHeight: .infinity)
            if snapshot.isSuddenDeath { suddenDeath }
            footer
        }
        .padding(.horizontal, 2)
        .ignoresSafeArea(edges: .bottom)
    }

    /// The court's status always, the heart at its own width, and a warning only when the link
    /// is in trouble. When room runs short the status shortens first, and then the clock goes,
    /// because how the court stands is what the line is for.
    private var header: some View {
        HStack(spacing: 4) {
            if snapshot.courtLabel != nil {
                WatchCourtSwatch(index: snapshot.courtIndex)
            }
            heartRate
                .fixedSize()
                .layoutPriority(1)
            ViewThatFits(in: .horizontal) {
                trailing(snapshot.detail, clock: true)
                trailing(snapshot.compactDetail, clock: true)
                trailing(snapshot.compactDetail, clock: false)
            }
            .frame(maxWidth: .infinity)
            Color.clear.frame(width: 10, height: 0)
        }
        .watchFont(12, weight: .semibold, relativeTo: .caption2)
    }

    private func trailing(_ status: String, clock showsClock: Bool) -> some View {
        HStack(spacing: 4) {
            Text(status)
                .lineLimit(1)
                .minimumScaleFactor(showsClock ? 1 : 0.7)
                .foregroundStyle(snapshot.isSuddenDeath ? GlassTheme.tint(.friendly) : GlassTheme.secondary)
                .frame(maxWidth: .infinity)
            if let trouble = board.linkTrouble {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
                    .accessibilityLabel(trouble)
            }
            if showsClock { clock }
        }
    }

    /// Sized from a stand-in rather than from the timer, which would claim the width of the
    /// longest time its range allows.
    @ViewBuilder
    private var clock: some View {
        if let countdown = snapshot.countdown {
            Text(verbatim: "00:00").hidden()
                .overlay(alignment: .trailing) { RoundCountdownText(clock: countdown).fixedSize() }
        } else if let start = snapshot.clockStart {
            Text(verbatim: Date().timeIntervalSince(start) >= 3600 ? "0:00:00" : "00:00").hidden()
                .overlay(alignment: .trailing) {
                    ElapsedClockText(start: start).fixedSize()
                        .foregroundStyle(GlassTheme.secondary)
                }
        }
    }

    @ViewBuilder
    private var heartRate: some View {
        if model.workout.isTracking {
            Button { onShowWorkout?() } label: {
                HStack(spacing: 2) {
                    Image(systemName: model.workout.isPaused ? "pause.fill" : "heart.fill")
                        .symbolEffect(.pulse, isActive: !model.workout.isPaused)
                    if let beats = model.workout.heartRate {
                        Text("\(Int(beats.rounded()))").monospacedDigit()
                    } else if !model.workout.isPaused {
                        Text(verbatim: "––")
                    }
                }
                .watchFont(11, weight: .semibold, relativeTo: .caption2)
                .foregroundStyle(model.workout.isPaused ? GlassTheme.secondary : .pink)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .glassSurface(in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(onShowWorkout == nil)
            .accessibilityLabel(
                model.workout.isPaused
                    ? "Workout paused"
                    : model.workout.heartRate.map { "Workout running, \(Int($0.rounded())) beats per minute" }
                        ?? "Workout running"
            )
            .accessibilityHint("Opens the workout")
        }
    }

    @ViewBuilder
    private var panels: some View {
        let group = Group {
            if isStacked {
                VStack(spacing: 4) {
                    panel(near.other, .top)
                    panel(near, .bottom)
                }
            } else {
                HStack(spacing: 4) {
                    panel(layout.order[0], .left)
                    panel(layout.order[1], .right)
                }
            }
        }
        if tapsAnywhere {
            group
                .accessibilityElement(children: .combine)
                .accessibilityAction(named: "Point to \(snapshot.teamNames[near])") { scoreAnywhere(near) }
                .accessibilityAction(named: "Point to \(snapshot.teamNames[near.other])") { scoreAnywhere(near.other) }
                .accessibilityAction(named: "Undo", board.undo)
        } else {
            group
        }
    }

    private func panel(_ side: TeamSide, _ placement: ServiceBoxes.Placement) -> some View {
        RefreshedWatchPanel(
            side: side,
            snapshot: snapshot,
            placement: placement,
            showsServiceBoxes: showsServiceBoxes,
            takesTaps: !tapsAnywhere && model.store.canScore,
            onTap: { board.score(side) },
            onUndo: board.undo
        )
    }

    private var suddenDeath: some View {
        HStack(spacing: 4) {
            Text("Receivers pick")
                .watchFont(12, weight: .semibold, relativeTo: .caption2)
                .foregroundStyle(GlassTheme.tint(.friendly))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Spacer(minLength: 0)
            serveSideButton("Right", court: .deuce)
            serveSideButton("Left", court: .ad)
        }
        .padding(.leading, 6)
        .disabled(!model.store.canScore)
    }

    private func serveSideButton(_ title: String, court: ServeCourt) -> some View {
        let chosen = snapshot.suddenDeathCourt == court
        return Button(title) { board.chooseServeSide(court) }
            .buttonStyle(.plain)
            .watchFont(12, weight: .semibold, relativeTo: .caption2)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(chosen ? .black : GlassTheme.text)
            .padding(.horizontal, 8)
            .frame(minHeight: 28)
            .fixedSize()
            .background(chosen ? GlassTheme.tint(.friendly) : .clear, in: Capsule())
            .glassSurface(in: Capsule())
            .contentShape(Capsule())
    }

    @ViewBuilder
    private var footer: some View {
        if !tapsAnywhere || snapshot.games != nil {
            HStack(spacing: 6) {
                if !tapsAnywhere { undoButton }
                Spacer(minLength: 0)
                if let games = snapshot.games { gamesCapsule(games) }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
        }
    }

    private var undoButton: some View {
        Button(action: board.undo) {
            Image(systemName: "arrow.uturn.backward")
                .watchFont(14, weight: .semibold, relativeTo: .footnote)
                .foregroundStyle(GlassTheme.text)
                .frame(width: 32, height: 32)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassSurface(in: Circle())
        .opacity(board.canUndo ? 1 : 0.35)
        .disabled(!board.canUndo)
        .accessibilityLabel("Undo")
    }

    private func gamesCapsule(_ games: BySide<Int>) -> some View {
        let order = isStacked ? [near, near.other] : layout.order
        return ViewThatFits(in: .horizontal) {
            gamesLine(games, order: order)
            ScrollView(.horizontal) { gamesLine(games, order: order) }
                .scrollIndicators(.hidden)
                .defaultScrollAnchor(.trailing)
        }
        .watchFont(14, weight: .semibold, design: .rounded, relativeTo: .footnote)
        .monospacedDigit()
        .lineLimit(1)
        .padding(.horizontal, 10)
        .frame(minHeight: 28)
        .glassSurface(in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(gamesSpoken(games, order: order))
    }

    private func gamesLine(_ games: BySide<Int>, order: [TeamSide]) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(snapshot.completedSets.enumerated()), id: \.offset) { _, set in
                Text("\(set.games[order[0]])–\(set.games[order[1]])")
                    .foregroundStyle(GlassTheme.secondary)
            }
            HStack(spacing: 3) {
                Circle().fill(palette.color(order[0])).frame(width: 6, height: 6)
                Text("\(games[order[0]])–")
                Circle().fill(palette.color(order[1])).frame(width: 6, height: 6)
                Text("\(games[order[1]])")
            }
        }
        .fixedSize()
    }

    private func gamesSpoken(_ games: BySide<Int>, order: [TeamSide]) -> String {
        let sets = snapshot.completedSets.map { "\($0.games[order[0]])–\($0.games[order[1]])" }
        let now = "Games \(snapshot.teamNames[order[0]]) \(games[order[0]]), \(snapshot.teamNames[order[1]]) \(games[order[1]])"
        return sets.isEmpty ? now : "Sets \(sets.joined(separator: ", ")). \(now)"
    }
}

/// One team's half on the wrist. The digits are sized from the room the case gives them.
/// Nothing on it animates, as on the classic board (bug shared-guest-half-board).
struct RefreshedWatchPanel: View {
    @Environment(\.refreshedPalette) private var palette
    @Environment(\.nearTeam) private var nearTeam
    let side: TeamSide
    let snapshot: ScoreboardSnapshot
    let placement: ServiceBoxes.Placement
    var showsServiceBoxes = false
    var takesTaps = true
    let onTap: () -> Void
    let onUndo: () -> Void

    private var isServing: Bool { snapshot.serving == side }
    private var teamName: String { snapshot.teamNames[side] }
    private var score: String { snapshot.primary[side] }
    private var isEnabled: Bool { !snapshot.isLocked }
    private var isStacked: Bool { placement == .top || placement == .bottom }

    private var namedServer: String? {
        guard isServing, let player = snapshot.servingPlayer, player != teamName else { return nil }
        return player
    }

    private var fromAcrossTheNet: Bool {
        switch placement {
        case .top: true
        case .bottom: false
        case .left, .right: side != nearTeam
        }
    }

    private var showsChip: Bool {
        isServing && (namedServer != nil || (!showsServiceBoxes && snapshot.servingCourt != nil))
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 16, style: .continuous) }

    var body: some View {
        control
            .accessibilityLabel(teamName)
            .accessibilityValue(isServing ? "\(score), \(snapshot.servingPlayer.map { "\($0) serving" } ?? "serving")" : score)
            .accessibilityHint(takesTaps ? (isEnabled ? "Double tap to add a point" : "Scoring is closed") : "")
            .accessibilityActions {
                if takesTaps { Button("Undo", action: onUndo) }
            }
    }

    @ViewBuilder
    private var control: some View {
        if takesTaps {
            Button(action: onTap) { face }
                .buttonStyle(.plain)
                .disabled(!isEnabled)
                .onLongPressGesture(perform: onUndo)
        } else {
            face
        }
    }

    private var face: some View {
        ZStack {
            shape.fill(palette.color(side))
            if isStacked { stackedFace } else { sideBySideFace }
        }
        .contentShape(shape)
        .opacity(isEnabled ? 1 : 0.55)
    }

    private var sideBySideFace: some View {
        VStack(spacing: 2) {
            name
            chip.frame(height: 18)
            scoreRegion
                .background { boxes }
        }
        .padding(.top, 6)
        .padding(.horizontal, 4)
        .padding(.bottom, 4)
    }

    /// One above the other the halves are short, so the names take one side and the score
    /// the other rather than a row of the height above it.
    private var stackedFace: some View {
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 3) {
                name
                if showsChip { chip }
            }
            .padding(.leading, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            scoreRegion
        }
        .padding(4)
        .background { boxes.padding(4) }
    }

    @ViewBuilder
    private var boxes: some View {
        if showsServiceBoxes {
            WatchServiceBoxes(
                court: isServing ? snapshot.servingCourt : nil,
                placement: placement,
                server: snapshot.servingPlayer
            )
        }
    }

    private var name: some View {
        HStack(spacing: 4) {
            if isServing {
                Circle().fill(.white).frame(width: 5, height: 5)
                    .accessibilityHidden(true)
            }
            Text(teamName)
                .watchFont(13, weight: .semibold, relativeTo: .caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .foregroundStyle(palette.ink(side))
    }

    @ViewBuilder
    private var chip: some View {
        if showsChip {
            ServerChip(
                name: namedServer,
                court: isServing ? snapshot.servingCourt : nil,
                fromAcrossTheNet: fromAcrossTheNet,
                showsBadge: !showsServiceBoxes,
                compact: true
            )
        } else {
            Color.clear
        }
    }

    private var scoreRegion: some View {
        GeometryReader { geometry in
            let digits = Self.digits(for: geometry.size)
            Text(score)
                .font(GlassTheme.scoreFont(size: digits))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .foregroundStyle(.white)
                .frame(width: geometry.size.width, height: digits * 1.2)
                .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    /// Two digits as wide as the half allows, and no taller than its room: the width is the
    /// case's, so a bigger watch gets bigger numbers.
    static func digits(for size: CGSize) -> CGFloat {
        max(20, min(size.width / 1.2, size.height * 1.25))
    }
}

/// A team's half as its two service boxes, scaled for the wrist: the lit box framed, its
/// partner sunk, both outlined when the team is not serving. `ServiceBoxes.lit` picks the box.
struct WatchServiceBoxes: View {
    let court: ServeCourt?
    let placement: ServiceBoxes.Placement
    var server: String?

    private enum Cell {
        case lit, sunk, idle
    }

    var body: some View {
        GeometryReader { geometry in
            let short = min(geometry.size.width, geometry.size.height)
            let frame = max(2.5, short * 0.05)
            let radius = min(10, short * 0.3)
            let lit = ServiceBoxes.lit(court: court, placement: placement)
            let stacked = placement == .left || placement == .right
            let layout = stacked ? AnyLayout(VStackLayout(spacing: 3)) : AnyLayout(HStackLayout(spacing: 3))
            layout {
                cell(state(lit, .first), first: true, stacked: stacked, radius: radius, frame: frame)
                cell(state(lit, .second), first: false, stacked: stacked, radius: radius, frame: frame)
            }
        }
        .accessibilityElement()
        .accessibilityHidden(court == nil)
        .accessibilityLabel(court.map { "\(server.map { "\($0) serving" } ?? "Serving") from the \($0.displayName.lowercased()) court" } ?? "")
    }

    private func state(_ lit: ServiceBoxes.Box?, _ box: ServiceBoxes.Box) -> Cell {
        guard let lit else { return .idle }
        return lit == box ? .lit : .sunk
    }

    private func cell(_ state: Cell, first: Bool, stacked: Bool, radius: CGFloat, frame: CGFloat) -> some View {
        let inner = radius * 0.35
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: first ? radius : inner,
            bottomLeadingRadius: stacked ? (first ? inner : radius) : (first ? radius : inner),
            bottomTrailingRadius: first ? inner : radius,
            topTrailingRadius: stacked ? (first ? radius : inner) : (first ? inner : radius),
            style: .continuous
        )
        let fill: Color = state == .sunk ? .black.opacity(0.28) : .clear
        let edge: Color = switch state {
        case .lit: .white.opacity(0.95)
        case .sunk: .white.opacity(0.12)
        case .idle: .white.opacity(0.3)
        }
        return shape
            .fill(fill)
            .overlay(shape.strokeBorder(edge, lineWidth: state == .lit ? frame : 1))
    }
}
