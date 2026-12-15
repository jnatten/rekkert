import RekkertCore
import SwiftUI

/// The three ways four can pair up, the round in play's first. A tap picks one and goes back to
/// the score.
struct RefreshedWatchPickTeams: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.refreshedPalette) private var palette
    var picked: () -> Void = {}

    private var state: WatchMenuState { WatchMenuState(model: model) }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text(PickText.pickTeams)
                    .watchFont(14, weight: .semibold)
                    .foregroundStyle(GlassTheme.secondary)
                if case .friendly(let session)? = model.store.state {
                    ForEach(session.pairingOptions()) { option in
                        Button {
                            dismiss()
                            guard !option.isCurrent else { return }
                            state.pick(option)
                            picked()
                        } label: {
                            HStack(spacing: 6) {
                                VStack(alignment: .leading, spacing: 1) {
                                    ForEach(TeamSide.allCases, id: \.self) { side in
                                        Text(option.teams[side].map(session.name).joined(separator: " & "))
                                            .foregroundStyle(palette.color(side))
                                    }
                                }
                                Spacer(minLength: 4)
                                if option.isCurrent {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(GlassTheme.accentText)
                                }
                            }
                        }
                        .buttonStyle(WatchGlassRowStyle())
                        .accessibilityLabel(PickText.option(option, in: session))
                        .accessibilityAddTraits(option.isCurrent ? .isSelected : [])
                    }
                }
            }
            .padding(.horizontal, 2)
        }
        .containerBackground(GlassTheme.background, for: .navigation)
        .onChange(of: model.store.canPickTeams) { _, can in
            if !can { dismiss() }
        }
    }
}
