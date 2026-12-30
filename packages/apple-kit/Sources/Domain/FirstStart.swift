/// Where a server stands with its owner, as it tells an app on its home's
/// network. It proves nothing: whoever answers at an address may say any of
/// it. The word does.
public enum FirstStartState: Equatable, Sendable {
    /// It has no owner, and takes the word it said as it started.
    case open
    /// It has no owner and takes no word until it is started again, which
    /// makes a new one.
    case closed
    /// It has its owner: a device is paired by a code.
    case owned
}

/// The word a server with no owner said once as it started, as somebody
/// typed it: 32 letters and digits, in either case, with or without the
/// dashes and spaces it is written and read out with.
///
/// It is held to its shape here so that a slip of the hand is caught by
/// the page: an ask made with a word is one of the server's few tries,
/// whether the word is the server's or not. Printed, it says nothing of
/// what it holds.
public struct FirstStartWord: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// How many letters and digits a word is.
    public static let characters = 32

    /// The word as it was made: capitals, and nothing between them.
    public let plain: String

    /// Nil for what is no whole word: another length, or a character no
    /// word is made of (`A` to `Z`, `2` to `7`).
    public init?(typed: String) {
        var plain = String.UnicodeScalarView()
        for scalar in typed.unicodeScalars {
            switch scalar {
            case "-", " ", "\t", "\n", "\r": continue
            case "a"..."z": plain.append(Unicode.Scalar(UInt8(scalar.value) - 32))
            case "A"..."Z", "2"..."7": plain.append(scalar)
            default: return nil
            }
        }
        guard plain.count == Self.characters else { return nil }
        self.plain = String(plain)
    }

    /// As a server writes it: eight groups of four, a dash between two.
    public var written: String {
        var groups: [Substring] = [], rest = Substring(plain)
        while !rest.isEmpty {
            groups.append(rest.prefix(4))
            rest = rest.dropFirst(4)
        }
        return groups.joined(separator: "-")
    }

    public var description: String { "a first start's word" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: []) }
}

/// Why a word made no server anybody's.
public enum FirstStartFault: Error, Equatable, Sendable {
    /// What answered did not prove that it holds the word: the word is
    /// another's, or something answered in the server's place. The two
    /// cannot be told apart, and nothing more was sent.
    case notTheWord
    /// The server takes no word: its tries or its minutes are spent, it
    /// has its owner, or a device was paired by its word already.
    case takesNoWord
    /// Nothing answered, or nothing that could be read.
    case noAnswer
}

/// How a server with no owner is made somebody's from an app: the word it
/// said as it started is proved to it and by it, and never sent.
///
/// The proof that holds pairs this device, the server's first. It makes
/// no owner: the owner is made by the word and a password at the server's
/// own page, which the app shows next and reads nothing of.
public protocol FirstStarting: Sendable {
    /// Where the server stands with its owner. It throws a `JoiningFault`,
    /// or `CancellationError`.
    func state(at address: ServerAddress) async throws -> FirstStartState
    /// Proves the word, and is handed what is kept of the server. `name`:
    /// what the server calls itself, where it was found by it. It throws a
    /// `FirstStartFault`, or `CancellationError`.
    func start(at address: ServerAddress, named name: String?, word: FirstStartWord) async throws -> ServerLink
    /// The server's pages, beginning at the page where its owner is made,
    /// the word with the page's address: it fills the page's field, and is
    /// tried by nothing until the form is sent.
    func page(for word: FirstStartWord, of pages: ServerPages) -> ServerPages
}
