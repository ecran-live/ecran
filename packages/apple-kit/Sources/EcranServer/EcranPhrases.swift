import Domain

/// What an Ecran server has words of its own for: where a version comes
/// from, by the mark its plugin gives it, and a sound that is not the
/// original's. Its refusals are the app's own to word (`PlayWord`).
struct EcranPhrases: ServerPhrases {
    let fromTheServer: String
    let dubbed: String
    let sources: @Sendable (Int) -> String

    static func of(_ language: AppLanguage) -> EcranPhrases {
        switch language {
        case .english: return english
        case .romanian: return romanian
        }
    }

    static let english = EcranPhrases(fromTheServer: "From the server", dubbed: "Dubbed", sources: { $0 == 1 ? "1 source" : "\($0) sources" })
    static let romanian = EcranPhrases(fromTheServer: "De pe server", dubbed: "Dublat", sources: { count in
        if count == 1 { return "1 sursă" }
        // "19 surse", "20 de surse", "101 surse".
        return (1...19).contains(count % 100) ? "\(count) surse" : "\(count) de surse"
    })

    /// "From the server · Library · 3 sources"; nil for a version without
    /// a mark, which the app words itself.
    func delivery(of row: StreamRow) -> String? {
        guard !row.source.isEmpty else { return nil }
        return [fromTheServer, row.source, row.sourceCount.flatMap { $0 > 0 ? sources($0) : nil }].compactMap { $0 }.joined(separator: " · ")
    }

    func sound(of row: StreamRow) -> String? { row.dubbed ? dubbed : nil }

    func failure(_ sentence: String) -> String? { nil }
}
