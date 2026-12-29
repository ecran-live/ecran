import SwiftUI

/// The sizes the Mac's pages share, in points.
enum Layout {
    /// From the page's edge to where its content begins.
    static let gutter: CGFloat = 28
    static let poster = CGSize(width: 132, height: 198)
    /// A card of "Continue watching".
    static let wide = CGSize(width: 232, height: 130)
    static let corner: CGFloat = 8
    /// Between two cards of a row.
    static let between: CGFloat = 14
    /// How tall the large picture at the top of a browse page is.
    static let hero: CGFloat = 300
    /// How tall the top of a title's page is, at the least: its wide
    /// picture, with the title's words and its buttons over it.
    static let titleTop: CGFloat = 380
    /// An episode's picture, in the list of a season's.
    static let still = CGSize(width: 160, height: 90)
    /// The window is never narrower or lower than this.
    static let least = CGSize(width: 900, height: 560)
}
