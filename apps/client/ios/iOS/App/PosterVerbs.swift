import Domain
import SwiftUI

/// What a poster's menu does with its title, wherever in the library the
/// poster stands, and what "Play" on a page's large picture does: plays
/// what the title's page would play (a film itself; of a series the
/// episode that is next for whoever watches), and lists the versions of
/// that.
struct PosterVerbs {
    let play: @MainActor (Title) -> Void
    let versions: @MainActor (Title) -> Void
}

extension EnvironmentValues {
    @Entry var posterVerbs = PosterVerbs(play: { _ in }, versions: { _ in })
}
