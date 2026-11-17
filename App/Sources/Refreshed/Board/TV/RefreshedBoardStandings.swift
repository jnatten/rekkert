import RekkertCore
import SwiftUI

/// The table beside the TV's board: as many rows as the height allows, then how many more.
struct RefreshedBoardStandings: View {
    let standings: [SessionResult.Placing]
    let metrics: BoardMetrics
    var title = "Standings"

    private var unit: CGFloat { metrics.unit }
    private var rowHeight: CGFloat { 54 * unit }
    private var titleHeight: CGFloat { 58 * unit }

    var body: some View {
        GeometryReader { geometry in
            let room = max(0, geometry.size.height - titleHeight)
            let fit = rowHeight > 0 ? Int(room / rowHeight) : 0
            let shown = standings.count > fit ? max(0, fit - 1) : standings.count

            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(metrics.text(30))
                    .foregroundStyle(GlassTheme.secondary)
                    .frame(height: titleHeight, alignment: .top)

                ForEach(standings.prefix(shown)) { placing in
                    row(placing)
                        .frame(height: rowHeight)
                }

                if shown < standings.count {
                    Text("+\(standings.count - shown) more")
                        .font(metrics.text(28, .medium))
                        .foregroundStyle(GlassTheme.secondary)
                        .frame(height: rowHeight)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .padding(30 * unit)
        .background(GlassTheme.card, in: .rect(cornerRadius: 40 * unit, style: .continuous))
    }

    private func row(_ placing: SessionResult.Placing) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16 * unit) {
            Text("\(placing.rank)")
                .font(metrics.figures(30, .semibold))
                .foregroundStyle(GlassTheme.secondary)
                .frame(width: 48 * unit, alignment: .trailing)
            Text(placing.name)
                .font(metrics.text(36))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 8 * unit)
            if let detail = placing.detail {
                Text(detail)
                    .font(metrics.figures(26, .medium))
                    .foregroundStyle(GlassTheme.secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
            Text(placing.value)
                .font(metrics.figures(38))
                .lineLimit(1)
                .fixedSize()
        }
    }
}
