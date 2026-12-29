import Foundation

/// A piece of the app that somebody else wrote, or the app itself: what
/// it does here, the licence it is under, and that licence's texts.
struct Acknowledged: Identifiable, Hashable, Sendable {
    let name: String
    let does: String?
    let licence: String?
    let version: String?
    /// Where its source is.
    let source: String?
    /// Its texts as they were written, one after another.
    let texts: [String]

    var id: String { name }
}

/// What the app says of what others wrote, read from the folder it
/// carries (`Acknowledgements`, in its resources):
///
///     pieces.json               the app itself and what is in its own source
///     ABOUT.txt  Ecran/  Comfortaa/  Go/     their texts
///     REVISION                  the commit a release was built from; a build that is none has no such file
///     Licences/libraries.json   what the player's package links
///     Licences/texts/           their texts, as each library's own source has them
///
/// The words are the files' own, in English whatever the app speaks, as
/// a licence is. A text that is not there is left out, and a folder that
/// is not there is a list of nothing.
enum AcknowledgedFiles {
    static let all: [Acknowledged] = Bundle.main.resourceURL.map { read($0.appending(path: "Acknowledgements")) } ?? []

    static func read(_ folder: URL) -> [Acknowledged] {
        let own: Pieces? = decode(folder.appending(path: "pieces.json"))
        let linked: Libraries? = decode(folder.appending(path: "Licences/libraries.json"))
        return (own?.pieces ?? []).map { $0.read(in: folder) }
            + (linked?.libraries ?? []).map { $0.read(in: folder.appending(path: "Licences/texts")) }
    }

    private struct Pieces: Decodable { let pieces: [Piece] }
    private struct Libraries: Decodable { let libraries: [Piece] }

    private struct Piece: Decodable {
        let name: String
        let does: String?
        let licence: String?
        let version: String?
        let source: String?
        let texts: [String]

        func read(in folder: URL) -> Acknowledged {
            Acknowledged(name: name, does: does, licence: licence, version: version, source: source,
                         texts: texts.compactMap { text(at: folder.appending(path: $0)) })
        }

        /// A licence's text is its author's bytes: most are UTF-8, and
        /// one that is not is read a byte a letter, which loses nothing
        /// of an English text.
        private func text(at file: URL) -> String? {
            guard let bytes = try? Data(contentsOf: file), !bytes.isEmpty else { return nil }
            let read = String(data: bytes, encoding: .utf8) ?? String(decoding: bytes, as: Unicode.ASCII.self)
            return read.trimmingCharacters(in: .newlines)
        }
    }

    private static func decode<File: Decodable>(_ file: URL) -> File? {
        guard let bytes = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(File.self, from: bytes)
    }
}
