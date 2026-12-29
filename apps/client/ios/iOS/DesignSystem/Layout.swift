import SwiftUI

/// The sizes a page is drawn with, in points, by the room it has: an
/// iPhone's, and an iPad's window made as narrow, or the room beside a
/// side bar. A page reads the one its place was given (`\.layout`), and
/// knows of no device.
struct Layout: Equatable {
    /// From the page's edge to where its content begins.
    let gutter: CGFloat
    let poster: CGSize
    /// A card of "Continue watching".
    let wide: CGSize
    /// Between two cards of a row.
    let between: CGFloat
    /// How tall the large picture at the top of a browse page is.
    let hero: CGFloat
    /// The most room a title's name as artwork has over that picture.
    let logo: CGSize
    /// How tall the wide picture at the top of a title's page is.
    let titleTop: CGFloat
    /// An episode's picture, in the list of a series' page.
    let still: CGSize
    /// Whether the page stands beside a side bar: the large picture then
    /// keeps to the page's right, its words beside it and not under.
    let isBroad: Bool

    static let corner: CGFloat = 9

    /// A wall of posters as wide as its place: how many stand across
    /// it, and the sizes with a poster made to fill its share. Never
    /// fewer than three across, which is what an iPhone held upright
    /// has room for.
    func wall(in width: CGFloat) -> (across: Int, layout: Layout) {
        let room = max(0, width - 2 * gutter)
        let across = max(3, Int((room + between) / (poster.width + between)))
        let each = max(60, ((room - CGFloat(across - 1) * between) / CGFloat(across)).rounded(.down))
        return (across, Layout(gutter: gutter, poster: CGSize(width: each, height: (each * 1.5).rounded()), wide: wide, between: between,
                               hero: hero, logo: logo, titleTop: titleTop, still: still, isBroad: isBroad))
    }

    /// Whether a place has room for the side bar: wide, and not low. A
    /// place that is wide and low (a large iPhone on its side) keeps
    /// the tabs: the side bar's head and foot want room down as well.
    static func hasASideBar(across: UserInterfaceSizeClass?, down: UserInterfaceSizeClass?) -> Bool {
        across == .regular && down != .compact
    }

    /// The sizes of a page beside the side bar, by the page's own
    /// width: a window that is wide enough for the side bar may leave
    /// the page a phone's room, and the page is then drawn as a phone's.
    static func beside(width: CGFloat) -> Layout {
        width >= besideAtLeast ? .broad : .narrow
    }

    /// From this width on a page beside the side bar has the broad
    /// sizes: under what an iPad held upright leaves it.
    static let besideAtLeast: CGFloat = 560

    /// The same sizes in a place this high: where it is low (an iPhone
    /// on its side, a window made low) the large pictures are lower, so
    /// that the first row under one is in sight.
    func fitted(toHeight height: CGFloat) -> Layout {
        guard height > 0, height < hero + Self.underTheHero else { return self }
        let lower = max(Self.lowestHero, height - Self.underTheHero)
        // The title's name keeps under the page's head and over the
        // picture's own words and buttons: smaller, in its own shape.
        let name = min(logo.height, max(Self.smallestLogo, lower - Self.aroundTheLogo))
        return Layout(gutter: gutter, poster: poster, wide: wide, between: between,
                      hero: lower, logo: CGSize(width: logo.width * name / logo.height, height: name),
                      titleTop: min(titleTop, max(Self.lowestHero, height * 0.45)), still: still, isBroad: isBroad)
    }

    /// What a page keeps in sight under its large picture: a row's
    /// heading and the top of its posters, over the bar of tabs.
    private static let underTheHero: CGFloat = 150
    private static let lowestHero: CGFloat = 200
    /// What the large picture holds beside the title's name: the
    /// page's head over it, a line and the buttons under it.
    private static let aroundTheLogo: CGFloat = 190
    private static let smallestLogo: CGFloat = 34

    static let narrow = Layout(gutter: 18, poster: CGSize(width: 100, height: 150), wide: CGSize(width: 176, height: 99),
                               between: 10, hero: 340, logo: CGSize(width: 250, height: 76), titleTop: 230, still: CGSize(width: 112, height: 63), isBroad: false)
    static let broad = Layout(gutter: 34, poster: CGSize(width: 118, height: 177), wide: CGSize(width: 212, height: 119),
                              between: 14, hero: 300, logo: CGSize(width: 360, height: 96), titleTop: 340, still: CGSize(width: 160, height: 90), isBroad: true)
}

extension EnvironmentValues {
    @Entry var layout = Layout.narrow
}
