import Foundation

/// A release's list, as it was read: each file's name, size and SHA-256,
/// under the release's version. The list is what is signed, by a key of
/// the project's, so a file is the project's when its line is in a list
/// that is signed.
///
/// It is read as the server reads one (`domain.ReadRelease` there), and
/// both are held to the same vectors.
public struct Release: Equatable, Sendable {
    public let version: ReleaseVersion
    /// The day of the commit the release was built from, as the list
    /// writes it: `2026-01-31`.
    public let day: String
    /// The lowest safe version: every version of the list's kind below it
    /// has a fault of security that a newer one mends.
    public let safe: ReleaseVersion
    public let files: [ReleaseFile]

    /// The most files a list names, and the most characters a file's name
    /// has and bytes a file is said to have.
    public static let filesMost = 64
    static let nameMost = 96
    static let sizeMost: Int64 = 1 << 40
    /// What a list's signature is made for: a signature the same key made
    /// for anything else does not hold a list.
    public static let namespace = "ecran-release"

    static let head = Array("ecran-release 1".utf8)

    /// Reads a list, strictly: a list is signed as its bytes stand, so
    /// there is one way to write one.
    ///
    ///     ecran-release 1
    ///     version 0.1.0
    ///     day 2026-01-31
    ///     safe 0.1.0
    ///     <the SHA-256, 64 characters>  <the size in bytes>  <the file's name>
    ///
    /// Every line ended by a line feed, two spaces between a file's three;
    /// at least one file and at most `filesMost`, their names in order and
    /// none twice. Anything else is no list.
    public init?(_ text: Data) {
        let bytes = [UInt8](text)
        guard let last = bytes.last, last == 0x0A else { return nil }
        let lines = bytes[..<(bytes.count - 1)].split(separator: 0x0A, omittingEmptySubsequences: false)
        guard lines.count >= 5, lines.count <= 4 + Self.filesMost, lines[0].elementsEqual(Self.head) else { return nil }
        guard let written = Self.after("version ", in: lines[1]), let version = ReleaseVersion(bytes: Array(written)), !version.isNone else { return nil }
        guard let written = Self.after("day ", in: lines[2]), let day = Self.day(written) else { return nil }
        guard let written = Self.after("safe ", in: lines[3]), let safe = ReleaseVersion(bytes: Array(written)), Self.isSafe(safe, of: version) else { return nil }
        var files: [ReleaseFile] = []
        var before: ArraySlice<UInt8>?
        for line in lines[4...] {
            let parts = Bytes.split(line, by: [0x20, 0x20])
            guard parts.count == 3, Self.isHash(parts[0]), Self.isName(parts[2]), let size = Self.size(parts[1]) else { return nil }
            if let before, !before.lexicographicallyPrecedes(parts[2]) { return nil }
            before = parts[2]
            files.append(ReleaseFile(name: String(decoding: parts[2], as: UTF8.self), size: size, sha256: String(decoding: parts[0], as: UTF8.self)))
        }
        self.version = version
        self.day = day
        self.safe = safe
        self.files = files
    }

    /// The line of the file of this name, where the list has one.
    public func file(named name: String) -> ReleaseFile? {
        files.first { $0.name == name }
    }

    /// Takes apart what the update feed gives: a list, and after it the
    /// lines of its signature. Neither is read here.
    public static func split(_ answer: Data) -> (list: Data, signature: Data)? {
        let bytes = [UInt8](answer)
        guard let at = Bytes.first(Array("\n-----BEGIN SSH SIGNATURE-----\n".utf8), in: bytes[...]) else { return nil }
        return (Data(bytes[...at]), Data(bytes[(at + 1)...]))
    }

    /// Whether a list of a version may say this lowest safe version: one
    /// that is a release's, not above the list's own, and of a stable list
    /// a stable one, since a stable release is held to no beta's number.
    static func isSafe(_ safe: ReleaseVersion, of version: ReleaseVersion) -> Bool {
        !safe.isNone && !safe.isAfter(version) && (version.isBeta || !safe.isBeta)
    }

    private static func after(_ word: String, in line: ArraySlice<UInt8>) -> ArraySlice<UInt8>? {
        let word = Array(word.utf8)
        return Bytes.begins(line, with: word) ? line.dropFirst(word.count) : nil
    }

    /// A day as the list writes one, four digits, two and two, and a day
    /// that there is.
    private static func day(_ written: ArraySlice<UInt8>) -> String? {
        let bytes = Array(written)
        guard bytes.count == 10, bytes[4] == UInt8(ascii: "-"), bytes[7] == UInt8(ascii: "-") else { return nil }
        func number(_ range: Range<Int>) -> Int? {
            var number = 0
            for digit in bytes[range] {
                guard digit >= UInt8(ascii: "0"), digit <= UInt8(ascii: "9") else { return nil }
                number = number * 10 + Int(digit - UInt8(ascii: "0"))
            }
            return number
        }
        guard let year = number(0..<4), let month = number(5..<7), let day = number(8..<10), month >= 1, month <= 12, day >= 1 else { return nil }
        let leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
        let days = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        guard day <= days[month - 1] else { return nil }
        return String(decoding: bytes, as: UTF8.self)
    }

    private static func isHash(_ given: ArraySlice<UInt8>) -> Bool {
        given.count == 64 && given.allSatisfy { ($0 >= UInt8(ascii: "0") && $0 <= UInt8(ascii: "9")) || ($0 >= UInt8(ascii: "a") && $0 <= UInt8(ascii: "f")) }
    }

    private static func isName(_ given: ArraySlice<UInt8>) -> Bool {
        guard !given.isEmpty, given.count <= nameMost else { return false }
        for (at, byte) in given.enumerated() {
            let letter = (byte >= UInt8(ascii: "a") && byte <= UInt8(ascii: "z")) || (byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9"))
            if !letter && (at == 0 || (byte != UInt8(ascii: ".") && byte != UInt8(ascii: "-"))) { return false }
        }
        return true
    }

    /// A size as it is written one way: digits, none before it that is a
    /// zero, from 1 to the most.
    private static func size(_ given: ArraySlice<UInt8>) -> Int64? {
        guard !given.isEmpty, given.count <= 13, given.first != UInt8(ascii: "0") else { return nil }
        var size: Int64 = 0
        for digit in given {
            guard digit >= UInt8(ascii: "0"), digit <= UInt8(ascii: "9") else { return nil }
            size = size * 10 + Int64(digit - UInt8(ascii: "0"))
        }
        return size >= 1 && size <= sizeMost ? size : nil
    }
}

/// One file of a release: a line of its list.
public struct ReleaseFile: Equatable, Sendable {
    public let name: String
    public let size: Int64
    /// The file's hash, in small hexadecimal letters.
    public let sha256: String

    public init(name: String, size: Int64, sha256: String) {
        self.name = name
        self.size = size
        self.sha256 = sha256
    }

    /// Whether bytes of this size and this hash are the file: both as the
    /// line says them. Where a file came from proves nothing of it.
    public func holds(size: Int64, sha256: String) -> Bool {
        size == self.size && sha256 == self.sha256
    }
}
