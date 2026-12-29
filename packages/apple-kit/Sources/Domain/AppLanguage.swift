/// A language the app speaks: everything it says itself is said in one
/// of these (`Phrasebook`). What the catalogue says (a title's name, its
/// story) and what a file says (a track's own name) stay as they come.
public enum AppLanguage: String, CaseIterable, Hashable, Sendable {
    case english = "en"
    case romanian = "ro"

    /// The language's name in itself, as a list of languages shows it:
    /// whoever reads only that one finds it.
    public var ownName: String {
        switch self {
        case .english: return "English"
        case .romanian: return "Română"
        }
    }

    /// Where nobody chose: the first of the device's languages that the
    /// app speaks, and English where it speaks none of them. `preferred`
    /// as the system lists them: "ro-RO", "en-GB", ….
    public static func ofDevice(preferred: [String]) -> AppLanguage {
        for tag in preferred {
            let code = tag.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init)
            if let language = code.flatMap(AppLanguage.init(rawValue:)) { return language }
        }
        return .english
    }
}
