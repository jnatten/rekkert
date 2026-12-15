import RekkertCore
import SwiftUI

/// The three ways four can pair up, the round in play's first. A tap picks one.
struct WatchPickTeamsList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.teamPalette) private var palette
    var picked: () -> Void = {}

    private var state: WatchMenuState { WatchMenuState(model: model) }

    var body: some View {
        List {
            if case .friendly(let session)? = model.store.state {
                ForEach(session.pairingOptions()) { option in
                    Button {
                        dismiss()
                        guard !option.isCurrent else { return }
                        state.pick(option)
                        picked()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                ForEach(TeamSide.allCases, id: \.self) { side in
                                    Text(option.teams[side].map(session.name).joined(separator: " & "))
                                        .foregroundStyle(palette.color(side))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                }
                            }
                            Spacer(minLength: 4)
                            if option.isCurrent {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                    .accessibilityLabel(PickText.option(option, in: session))
                    .accessibilityAddTraits(option.isCurrent ? .isSelected : [])
                }
            }
        }
        .navigationTitle(PickText.pickTeams)
        .onChange(of: model.store.canPickTeams) { _, can in
            if !can { dismiss() }
        }
    }
}
