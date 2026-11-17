import RekkertCore
import SwiftUI

/// The mode's own board, drawn by the component the match screen uses.
struct ModeBoardPicture: View {
    @Environment(\.look) private var look
    let mode: GameMode

    var body: some View {
        if let snapshot = HelpSample.state(for: mode).flatMap({ ScoreboardSnapshot.make(from: $0) }) {
            if look == .refreshed {
                ScaledPhoneScreen(height: 480, scale: 0.45, ground: GlassTheme.background) {
                    RefreshedScoreboard(snapshot: snapshot, takesTaps: false, onTap: { _ in }, onUndo: {})
                        .padding(12)
                }
            } else {
                ScaledPhoneScreen(height: 480, scale: 0.45) {
                    ScoreboardView(
                        snapshot: snapshot,
                        takesTaps: false,
                        onTap: { _ in },
                        onUndo: {},
                        badge: { EmptyView() }
                    )
                }
            }
        }
    }
}

struct WatchScorePicture: View {
    @Environment(\.teamPalette) private var palette
    @Environment(\.look) private var look
    let items: [HelpItem]
    let selected: String?
    let onPick: (String) -> Void

    private let snapshot: ScoreboardSnapshot? = {
        var snapshot = HelpSample.goldenPoint.flatMap { ScoreboardSnapshot.make(from: $0) }
        snapshot?.clockStart = .now.addingTimeInterval(-754)
        return snapshot
    }()

    var body: some View {
        if look == .refreshed {
            if let snapshot {
                RefreshedWatchScorePicture(snapshot: snapshot, items: items, selected: selected, onPick: onPick)
            }
        } else {
            classic
        }
    }

    @ViewBuilder
    private var classic: some View {
        if let snapshot {
            VStack(spacing: 4) {
                ScoreboardView(
                    snapshot: snapshot,
                    compact: true,
                    takesTaps: false,
                    onTap: { _ in },
                    onUndo: {},
                    badge: { heart }
                )
                .frame(maxHeight: .infinity)
                .overlay(alignment: .bottomLeading) { undo }
                receiversPick
            }
            .padding(.top, 6)
            .padding(.horizontal, 3)
            .padding(.bottom, 6)
            .background(palette.color(.a).gradient.opacity(0.25))
            .background(.black)
            .overlay(alignment: .topTrailing) { pageDots }
            .frame(width: 190, height: 232)
            .clipShape(.rect(cornerRadius: 36))
            .overlay { Spots(items: items, selected: selected, onPick: onPick) }
            .padding(8)
            .background(.black, in: .rect(cornerRadius: 44))
            .overlay(RoundedRectangle(cornerRadius: 44).stroke(Color(white: 0.4), lineWidth: 3))
            .environment(\.colorScheme, .dark)
        }
    }

    private var heart: some View {
        HStack(spacing: 2) {
            Image(systemName: "heart.fill").font(.system(size: 9))
            Text(verbatim: "128").font(.system(size: 11, weight: .semibold).monospacedDigit())
        }
        .foregroundStyle(.pink)
        .padding(.horizontal, 4)
        .padding(.vertical, 1)
        .background(.black.opacity(0.4), in: .capsule)
        .padding(.leading, 3)
    }

    private var undo: some View {
        Image(systemName: "arrow.uturn.backward")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(.black.opacity(0.4), in: .circle)
            .padding(.leading, 3)
            .padding(.bottom, 3)
    }

    private var receiversPick: some View {
        HStack(spacing: 4) {
            Text("Receivers pick")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.orange)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            ForEach(["Right", "Left"], id: \.self) { side in
                Text(side)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(side == "Left" ? .orange : .white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(white: side == "Left" ? 0.3 : 0.2), in: .capsule)
            }
        }
    }

    private var pageDots: some View {
        VStack(spacing: 3) {
            Circle().fill(.white).frame(width: 4, height: 4)
            Circle().fill(.white.opacity(0.4)).frame(width: 4, height: 4)
        }
        .padding(.top, 10)
        .padding(.trailing, 6)
    }
}

struct PhoneScorePicture: View {
    @Environment(\.look) private var look
    let items: [HelpItem]
    let selected: String?
    let onPick: (String) -> Void

    private let snapshot = HelpSample.goldenPoint.flatMap { ScoreboardSnapshot.make(from: $0) }

