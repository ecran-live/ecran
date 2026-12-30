import Foundation

/// The contract's files of vectors, read where they are in the
/// repository: the server's tests are held to the same ones.
struct DraftVectors: Decodable {
    struct Strings: Decodable {
        struct Prepended: Decodable { let data: Hex, out: Hex }
        struct Catenated: Decodable { let parts: [Hex], out: Hex }
        struct Transcript: Decodable { let ya: Hex, ada: Hex, yb: Hex, adb: Hex, out: Hex }
        let prepend_len: [Prepended]
        let lv_cat: [Catenated]
        let transcript: [Transcript]
    }
    struct Generator: Decodable { let prs: Hex, ci: Hex, sid: Hex, string: Hex, hash: Hex, point: Hex }
    struct Exchange: Decodable { let ya: Hex, ada: Hex, Ya: Hex, yb: Hex, adb: Hex, Yb: Hex, K: Hex, ISK: Hex }
    struct LowOrder: Decodable {
        struct Point: Decodable { let u: Hex, out: Hex? }
        let scalar: Hex
        let points: [Point]
    }
    let strings: Strings
    let generator: Generator
    let exchange: Exchange
    let low_order: LowOrder

    static func read() throws -> DraftVectors { try readVectors("cpace-x25519-sha512.json") }
}

struct WholePairing: Decodable {
    struct Side: Decodable { let scalar: Hex, message: Hex }
    struct Proofs: Decodable { let server: Hex, device: Hex }
    struct Seal: Decodable { let label: String, key: Hex, plain: String, sealed: Hex }
    struct Sealed: Decodable { let by_the_device: Seal, by_the_server: Seal }
    let code: String
    let channel: Hex, session: Hex, key: Hex
    let device: Side, server: Side
    let proofs: Proofs
    let sealed: Sealed

    static func read() throws -> WholePairing { try readVectors("pairing.json") }
}

/// One whole first start from an app: the pairing's own shape, with the
/// word in the code's place and what a server keeps of it.
struct WholeFirstStart: Decodable {
    let word: String
    let held: Hex, channel: Hex, session: Hex, key: Hex
    let device: WholePairing.Side, server: WholePairing.Side
    let proofs: WholePairing.Proofs
    let sealed: WholePairing.Sealed

    static func read() throws -> WholeFirstStart { try readVectors("first-start.json") }
}

/// Bytes, written as hex in the files.
struct Hex: Decodable {
    let bytes: [UInt8]

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = Array(try container.decode(String.self).utf8)
        guard text.count.isMultiple(of: 2) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "half a byte")
        }
        bytes = try stride(from: 0, to: text.count, by: 2).map { at in
            guard let byte = UInt8(String(decoding: text[at..<at + 2], as: UTF8.self), radix: 16) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "not hex")
            }
            return byte
        }
    }
}

private func readVectors<File: Decodable>(_ name: String) throws -> File {
    // This file, its folder, Tests, apple-kit, packages: the root.
    let root = (0..<5).reduce(URL(fileURLWithPath: #filePath)) { path, _ in path.deletingLastPathComponent() }
    let file = root.appendingPathComponent("packages/contract/vectors/\(name)")
    return try JSONDecoder().decode(File.self, from: Data(contentsOf: file))
}
