import Foundation

/// The addresses the app opens in a browser. Each is the server on this
/// very machine: nothing the server wrote sends a browser anywhere else.
public enum Opening {
    /// The server's port, where nobody told it another.
    public static let port = 32726
    /// Where a browser on this machine opens the server.
    public static let here = URL(string: "http://localhost:\(port)/")!

    /// An address the server wrote for this machine, where it is one:
    /// `http://localhost:<a port>/` to the letter, and nothing else.
    public static func local(_ text: String) -> URL? {
        let before = "http://localhost:"
        guard text.hasPrefix(before), text.hasSuffix("/") else { return nil }
        let digits = text.dropFirst(before.count).dropLast()
        // A port as it is written: a number that begins with no nought and
        // no sign.
        guard let first = digits.utf8.first, first >= 0x31, first <= 0x39, let port = Int(digits), port <= 65535 else { return nil }
        return URL(string: text)
    }

    /// The first start's page with its word, which fills the page's field.
    public static func page(at here: URL, word: String) -> URL {
        var parts = URLComponents(url: here, resolvingAgainstBaseURL: false)!
        parts.queryItems = [URLQueryItem(name: "word", value: word)]
        return parts.url!
    }

    /// A page of the server's: "/" for the one it begins at.
    public static func page(at here: URL, path: String) -> URL {
        var parts = URLComponents(url: here, resolvingAgainstBaseURL: false)!
        parts.path = path
        return parts.url!
    }
}
