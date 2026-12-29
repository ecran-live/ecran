import Domain
import Foundation
import Phrasebook

/// One of the server's rows in words somebody can choose by: how sharp,
/// how big, where from. The release's own name stays as small print.
public enum VersionWords {
    /// "1080p · 1.7 GB"; with the server's word for a sound that is not
    /// the original's after it.
    public static func summary(of row: StreamRow, in phrases: Phrasebook = .english) -> String {
        [quality(of: row, in: phrases.versions), size(of: row, in: phrases), sound(of: row, in: phrases)]
            .compactMap { $0 }.joined(separator: " · ")
    }

    /// "1080p", "4K"; "Standard" when the server could not tell.
    public static func quality(of row: StreamRow, in versions: any VersionPhrases = Phrasebook.english.versions) -> String {
        guard let resolution = row.resolution?.lowercased() else { return versions.standard }
        switch resolution {
        case "2160p", "4k", "uhd": return "4K"
        default: return resolution
        }
    }

    /// "1.7 GB", "850 MB"; nil when the server did not say.
    public static func size(of row: StreamRow, in phrases: Phrasebook = .english) -> String? {
        guard let bytes = row.fileBytes, bytes > 0 else { return nil }
        let gigabytes = Double(bytes) / 1_000_000_000
        return gigabytes >= 1 ? phrases.versions.gigabytes(phrases.decimal(gigabytes))
            : phrases.versions.megabytes(phrases.decimal(Double(bytes) / 1_000_000, places: 0))
    }

    /// The server's word for a sound that is not the original's, where
    /// it has one; nil for any other row: the original's sound needs
    /// no word.
    public static func sound(of row: StreamRow, in phrases: Phrasebook = .english) -> String? {
        phrases.server?.sound(of: row)
    }

    /// Everything under a version's sharpness, in one line:
    /// "1.7 GB · From the server · 113 sources".
    public static func details(of row: StreamRow, in phrases: Phrasebook = .english, separator: String = " · ") -> String {
        [size(of: row, in: phrases), sound(of: row, in: phrases), delivery(of: row, in: phrases)]
            .compactMap { $0 }.joined(separator: separator)
    }

    /// The server's own name for the way a row comes by, where it has
    /// one; "From the server · 113 sources" for any other.
    public static func delivery(of row: StreamRow, in phrases: Phrasebook = .english) -> String {
        if let named = phrases.server?.delivery(of: row) { return named }
        guard let count = row.sourceCount else { return phrases.versions.fromTheServer }
        return phrases.versions.fromTheServer(sources: count)
    }
}
