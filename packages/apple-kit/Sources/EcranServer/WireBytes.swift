import Foundation

/// How the contract writes bytes: base64 in the alphabet that is safe in an
/// address, and no padding.
struct WireBytes: Codable, Equatable, Sendable {
    let bytes: [UInt8]

    init(_ bytes: [UInt8]) { self.bytes = bytes }

    /// Nil for bytes written any other way, an end that says more than its
    /// bytes hold among them: one value has one way to be written.
    init?(_ text: String) {
        guard text.isInTheWiresAlphabet else { return nil }
        var usual = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        usual += String(repeating: "=", count: (4 - usual.utf8.count % 4) % 4)
        guard let data = Data(base64Encoded: usual) else { return nil }
        self.init(Array(data))
        guard self.text == text else { return nil }
    }

    var text: String {
        Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let read = WireBytes(try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "not bytes as the contract writes them")
        }
        self = read
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}

extension String {
    /// Letters, digits, `-` and `_`, and at least one of them.
    var isInTheWiresAlphabet: Bool {
        !isEmpty && utf8.allSatisfy {
            (0x61...0x7a).contains($0) || (0x41...0x5a).contains($0) || (0x30...0x39).contains($0) || $0 == 0x2d || $0 == 0x5f
        }
    }
}
