import Domain

/// Which titles have nothing to play yet, as the charts last said it,
/// for as long as the app runs: a chart's row dims such a poster, and
/// the page of the title, which is opened with the title alone, asks
/// here what its main button is. One for the app. The rows of a
/// title's own page (its collection, the titles like it) say it of
/// their titles the same way.
///
/// It holds what the server said, not who waits: a title is here again
/// when a later list no longer marks it, or when the server says it
/// came. The second is the newer word: a list is kept for an hour, so
/// one read after that may still mark the title, and is not believed.
@MainActor
public final class MissingTitles {
    private var ids: Set<String> = []
    /// What the server itself said came, since the app started.
    private var arrived: Set<String> = []

    public init() {}

    public func contains(_ titleID: String) -> Bool {
        ids.contains(titleID)
    }

    /// A chart's list as it came: those of its titles that it marks
    /// have nothing to play, and the rest of them have.
    public func note(_ chart: ChartTitles) {
        ids.subtract((chart.series + chart.films).map(\.id))
        ids.formUnion(chart.notHere.subtracting(arrived))
    }

    /// What a title's page leads to, as it came: those of its titles
    /// that it marks have nothing to play, and the rest of them have.
    public func note(_ related: RelatedTitles) {
        ids.subtract(related.titles.map(\.id))
        ids.formUnion(related.notHere.subtracting(arrived))
    }

    /// The server found something to play of these.
    public func came(_ titleIDs: Set<String>) {
        ids.subtract(titleIDs)
        arrived.formUnion(titleIDs)
    }

    /// Whether the server said this one came, whatever a list says.
    public func hasCome(_ titleID: String) -> Bool {
        arrived.contains(titleID)
    }
}
