import Foundation

// Other people's JSON: one odd field or one odd entry must not empty a
// screen. The adapters decode what they need and let the rest go.

/// An array that drops the elements it cannot decode instead of failing
/// whole.
public struct Lossy<Element: Decodable>: Decodable {
    public let elements: [Element]

    private struct Skipped: Decodable {}

    public init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        var kept: [Element] = []
        while !container.isAtEnd {
            if let element = try? container.decode(Element.self) {
                kept.append(element)
            } else {
                _ = try? container.decode(Skipped.self)
            }
        }
        elements = kept
    }
}

public extension KeyedDecodingContainer {
    /// A string, or a number as one; nil for anything else, and for "".
    func text(_ key: Key) -> String? {
        if let string = try? decode(String.self, forKey: key) {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let int = try? decode(Int.self, forKey: key) { return String(int) }
        if let double = try? decode(Double.self, forKey: key) { return String(double) }
        return nil
    }

    /// A whole number, or a string that is one.
    func whole(_ key: Key) -> Int? {
        if let int = try? decode(Int.self, forKey: key) { return int }
        if let string = try? decode(String.self, forKey: key) { return Int(string) }
        return nil
    }

    func link(_ key: Key) -> URL? {
        text(key).flatMap(URL.init(string:))
    }

    func texts(_ key: Key) -> [String] {
        (try? decode([String].self, forKey: key)) ?? []
    }
}
