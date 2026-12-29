import SwiftUI

/// The sizes the screens share, in points of a 1920 × 1080 canvas.
enum Layout {
    /// From the screen's edge to where content begins, where a view
    /// draws under the safe area.
    static let gutter: CGFloat = 80
    static let poster = CGSize(width: 210, height: 315)
    /// A card of "Continue watching".
    static let wide = CGSize(width: 400, height: 225)
    /// A tile of the home page's row of tiles.
    static let tile = CGSize(width: 229, height: 129)
    /// An episode's picture in a series' rail.
    static let still = CGSize(width: 360, height: 202)
    static let corner: CGFloat = 12
    /// A profile's round picture.
    static let profile: CGFloat = 210
    /// How tall the preview at the top of a browse page is.
    static let hero: CGFloat = 500
}
