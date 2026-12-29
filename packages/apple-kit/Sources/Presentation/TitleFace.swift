import Domain
import Foundation

/// What the top of a title's page says, and the picture behind it: the
/// page's own title, or the title of the card under the
/// focus in one of the page's rows, as a browse page's large preview
/// follows its cards. The focus back on the page's buttons, on a
/// series' episodes or on a film's facts brings the page's own back.
///
/// A card's title is said as its row handed it on: the catalogue is not
/// asked about a title merely passed along a row, so how long it runs
/// is known of the page's own title only.
public struct TitleFace: Equatable, Sendable {
    public let title: Title
    /// How long it runs, as the catalogue words it.
    public let runtime: String?
    public let overview: String?
    /// The wide picture behind the page.
    public let backdrop: URL?
    /// A card's title that has nothing to play yet.
    public let notHere: Bool
    /// The page's own title: its buttons stand under it. Of a card's
    /// title they are not drawn (they would act on another title than
    /// the one named over them); a press on the card opens its page.
    public let isThePagesOwn: Bool

    /// The page's own title, with what the catalogue said of it since.
    static func own(_ known: Title, detail: TitleDetail?) -> TitleFace {
        TitleFace(title: known, runtime: detail?.runtime, overview: detail?.overview ?? known.overview,
                  backdrop: known.backdrop ?? detail?.backdrop, notHere: false, isThePagesOwn: true)
    }

    /// The title of a row's card.
    static func card(_ title: Title, notHere: Bool) -> TitleFace {
        TitleFace(title: title, runtime: nil, overview: title.overview, backdrop: title.backdrop,
                  notHere: notHere, isThePagesOwn: false)
    }
}
