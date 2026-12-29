import Phrasebook

/// The app's sections, in the order the tabs show them. A browse page's
/// side bar lists the same ones in the same order, so somebody who knows
/// the tabs knows the side bar.
public enum AppSection: Hashable, Sendable, CaseIterable {
    case search, home, series, films, anime, settings, profiles

    /// What the tabs and the side bar call it.
    public func name(in sections: any SectionPhrases) -> String {
        switch self {
        case .search: return sections.search
        case .home: return sections.home
        case .series: return sections.series
        case .films: return sections.films
        case .anime: return sections.anime
        case .settings: return sections.settings
        case .profiles: return sections.profiles
        }
    }

    /// For the log, which is English whatever the app speaks.
    public var logName: String { name(in: Phrasebook.english.sections) }

    /// Where Menu leads from a section, once its page has no use of its
    /// own for the press (a browse page below its first row goes back
    /// up first; a page pushed over the tabs closes): **the home page
    /// from every other section, and out of the app from the home page
    /// alone** (nil).
    public var menuLeadsTo: AppSection? {
        self == .home ? nil : .home
    }
}

/// What a press on one of the side bar's entries does.
public enum SideBarPress: Equatable, Sendable {
    /// The entry of the page that shows: to its first row, where the
    /// tabs are again.
    case backToTheTop
    case open(AppSection)
}
