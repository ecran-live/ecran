import Domain
import TVServices

/// The row the app left, in the home screen's own shapes. A card's
/// words are the app's; here they are only put where tvOS has a place
/// for them.
enum ShelfContent {
    /// One row of cards under the row's name. A press of the centre and
    /// the remote's Play button do the same: what the card opens (a
    /// press plays at once).
    static func row(_ shelf: TopShelf) -> TVTopShelfSectionedContent {
        let items = shelf.cards.compactMap { card -> TVTopShelfSectionedItem? in
            guard let address = card.opens.url else { return nil }
            let item = TVTopShelfSectionedItem(identifier: address.absoluteString)
            item.title = card.line
            item.imageShape = shelf.shape == .posters ? .poster : .hdtv
            item.setImageURL(card.picture, for: [.screenScale1x, .screenScale2x])
            if let fraction = card.fraction { item.playbackProgress = fraction }
            item.displayAction = TVTopShelfAction(url: address)
            item.playAction = TVTopShelfAction(url: address)
            return item
        }
        let section = TVTopShelfItemCollection(items: items)
        section.title = shelf.heading
        return TVTopShelfSectionedContent(sections: [section])
    }
}
