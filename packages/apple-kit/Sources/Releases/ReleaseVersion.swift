/// The version of a release: three numbers, and of a beta its own number
/// after them, from 1. A release is stable or a beta by the shape of its
/// version, and said so nowhere else.
///
/// It is read as the server reads one, and both are held to the same
/// vectors (`packages/contract/vectors/release.json`).
public struct ReleaseVersion: Equatable, Hashable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int
    /// 0 for a stable release.
    public let beta: Int

    /// The version of no release: what an app built from the repository
    /// says it is.
    public static let none = ReleaseVersion(major: 0, minor: 0, patch: 0, beta: 0)

    init(major: Int, minor: Int, patch: Int, beta: Int) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.beta = beta
    }

    /// Reads a version as it is written, "0.1.0" or "0.1.0-beta.2": three
    /// numbers of at most five digits, a dot between two, none with a zero
    /// before it; and of a beta "-beta." and a number from 1, written the
    /// same way. No other word is a version's. 0.0.0 is the version of no
    /// release, and has no beta.
    public init?(_ written: String) {
        self.init(bytes: Array(written.utf8))
    }

    init?(bytes: [UInt8]) {
        var numbers = bytes[...]
        var last: ArraySlice<UInt8>?
        if let mark = Bytes.first(Self.word, in: bytes[...]) {
            numbers = bytes[..<mark]
            last = bytes[(mark + Self.word.count)...]
        }
        let parts = numbers.split(separator: UInt8(ascii: "."), omittingEmptySubsequences: false)
        guard parts.count == 3,
              let major = Self.number(parts[0]), let minor = Self.number(parts[1]), let patch = Self.number(parts[2]) else { return nil }
        var beta = 0
        if let last {
            guard let number = Self.number(last), number > 0, major + minor + patch > 0 else { return nil }
            beta = number
        }
        self.init(major: major, minor: minor, patch: patch, beta: beta)
    }

    /// What stands between a beta's three numbers and its own: the one
    /// word a version has.
    static let word = Array("-beta.".utf8)

    private static func number(_ part: ArraySlice<UInt8>) -> Int? {
        guard !part.isEmpty, part.count <= 5, part.count == 1 || part.first != UInt8(ascii: "0") else { return nil }
        var number = 0
        for digit in part {
            guard digit >= UInt8(ascii: "0"), digit <= UInt8(ascii: "9") else { return nil }
            number = number * 10 + Int(digit - UInt8(ascii: "0"))
        }
        return number
    }

    public var description: String {
        beta > 0 ? "\(major).\(minor).\(patch)-beta.\(beta)" : "\(major).\(minor).\(patch)"
    }

    public var isNone: Bool { self == .none }
    public var isBeta: Bool { beta > 0 }

    /// The kind of release a version is of, which is the channel it is
    /// released on.
    public var kind: UpdateChannel { isBeta ? .beta : .stable }

    /// Whether this version is a newer one than the other: by the three
    /// numbers, and where they are the same a beta is before its stable
    /// release and after the betas of a lower number.
    public func isAfter(_ other: ReleaseVersion) -> Bool {
        if major != other.major { return major > other.major }
        if minor != other.minor { return minor > other.minor }
        if patch != other.patch { return patch > other.patch }
        if beta == other.beta { return false }
        if beta == 0 || other.beta == 0 { return beta == 0 }
        return beta > other.beta
    }
}

/// Which releases are followed: the stable ones, or the betas too. It is
/// also the kind a release is.
public enum UpdateChannel: String, Sendable, CaseIterable {
    case stable
    case beta
}

/// What somebody wants to be told of: every newer release, those alone
/// that mend a fault of security in the version that runs, or nothing, and
/// then nobody is asked.
public enum UpdateCheck: String, Sendable, CaseIterable {
    case all
    case security
    case off
}

/// Bytes, looked through as bytes: a list and a signature are held as they
/// stand, and a letter that is drawn the same is not the same byte.
enum Bytes {
    /// Where a run of bytes first stands in another.
    static func first(_ wanted: [UInt8], in bytes: ArraySlice<UInt8>) -> Int? {
        guard !wanted.isEmpty, bytes.count >= wanted.count else { return nil }
        var at = bytes.startIndex
        while at <= bytes.endIndex - wanted.count {
            if bytes[at..<(at + wanted.count)].elementsEqual(wanted) { return at }
            at += 1
        }
        return nil
    }

    /// The parts between a run of bytes, each time it stands there: the
    /// empty ones too.
    static func split(_ bytes: ArraySlice<UInt8>, by mark: [UInt8]) -> [ArraySlice<UInt8>] {
        var parts: [ArraySlice<UInt8>] = []
        var rest = bytes
        while let at = first(mark, in: rest) {
            parts.append(rest[..<at])
            rest = rest[(at + mark.count)...]
        }
        parts.append(rest)
        return parts
    }

    static func begins(_ bytes: ArraySlice<UInt8>, with wanted: [UInt8]) -> Bool {
        bytes.count >= wanted.count && bytes.prefix(wanted.count).elementsEqual(wanted)
    }

    static func ends(_ bytes: ArraySlice<UInt8>, with wanted: [UInt8]) -> Bool {
        bytes.count >= wanted.count && bytes.suffix(wanted.count).elementsEqual(wanted)
    }

    /// Without the spaces, tabs and line ends about it.
    static func trimmed(_ bytes: ArraySlice<UInt8>) -> ArraySlice<UInt8> {
        var rest = bytes
        while let first = rest.first, isSpace(first) { rest = rest.dropFirst() }
        while let last = rest.last, isSpace(last) { rest = rest.dropLast() }
        return rest
    }

    static func isSpace(_ byte: UInt8) -> Bool {
        byte == 0x20 || (byte >= 0x09 && byte <= 0x0D)
    }
}
