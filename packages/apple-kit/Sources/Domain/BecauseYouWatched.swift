import Foundation

/// The home page's "Because you watched …" rows: for
/// each of the titles whoever is watching finished last, the titles
/// like it. How others do it was looked up first: Jellyfin takes the
/// titles played last, newest first, and shows up to five rows of
/// eight; here there are three rows, from what was finished.
public enum BecauseYouWatched {
    /// How many rows the home page has at most.
    public static let rows = 3
    /// How many titles a row holds at most.
    public static let rowHolds = 12
    /// A row with fewer than this is not worth its place on the page.
    public static let rowNeeds = 4

    /// The titles the rows are made from: those finished last, the
    /// newest first, each once. A film counts when it was played to its
    /// credits, a series when one of its episodes was. A file played by
    /// its address is no title.
    public static func seeds(from entries: [WatchEntry]) -> [Title] {
        var seen = Set<String>()
        return entries.filter(\.watched).sorted { $0.at > $1.at }
            .compactMap(\.title)
            .filter { seen.insert($0.id).inserted }
            .prefix(rows).map { $0 }
    }

    /// What the row of one such title holds: the titles like it, in
    /// their order, without those that have nothing to play, those the
    /// history already knows (watched, or begun and waiting in
    /// "Continue watching"), and those a row above already shows. Nil
    /// where too few are left.
    public static func row(for seed: Title, of related: RelatedTitles, known: Set<String>, above: Set<String>) -> [Title]? {
        let titles = related.similar
            .filter { $0.id != seed.id && !related.notHere.contains($0.id) && !known.contains($0.id) && !above.contains($0.id) }
            .prefix(rowHolds)
        return titles.count >= rowNeeds ? Array(titles) : nil
    }
}
