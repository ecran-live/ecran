import Presentation

/// What the side bar opens beside it: one of the app's sections, the
/// list of whoever is watching, or the history of their plays. On the
/// Apple TV the list is a page behind its row of the home page, and the
/// history one behind its tile; in a window each has a place of its own
/// down the left edge, with the sections.
enum SideBarEntry: Hashable {
    case section(AppSection)
    case myList
    /// The plays of whoever is watching, as the server keeps them.
    case history
}
