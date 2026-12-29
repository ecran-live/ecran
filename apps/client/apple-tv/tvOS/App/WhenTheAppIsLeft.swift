import SwiftUI
import UIKit

/// Does something each time the app is left for the Apple TV's home
/// screen, in the short while tvOS gives an app that was left.
///
/// It begins a moment after the system said so: a play that is left
/// keeps where it stopped at the same word from the system, and what is
/// done here is to read that.
private struct WhenTheAppIsLeft: ViewModifier {
    let work: @MainActor () async -> Void
    @State private var allowance = Allowance()

    func body(content: Content) -> some View {
        content.onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            allowance.spend(on: work)
        }
    }
}

/// The time tvOS allows after the app was left, asked for and given back.
@MainActor
private final class Allowance {
    private var id = UIBackgroundTaskIdentifier.invalid
    private var task: Task<Void, Never>?

    func spend(on work: @escaping @MainActor () async -> Void) {
        giveBack()
        id = UIApplication.shared.beginBackgroundTask { [weak self] in
            // Out of time: tvOS says so on the main thread.
            MainActor.assumeIsolated { self?.giveBack() }
        }
        task = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled { await work() }
            if !Task.isCancelled { self?.giveBack() }
        }
    }

    private func giveBack() {
        task?.cancel()
        task = nil
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

extension View {
    func whenTheAppIsLeft(_ work: @escaping @MainActor () async -> Void) -> some View {
        modifier(WhenTheAppIsLeft(work: work))
    }
}
