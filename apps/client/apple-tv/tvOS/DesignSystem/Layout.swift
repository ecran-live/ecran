import SwiftUI

/// The sizes the screens share, in points of a 1920 × 1080 canvas.
enum Layout {
    /// From the screen's edge to where content begins, where a view
    /// draws under the safe area.
    static let gutter: CGFloat = 80
    static let poster = CGSize(width: 210, height: 315)
    /// A card of "Continue watching".
    static let wide = CGSize(width: 400, height: 225)
    /// A streaming service's tile: seven of them, with the rows' spacing
    /// between, are as wide as the screen between its gutters.
    static let service = CGSize(width: 229, height: 129)
    /// The same where the row has an eighth tile (what was finished):
    /// eight are then as wide as the screen between its gutters.
    static let serviceOfEight = CGSize(width: 197, height: 111)
    /// A tile of a row of so many: the row is never moved along.
    static func service(among count: Int) -> CGSize { count > 7 ? serviceOfEight : service }
    /// An episode's picture in a series' rail.
    static let still = CGSize(width: 360, height: 202)
    static let corner: CGFloat = 12
    /// A profile's round picture.
    static let profile: CGFloat = 210
    /// How tall the preview at the top of a browse page is.
    static let hero: CGFloat = 500
}
