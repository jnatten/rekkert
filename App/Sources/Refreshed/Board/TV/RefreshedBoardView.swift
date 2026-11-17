import RekkertCore
import SwiftUI

extension BoardMetrics {
    func text(_ points: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: points * unit, weight: weight)
    }

    func figures(_ points: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        GlassTheme.scoreFont(size: points * unit, weight: weight)
    }
}

/// The TV's board in the new look: always dark, laid out for 1080p and scaled from there.
struct RefreshedBoardView: View {
    @Environment(\.refreshedPalette) private var palette
    let board: TVBoard

    var body: some View {
        GeometryReader { geometry in
            let metrics = BoardMetrics(size: geometry.size)
            VStack(spacing: 24 * metrics.unit) {
                if board.content != .idle {
                    header(metrics)
                }
                content(metrics)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(metrics.margin)
            .foregroundStyle(GlassTheme.text)
        }
        .background(GlassTheme.background.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private func content(_ metrics: BoardMetrics) -> some View {
        switch board.content {
        case .idle:
            notice("sportscourt", title: "Rekkert", subtitle: "The score shows up here as soon as a match starts.", titleSize: 110, metrics: metrics)
        case .waiting:
            waiting(metrics)
        case .warmup:
            notice("figure.run", title: "Warming up", subtitle: "The score shows up here once the game starts.", metrics: metrics)
        case .match(let court):
            RefreshedBoardMatchView(board: board, court: court, metrics: metrics)
        case .courts(let courts):
            RefreshedBoardCourtsView(board: board, courts: courts, metrics: metrics)
        case .result(let result):
            self.result(result, metrics: metrics)
        }
    }

    private func header(_ metrics: BoardMetrics) -> some View {
        HStack(spacing: 20 * metrics.unit) {
            modeTile(metrics)
            Text(board.title == board.mode ? board.title : "\(board.mode) · \(board.title)")
                .font(metrics.text(44, .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Spacer(minLength: 24 * metrics.unit)
            status(metrics)
        }
    }

    private func modeTile(_ metrics: BoardMetrics) -> some View {
        let tint = GameMode.allCases.first { $0.symbol == board.symbol }.map(GlassTheme.tint) ?? GlassTheme.secondary
        let side = 68 * metrics.unit
        return Image(systemName: board.symbol)
            .font(metrics.text(32))
            .foregroundStyle(tint)
            .frame(width: side, height: side)
            .background(tint.opacity(0.2), in: .rect(cornerRadius: side * 0.3, style: .continuous))
    }

    /// What is being played and the clock, in one solid capsule.
    @ViewBuilder
    private func status(_ metrics: BoardMetrics) -> some View {
        let hasClock = board.countdown != nil || board.clockStart != nil
        if !board.detail.isEmpty || hasClock {
            HStack(spacing: 16 * metrics.unit) {
                if !board.detail.isEmpty {
                    Text(board.detail)
                        .foregroundStyle(isSuddenDeath ? GlassTheme.tint(.friendly) : GlassTheme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                if !board.detail.isEmpty, hasClock {
                    Text(verbatim: "·").foregroundStyle(GlassTheme.secondary)
                }
                if let countdown = board.countdown {
                    RoundCountdownText(clock: countdown).fixedSize()
                } else if let start = board.clockStart {
                    ElapsedClockText(start: start).fixedSize()
                }
            }
            .font(metrics.text(38).monospacedDigit())
            .padding(.horizontal, 30 * metrics.unit)
            .padding(.vertical, 12 * metrics.unit)
            .background(GlassTheme.card, in: .capsule)
            .layoutPriority(1)
        }
    }

    private var isSuddenDeath: Bool {
        guard case .match(let court) = board.content else { return false }
        return court.isSuddenDeath
    }

    private func notice(
        _ symbol: String, title: String, subtitle: String?, titleSize: CGFloat = 64, metrics: BoardMetrics
    ) -> some View {
        VStack(spacing: 24 * metrics.unit) {
            Image(systemName: symbol)
                .font(metrics.text(100, .regular))
                .foregroundStyle(GlassTheme.secondary)
            Text(title)
                .font(metrics.text(titleSize, titleSize > 64 ? .heavy : .bold))
            if let subtitle {
                Text(subtitle)
                    .font(metrics.text(36, .medium))
                    .foregroundStyle(GlassTheme.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func waiting(_ metrics: BoardMetrics) -> some View {
        HStack(spacing: 24 * metrics.unit) {
            notice("dice", title: "Waiting for the draw", subtitle: nil, metrics: metrics)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if metrics.isLandscape, !board.standings.isEmpty {
                RefreshedBoardStandings(standings: board.standings, metrics: metrics)
                    .frame(width: metrics.size.width * 0.28)
            }
        }
    }

    private func result(_ result: SessionResult, metrics: BoardMetrics) -> some View {
        let unit = metrics.unit
        let layout = metrics.isLandscape
            ? AnyLayout(HStackLayout(spacing: 24 * unit))
            : AnyLayout(VStackLayout(spacing: 24 * unit))
        return layout {
            VStack(spacing: 20 * unit) {
                Image(systemName: symbol(for: result.outcome))
                    .font(metrics.text(110, .regular))
                    .foregroundStyle(result.winningSide == nil ? GlassTheme.secondary : .white)
                Text(result.headline)
                    .font(metrics.text(96, .heavy))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
                if !result.score.isEmpty {
                    Text(result.score)
                        .font(metrics.figures(80))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                if let detail = result.detail {
                    Text(detail)
                        .font(metrics.text(38, .medium))
                        .foregroundStyle(result.winningSide == nil ? GlassTheme.secondary : .white.opacity(0.85))
                        .multilineTextAlignment(.center)
                }
            }
            .padding(48 * unit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                result.winningSide.map { palette.color($0) } ?? GlassTheme.card,
                in: .rect(cornerRadius: 44 * unit, style: .continuous)
            )

            if !result.placings.isEmpty {
                RefreshedBoardStandings(standings: result.placings, metrics: metrics, title: "Final standings")
                    .frame(
                        width: metrics.isLandscape ? metrics.size.width * 0.34 : nil,
                        height: metrics.isLandscape ? nil : metrics.size.height * 0.4
                    )
            }
        }
    }

    private func symbol(for outcome: SessionResult.Outcome) -> String {
        switch outcome {
        case .won: "trophy.fill"
        case .drawn: "equal.circle.fill"
        case .stopped: "flag.checkered"
        }
    }
}
