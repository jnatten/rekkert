import RekkertCore
import SwiftUI

/// The receivers' choice of side on a sudden-death point. Each look draws its own frame
/// around it.
struct DecidingPointPicker: View {
    @Environment(AppModel.self) private var model
    let snapshot: ScoreboardSnapshot
    var deciding = false
    let choose: (ServeCourt) -> Void

    var body: some View {
        VStack(spacing: 8) {
            Text(deciding ? "Deciding point — receivers choose the side" : "Sudden death — receivers choose the side")
                .font(.footnote.weight(.semibold))
            Picker("Serve to", selection: Binding(
                get: { snapshot.suddenDeathCourt ?? .deuce },
                set: { choose($0) }
            )) {
                Text("Right (deuce)").tag(ServeCourt.deuce)
                Text("Left (ad)").tag(ServeCourt.ad)
            }
            .pickerStyle(.segmented)
            .disabled(!model.store.canScore)
        }
    }
}
