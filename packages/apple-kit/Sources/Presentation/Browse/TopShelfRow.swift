import Domain

/// What the app's home page leaves for the Apple TV's own home screen:
/// its "Continue watching" row, the same cards in the same
/// order with the words they have in the app, a press on one playing
/// it; and with nothing to go on with, the first titles of the page's
/// first row, each opening its title's page.
extension TopShelf {
    /// What is being watched: wide cards, each with how far it played.
    /// A new episode, not begun, has no line.
    init(heading: String, continuing items: [ContinueItem]) {
        self.init(heading: heading, shape: .wide, cards: items.prefix(Self.mostWide).map { item in
            TopShelfCard(opens: .play(item.intent.playable),
                         line: [item.title.name, item.caption].filter { !$0.isEmpty }.joined(separator: " · "),
                         picture: item.art, fraction: item.fraction > 0 ? item.fraction : nil)
        })
    }

    /// A row of the page, as posters. The titles with nothing to play
    /// are the caller's to leave out.
    init(heading: String, titles: [Title]) {
        self.init(heading: heading, shape: .posters, cards: titles.prefix(Self.mostPosters).map { title in
            TopShelfCard(opens: .title(id: title.id, isSeries: title.kind == .series), line: title.name, picture: title.poster)
        })
    }
}
