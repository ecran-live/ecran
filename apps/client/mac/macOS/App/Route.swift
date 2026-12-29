import Domain
import Presentation
import SwiftUI

/// The pages that open over a section's own, in the library's place.
/// Back leads to the page under.
enum Route: Hashable {
    case title(Title)
    /// What whoever is watching has finished, opened from its tile.
    case watched
}

/// How a page asks for another to be opened over it.
struct OpenPage {
    let open: @MainActor (Route) -> Void

    @MainActor
    func callAsFunction(_ route: Route) { open(route) }
}

/// How a page of the library asks for a film's or an episode's versions
/// to be listed, over the window.
struct OpenVersions {
    let open: @MainActor (VersionsOf) -> Void

    @MainActor
    func callAsFunction(_ asked: VersionsOf) { open(asked) }
}

extension EnvironmentValues {
    @Entry var openPage = OpenPage(open: { _ in })
    @Entry var openVersions = OpenVersions(open: { _ in })
}

extension FocusedValues {
    /// What the side bar has open, to set: there while the library has
    /// the window, and not under a play.
    @Entry var libraryEntry: Binding<SideBarEntry>?
    /// Whether the search is asked for, for the menu bar to say so.
    @Entry var asksForSearch: Binding<Bool>?
    /// The pages open over a section's own, for the menu bar's way back
    /// to take the last one away: there while there is one, and the
    /// library has the window.
    @Entry var openPages: Binding<[Route]>?
    /// Whether the server the library is open on keeps the plays of its
    /// people: the menu bar's "History" is dimmed where it keeps none.
    @Entry var keepsAHistory: Bool?
    /// Whether the versions of what the window shows are asked for, for
    /// the menu bar to say so: a title's page hands it on for what its
    /// Play would play, and a play for what plays.
    @Entry var asksForVersions: Binding<Bool>?
}
