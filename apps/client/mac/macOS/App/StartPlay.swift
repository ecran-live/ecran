import Domain
import SwiftUI

/// How a page asks for a film or an episode to be played: the window
/// then gives the player its whole self.
struct StartPlay {
    let start: @MainActor (PlayIntent) -> Void

    @MainActor
    func callAsFunction(_ intent: PlayIntent) { start(intent) }
}

extension EnvironmentValues {
    @Entry var startPlay = StartPlay(start: { _ in })
    /// A play has the window, and the library is under it, as it was left.
    @Entry var isUnderAPlay = false
}