    /// The glyphs along the top are the help's own items, so the bar cannot show a button
    /// the legend does not explain.
    private var toolbar: [HelpItem] {
        items.filter { $0.symbol != nil && ($0.spot?.y ?? 1) < 0.15 }
    }

    var body: some View {
        if look == .refreshed {
            if let snapshot {
                RefreshedPhoneScorePicture(snapshot: snapshot, toolbar: toolbar, items: items, selected: selected, onPick: onPick)
            }
        } else {
            classic
        }
    }

    @ViewBuilder
    private var classic: some View {
        if let snapshot {
            ScaledPhoneScreen(height: 760, scale: 0.5) {
                VStack(spacing: 0) {
                    Color.clear.frame(height: 56)
                    ScoreboardView(
                        snapshot: snapshot,
                        takesTaps: false,
                        onTap: { _ in },
                        onUndo: {},
                        badge: { EmptyView() }
                    )
                    banner
                }
            }
            .overlay {
                GeometryReader { geometry in
                    ForEach(toolbar) { item in
                        if let symbol = item.symbol, let spot = item.spot {
                            Image(systemName: symbol)
                                .font(.system(size: 13))
                                .foregroundStyle(Color.accentColor)
                                .position(x: spot.x * geometry.size.width, y: 14)
                        }
                    }
                }
                .padding(6)
            }
            .overlay {
                Spots(items: items, selected: selected, onPick: onPick).padding(6)
            }
        }
    }

    private var banner: some View {
        VStack(spacing: 8) {
            Text("Sudden death — receivers choose the side")
                .font(.footnote.weight(.semibold))
            HStack(spacing: 0) {
                ForEach(["Right (deuce)", "Left (ad)"], id: \.self) { side in
                    Text(side)
                        .font(.footnote.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(side.hasPrefix("Right") ? Color(.systemBackground) : .clear, in: .rect(cornerRadius: 7))
                }
            }
            .padding(2)
            .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 9))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 30)
        .background(.orange.opacity(0.2))
    }
}

/// A phone's screen laid out at full size and shrunk, so the board inside it is the one the
/// match screen draws rather than a smaller cousin of it.
private struct ScaledPhoneScreen<Content: View>: View {
    let height: CGFloat
    let scale: CGFloat
    var ground = Color(.systemBackground)
    @ViewBuilder let content: Content

    private let width: CGFloat = 390

    var body: some View {
        content
            .frame(width: width, height: height)
            .background(ground)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: width * scale, height: height * scale, alignment: .topLeading)
            .clipShape(.rect(cornerRadius: 26))
            .padding(6)
            .background(.black, in: .rect(cornerRadius: 32))
    }
}

/// The numbered dots over a picture, one for each item with a spot. Tapping one picks it out
/// in the legend underneath.
private struct Spots: View {
    let items: [HelpItem]
    let selected: String?
    let onPick: (String) -> Void

    var body: some View {
        GeometryReader { geometry in
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if let spot = item.spot {
                    Button {
                        onPick(item.id)
                    } label: {
                        HelpDot(number: index + 1, isSelected: selected == item.id)
                    }
                    .buttonStyle(.plain)
                    .position(x: spot.x * geometry.size.width, y: spot.y * geometry.size.height)
                    .accessibilityLabel(item.label)
                }
            }
        }
    }
}

// MARK: - New look

/// The watch's score page as the new look draws it: two panels, the receivers' pick, and the
/// undo circle beside the games.
private struct RefreshedWatchScorePicture: View {
    @Environment(\.refreshedPalette) private var palette
    let snapshot: ScoreboardSnapshot
    let items: [HelpItem]
    let selected: String?
    let onPick: (String) -> Void

    var body: some View {
        VStack(spacing: 4) {
            header
            HStack(spacing: 4) {
                panel(.a, .left)
                panel(.b, .right)
            }
            .frame(maxHeight: .infinity)
            if snapshot.isSuddenDeath { receiversPick }
            footer
        }
        .padding(.top, 8)
        .padding(.horizontal, 4)
        .padding(.bottom, 6)
        .background(GlassTheme.background)
        .overlay(alignment: .topTrailing) { pageDots }
        .frame(width: 190, height: 232)
        .clipShape(.rect(cornerRadius: 36))
        .overlayPreferenceValue(SpotAnchors.self) { anchors in
            AnchoredSpots(items: items, selected: selected, anchors: anchors, onPick: onPick)
        }
        .padding(8)
        .background(.black, in: .rect(cornerRadius: 44))
        .overlay(RoundedRectangle(cornerRadius: 44).stroke(Color(white: 0.4), lineWidth: 3))
        .environment(\.colorScheme, .dark)
    }

