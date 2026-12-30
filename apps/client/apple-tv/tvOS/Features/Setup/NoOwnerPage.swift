import Domain
import Presentation
import SwiftUI

/// A server that has no owner yet, on an Apple TV: one sentence in the
/// code's place. An Apple TV shows no page, so it has nowhere to take a
/// password, and its owner is made from a device that can. The server is
/// asked again by itself every few seconds, and its code shows here once
/// it has an owner.
struct NoOwnerPage: View {
    @Environment(\.phrases) private var phrases
    @State private var model: FirstStartModel
    let onLeave: () -> Void
    /// The server has its owner: its code is what this Apple TV is paired
    /// by.
    let onOwned: () -> Void

    init(model: FirstStartModel, onLeave: @escaping () -> Void, onOwned: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onLeave = onLeave
        self.onOwned = onOwned
    }

    var body: some View {
        VStack(spacing: 44) {
            Text(phrases.setup.noOwnerYet)
                .font(.title2.weight(.bold))
                .accessibilityIdentifier("first.none")
            Text(phrases.setup.makeItYoursElsewhere)
                .font(.system(size: 31))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 1200)
                .accessibilityIdentifier("first.elsewhere")
            Button(phrases.setup.chooseAnotherServer, action: onLeave)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground.ignoresSafeArea())
        .task { await model.watch() }
        .onChange(of: model.state) { _, now in
            if now == .owned { onOwned() }
        }
        // Menu leaves it as its button does.
        .onExitCommand(perform: onLeave)
    }
}
