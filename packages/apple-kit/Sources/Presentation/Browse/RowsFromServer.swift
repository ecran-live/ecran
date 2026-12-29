import Domain

/// The rows the server brought to the home page, as the page shows them,
/// and what a newer answer makes of them.
struct RowsFromServer: Equatable {
    private(set) var rows: [ServerRow] = []

    var collection: ServerRow? { rows.first { $0.isTheCollection } }
    var others: [ServerRow] { rows.filter { !$0.isTheCollection } }

    /// Takes the server's newest answer. A row with nothing in it is none.
    /// The row that has the focus stays as it is, whatever the answer says
    /// of it: the next return finds the focus elsewhere. And where somebody
    /// the server asked did not answer, a row that is missing stays too.
    mutating func take(_ answer: ServerRows, focus: ShelfQuery?) {
        var next = answer.rows.filter { !$0.titles.isEmpty }
        for (place, old) in rows.enumerated() {
            let hasFocus = focus == ShelfQuery(serversRow: old.id)
            if let now = next.firstIndex(where: { $0.id == old.id }) {
                if hasFocus { next[now] = old }
            } else if hasFocus || answer.isPartial {
                next.insert(old, at: min(place, next.count))
            }
        }
        rows = next
    }
}
