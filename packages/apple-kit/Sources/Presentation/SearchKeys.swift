/// A key of the app's own keyboard in the search.
public enum SearchKey: Hashable, Sendable {
    /// A letter or a digit, as it is typed.
    case character(Character)
    case space
    /// Takes the last thing typed away.
    case delete
    /// Takes all of it away.
    case clear
}

/// The app's own keyboard: which keys it has, in which rows, and what a
/// press of one makes of what is typed.
///
/// Letters, digits and a space are all a name needs here: the catalogue
/// finds "Spider-Man" for "spider man" and "JoJo's" for "jojos" (it
/// was asked), and the names offered are matched with punctuation,
/// capitals and accents put aside (`SearchNames`).
public enum SearchKeys {
    /// The rows of letters and digits, top to bottom, as a typewriter
    /// has them. The view centres each row under the one above.
    public static let qwerty: [[SearchKey]] = ["1234567890", "qwertyuiop", "asdfghjkl", "zxcvbnm"].map { row in
        row.map(SearchKey.character)
    }

    /// Nothing is typed past this: no title's name is as long.
    public static let longest = 60

    /// What is typed once the key was pressed. A space goes after a
    /// letter only, never first and never after another space.
    public static func typed(_ key: SearchKey, onto text: String) -> String {
        switch key {
        case .character(let character):
            text.count < longest ? text + String(character) : text
        case .space:
            text.isEmpty || text.hasSuffix(" ") || text.count >= longest ? text : text + " "
        case .delete:
            String(text.dropLast())
        case .clear:
            ""
        }
    }
}
