import Foundation

/// A line the server wrote, as the app understands it. The sentences are
/// the server's own (`apps/server/core/cmd/ecran-server/testdata/said`, which
/// the server's tests hold to what it writes and this package's tests read).
public enum Said: Equatable, Sendable {
    /// A first start's word. It is in this case and nowhere else.
    case word(String)
    /// Where a browser on this machine opens the server.
    case opensAt(URL)
    /// The server listens: it runs.
    case listens
    /// A newer version of the server is out.
    case newer(String)
    /// A version is out that mends a fault of security in the one that runs.
    case mends(String)
    /// The image of a newer version is fetched and held to the project's
    /// signed list: it can be installed.
    case fetched(String)
    /// The server's owner asked for that version to be installed now, or
    /// the server did by itself.
    case install(String)
    /// The server did not start, and why.
    case refused(String)
    /// Anything else.
    case line
}

/// One line of the server's, with what of it may be kept for its owner to
/// read later. A first start's word is never in `written`.
public struct Line: Equatable, Sendable {
    public let said: Said
    public let written: String

    public init(said: Said, written: String) {
        self.said = said
        self.written = written
    }
}

/// Reads what the server writes, as its bytes come.
public struct Reading: Sendable {
    /// A line is read to this many bytes; the rest of it is passed over.
    public static let lineMost = 4096
    /// What stands in a word's place in what is kept.
    public static let wordWritten = "    (the word: handed to the browser, and kept nowhere)"

    private var held: [UInt8] = []
    private var cut = false
    private var wordComes = false

    public init() {}

    public mutating func take(_ bytes: Data) -> [Line] {
        var lines: [Line] = []
        for byte in bytes {
            if byte == 0x0A {
                lines.append(read(String(decoding: held, as: UTF8.self), cut: cut))
                held.removeAll(keepingCapacity: true)
                cut = false
            } else if held.count < Self.lineMost {
                held.append(byte)
            } else {
                cut = true
            }
        }
        return lines
    }

    private mutating func read(_ whole: String, cut: Bool) -> Line {
        let line = whole.hasSuffix("\r") ? String(whole.dropLast()) : whole
        // The word is the first line after the sentence that asks for it
        // that is not empty, set in, alone. Whatever stands there is not
        // kept, a word or not.
        if wordComes {
            if line.isEmpty { return Line(said: .line, written: line) }
            wordComes = false
            let bare = line.trimmingCharacters(in: .whitespaces)
            if !cut, line.hasPrefix("    "), Self.couldBeAWord(bare) {
                return Line(said: .word(bare), written: Self.wordWritten)
            }
            return Line(said: .line, written: Self.wordWritten)
        }
        if cut { return Line(said: .line, written: line) }
        if line.hasSuffix("type this word:") {
            wordComes = true
            return Line(said: .line, written: line)
        }
        if let rest = Self.after("On this machine, open it at ", in: line), let url = Opening.local(rest) {
            return Line(said: .opensAt(url), written: line)
        }
        if let why = Self.after("ecran-server: ", in: line), !why.isEmpty {
            return Line(said: .refused(why), written: line)
        }
        if let rest = Self.unstamped(line) {
            let words = rest.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
            if words.count == 5, words[0] == "ecran-server", words[2] == "listens", words[3] == "on" {
                return Line(said: .listens, written: line)
            }
            // "version 0.2.0 of the server is out; this one is 0.1.0"
            if words.count == 11, words[0] == "version", Self.isVersion(words[1]),
               words[2...6].joined(separator: " ") == "of the server is out;" {
                return Line(said: .newer(words[1]), written: line)
            }
            // "version 0.2.0 of the server is fetched, and can be installed; this one is 0.1.0"
            if words.count == 15, words[0] == "version", Self.isVersion(words[1]),
               words[2...10].joined(separator: " ") == "of the server is fetched, and can be installed;" {
                return Line(said: .fetched(words[1]), written: line)
            }
            // "version 0.2.0 of the server is to be installed now; this one is 0.1.0"
            if words.count == 14, words[0] == "version", Self.isVersion(words[1]),
               words[2...9].joined(separator: " ") == "of the server is to be installed now;" {
                return Line(said: .install(words[1]), written: line)
            }
            // "version 0.2.1 of the server is out, a security fix; this one is 0.2.0"
            if words.count == 14, words[0] == "version", Self.isVersion(words[1]),
               words[2...9].joined(separator: " ") == "of the server is out, a security fix;" {
                return Line(said: .mends(words[1]), written: line)
            }
        }
        return Line(said: .line, written: line)
    }

    /// A word as the server writes one: capital letters, digits and dashes.
    static func couldBeAWord(_ text: String) -> Bool {
        guard (16...64).contains(text.utf8.count) else { return false }
        return text.utf8.allSatisfy { ($0 >= 0x41 && $0 <= 0x5A) || ($0 >= 0x30 && $0 <= 0x39) || $0 == 0x2D }
    }

    /// A version as the server writes one: three numbers, and of a beta
    /// "-beta." and its own number after them.
    static func isVersion(_ text: String) -> Bool {
        func isNumber(_ part: Substring) -> Bool {
            !part.isEmpty && part.count <= 5 && part.utf8.allSatisfy { $0 >= 0x30 && $0 <= 0x39 }
        }
        var numbers = Substring(text)
        if let beta = text.range(of: "-beta.") {
            guard isNumber(text[beta.upperBound...]) else { return false }
            numbers = text[..<beta.lowerBound]
        }
        let parts = numbers.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 3 && parts.allSatisfy(isNumber)
    }

    static func after(_ start: String, in line: String) -> String? {
        line.hasPrefix(start) ? String(line.dropFirst(start.count)) : nil
    }

    /// A line of the server's log without its day and time
    /// ("2026/01/31 12:00:00 "), or nothing where it has none.
    static func unstamped(_ line: String) -> String? {
        let bytes = Array(line.utf8)
        let shape = Array("dddd/dd/dd dd:dd:dd ".utf8)
        guard bytes.count > shape.count else { return nil }
        for (index, wanted) in shape.enumerated() {
            let byte = bytes[index]
            if wanted == 0x64 {
                guard byte >= 0x30, byte <= 0x39 else { return nil }
            } else if byte != wanted {
                return nil
            }
        }
        return String(decoding: bytes[shape.count...], as: UTF8.self)
    }
}
