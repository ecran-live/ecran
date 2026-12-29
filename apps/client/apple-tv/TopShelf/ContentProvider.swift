import Domain
import Storage
import TVServices

/// What the Apple TV's home screen shows over the app's icon. tvOS
/// starts this apart from the app, which may not be running: it reads
/// the row the app's home page last left in the preferences the two
/// share, and asks nobody anything.
///
/// Nothing left there: no content, and the home screen shows the app's
/// plain picture (the asset catalogue's "Top Shelf Image").
final class ContentProvider: TVTopShelfContentProvider {
    /// The form with a handler: tvOS's content is not `Sendable`, and
    /// Swift 6 will not let the `async` form hand it back.
    override func loadTopShelfContent(completionHandler: @escaping ((any TVTopShelfContent)?) -> Void) {
        guard let shelf = GroupTopShelf().shelf(), !shelf.cards.isEmpty else { return completionHandler(nil) }
        completionHandler(ShelfContent.row(shelf))
    }
}