    private var header: some View {
        HStack(spacing: 4) {
            HStack(spacing: 2) {
                Image(systemName: "heart.fill")
                Text(verbatim: "128").monospacedDigit()
            }
            .foregroundStyle(.pink)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .glassSurface(in: Capsule())
            .spotAnchor(items.first { $0.symbol == "heart.fill" }?.id)
            Text(snapshot.detail)
                .foregroundStyle(snapshot.isSuddenDeath ? GlassTheme.tint(.friendly) : GlassTheme.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
                .spotAnchor("Top line", at: UnitPoint(x: 0.5, y: 1.9))
            Text(verbatim: "12:34")
                .monospacedDigit()
                .foregroundStyle(GlassTheme.secondary)
            Color.clear.frame(width: 8, height: 0)
        }
        .font(.system(size: 10, weight: .semibold))
    }

    private func panel(_ side: TeamSide, _ placement: ServiceBoxes.Placement) -> some View {
        TeamPanel(
            side: side,
            snapshot: snapshot,
            placement: placement,
            takesTaps: false,
            compact: true,
            scoreHeight: 0.55,
            onTap: {},
            onUndo: {}
        )
        .spotAnchor(side == .a ? "Tap a side" : "Hold a side", at: UnitPoint(x: side == .a ? 0.2 : 0.8, y: 0.82))
        .spotAnchor(snapshot.serving == side ? "Serve badge" : nil, at: UnitPoint(x: 0.86, y: 0.27))
    }

    private var receiversPick: some View {
        HStack(spacing: 4) {
            Text("Receivers pick")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(GlassTheme.tint(.friendly))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .spotAnchor("Receivers pick", at: UnitPoint(x: 0.08, y: 0.5))
            ForEach(["Right", "Left"], id: \.self) { side in
                Text(side)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(side == "Left" ? .black : GlassTheme.text)
                    .frame(maxWidth: .infinity, minHeight: 22)
                    .background(side == "Left" ? GlassTheme.tint(.friendly) : .clear, in: Capsule())
                    .glassSurface(in: Capsule())
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.uturn.backward")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(GlassTheme.text)
                .frame(width: 28, height: 28)
                .glassSurface(in: Circle())
                .spotAnchor(items.first { $0.symbol == "arrow.uturn.backward" }?.id, at: UnitPoint(x: 1.6, y: 0.5))
            Spacer(minLength: 0)
            if let games = snapshot.games {
                HStack(spacing: 3) {
                    Circle().fill(palette.color(.a)).frame(width: 5, height: 5)
                    Text(verbatim: "\(games.a)–")
                    Circle().fill(palette.color(.b)).frame(width: 5, height: 5)
                    Text(verbatim: "\(games.b)")
                }
                .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(GlassTheme.text)
                .padding(.horizontal, 8)
                .frame(minHeight: 24)
                .glassSurface(in: Capsule())
                .spotAnchor("Games line", at: UnitPoint(x: -0.4, y: 0.5))
            }
        }
        .padding(.horizontal, 4)
    }

    private var pageDots: some View {
        VStack(spacing: 3) {
            Circle().fill(.white).frame(width: 4, height: 4)
            Circle().fill(.white.opacity(0.4)).frame(width: 4, height: 4)
        }
        .padding(.top, 10)
        .padding(.trailing, 6)
    }
}

/// The phone's match screen as the new look draws it: glass along the top, the far team over
/// the scorecard over the near team, and the undo circle underneath.
private struct RefreshedPhoneScorePicture: View {
    let snapshot: ScoreboardSnapshot
    let toolbar: [HelpItem]
    let items: [HelpItem]
    let selected: String?
    let onPick: (String) -> Void

    private static let undoSymbol = "arrow.uturn.backward"

    private var badges: [HelpItem] { toolbar.filter { ($0.spot?.x ?? 1) < 0.5 } }
    private var controls: [HelpItem] {
        toolbar.filter { ($0.spot?.x ?? 0) >= 0.5 && $0.symbol != Self.undoSymbol }
    }
    private var undo: HelpItem? { toolbar.first { $0.symbol == Self.undoSymbol } }

    var body: some View {
        ScaledPhoneScreen(height: 760, scale: 0.5, ground: GlassTheme.background) {
            VStack(spacing: 10) {
                Color.clear.frame(height: 44)
                topBar
                VStack(spacing: GlassTheme.panelGap) {
                    panel(.b, .top)
                    ScorecardStrip(snapshot: snapshot, top: .b, bottom: .a)
                    panel(.a, .bottom)
                }
                if snapshot.isSuddenDeath { decidingPoint }
                HStack {
                    if let undo { glyph(undo, anchor: UnitPoint(x: 1.6, y: 0.5)).glassSurface(in: Circle()) }
                    Spacer()
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 20)
        }
        .overlayPreferenceValue(SpotAnchors.self) { anchors in
            AnchoredSpots(items: items, selected: selected, anchors: anchors, onPick: onPick).padding(6)
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            capsule(badges)
            Spacer(minLength: 4)
            Text(verbatim: "Match")
                .font(.headline)
                .foregroundStyle(GlassTheme.text)
            Spacer(minLength: 4)
            capsule(controls)
        }
        .frame(minHeight: GlassTheme.control)
    }

    @ViewBuilder
    private func capsule(_ glyphs: [HelpItem]) -> some View {
        if !glyphs.isEmpty {
            HStack(spacing: 0) {
                ForEach(glyphs) { glyph($0, anchor: UnitPoint(x: 0.5, y: 1.45)) }
            }
            .padding(.horizontal, 4)
            .glassSurface(in: Capsule())
        }
    }

    private func glyph(_ item: HelpItem, anchor: UnitPoint) -> some View {
        Image(systemName: item.symbol ?? "")
            .font(.body.weight(.semibold))
            .foregroundStyle(GlassTheme.text)
            .frame(width: GlassTheme.control, height: GlassTheme.control)
            .spotAnchor(item.id, at: anchor)
    }

    private func panel(_ side: TeamSide, _ placement: ServiceBoxes.Placement) -> some View {
        TeamPanel(side: side, snapshot: snapshot, placement: placement, takesTaps: false, onTap: {}, onUndo: {})
            .spotAnchor(placement == .top ? "Tap a side" : nil, at: UnitPoint(x: 0.27, y: 0.55))
            .spotAnchor(
                snapshot.serving == side ? items.first { $0.symbol == "circle.fill" }?.id : nil,
                at: UnitPoint(x: 0.14, y: 0.14)
            )
    }

    private var decidingPoint: some View {
        VStack(spacing: 8) {
            Text("Sudden death — receivers choose the side")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GlassTheme.text)
            HStack(spacing: 0) {
                ForEach(["Right (deuce)", "Left (ad)"], id: \.self) { side in
                    Text(side)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(GlassTheme.text)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(side.hasPrefix("Right") ? GlassTheme.raised : .clear, in: Capsule())
                }
            }
            .padding(2)
            .background(GlassTheme.track, in: Capsule())
            .spotAnchor("Serve to")
        }
        .refreshedCard()
    }
}

/// Where each dot goes on a new-look picture, keyed by the item's id. A dot with no anchor
/// falls back to the catalogue's spot.
private struct SpotAnchors: PreferenceKey {
    static var defaultValue: [String: Anchor<CGPoint>] { [:] }

    static func reduce(value: inout [String: Anchor<CGPoint>], nextValue: () -> [String: Anchor<CGPoint>]) {
        value.merge(nextValue()) { $1 }
    }
}

private extension View {
    func spotAnchor(_ id: String?, at point: UnitPoint = .center) -> some View {
        transformAnchorPreference(key: SpotAnchors.self, value: .unitPoint(point)) { anchors, anchor in
            if let id { anchors[id] = anchor }
        }
    }
}

private struct AnchoredSpots: View {
    let items: [HelpItem]
    let selected: String?
    let anchors: [String: Anchor<CGPoint>]
    let onPick: (String) -> Void

    var body: some View {
        GeometryReader { geometry in
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if let point = point(for: item, in: geometry) {
                    Button {
                        onPick(item.id)
                    } label: {
                        HelpDot(number: index + 1, isSelected: selected == item.id)
                    }
                    .buttonStyle(.plain)
                    .position(point)
                    .accessibilityLabel(item.label)
                }
            }
        }
    }

    private func point(for item: HelpItem, in geometry: GeometryProxy) -> CGPoint? {
        if let anchor = anchors[item.id] { return geometry[anchor] }
        return item.spot.map { CGPoint(x: $0.x * geometry.size.width, y: $0.y * geometry.size.height) }
    }
}
