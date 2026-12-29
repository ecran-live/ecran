import SwiftUI

/// Pushes a page, for a view that decides to at a moment of its own (a
/// card chosen) rather than through a link.
struct OpenRoute {
    let push: @MainActor (Route) -> Void
    /// Puts a page in the place of the one on top.
    let swap: @MainActor (Route) -> Void

    @MainActor
    func callAsFunction(_ route: Route) { push(route) }

    @MainActor
    func replace(_ route: Route) { swap(route) }
}

extension EnvironmentValues {
    @Entry var openRoute = OpenRoute(push: { _ in }, swap: { _ in })
    /// A page is pushed over the tabs (a title's, a play). A tab's page
    /// reads it rather than trusting that it was told it disappeared: a
    /// launch that opens a play at once tells the page under it that it
    /// appeared, and nothing after (seen in the simulator).
    @Entry var isUnderAPage = false
}
