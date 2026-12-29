import Domain
import Presentation
import SwiftUI

/// The pages that open over a section's own, in the library's place.
/// The way back leads to the page under.
enum Route: Hashable {
    case title(Title)
    /// What whoever is watching has finished, opened from its tile.
    case watched
    /// The app's settings, where the library is narrow: a page behind
    /// who is watching. Where it is wide they are a sheet (`RootView`).
    case settings
}

/// How a page asks for another to be opened over it.
struct OpenPage {
    let open: @MainActor (Route) -> Void

    @MainActor
    func callAsFunction(_ route: Route) { open(route) }
}

/// How a page of the library asks for a film's or an episode's versions
/// to be listed, in a sheet from the foot.
struct OpenVersions {
    let open: @MainActor (VersionsOf) -> Void

    @MainActor
    func callAsFunction(_ asked: VersionsOf) { open(asked) }
}

/// How the menu of who is watching asks for the settings: a page where
/// the library is narrow, a sheet where it is wide.
struct OpenSettings {
    let open: @MainActor () -> Void

    @MainActor
    func callAsFunction() { open() }
}

extension EnvironmentValues {
    @Entry var openPage = OpenPage(open: { _ in })
    @Entry var openVersions = OpenVersions(open: { _ in })
    @Entry var openSettings = OpenSettings(open: {})
}

/// The page a route opens, on the server the library is open on.
struct RoutePage: View {
    let route: Route
    let link: ServerLink
    @Environment(Dependencies.self) private var dependencies

    var body: some View {
        switch route {
        case .title(let title):
            TitlePage(model: dependencies.titleModel(for: title, on: link))
                .tint(Brand.accent)
        case .watched:
            WatchedPage(model: dependencies.watchedModel())
                .tint(Brand.accent)
        case .settings:
            SettingsPage()
                .tint(Brand.accent)
        }
    }
}

extension View {
    /// A stack of the library's pages, whose way back is drawn in
    /// white: it stands over a title's picture, where the brand's
    /// violet is not read. The pages themselves keep the brand's.
    func waysBackInWhite() -> some View {
        tint(.white)
    }
}
