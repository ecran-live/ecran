import Foundation

/// The contract's vectors of a release's list, read where they are in the
/// repository: the server's tests are held to the same file.
struct ReleaseVectors: Decodable {
    struct Signature: Decodable {
        struct Case: Decodable { let what: String, namespace: String?, keys: String?, text: String?, signature: String? }
        let namespace: String, keys: String, text: String, signature: String
        let held: [Case], refused: [Case]
    }
    struct Versions: Decodable { let ordered: [String], refused: [String] }
    struct Lists: Decodable {
        struct File: Decodable { let name: String, size: Int64, sha256: String }
        struct Read: Decodable { let what: String, text: String, version: String, day: String, safe: String, files: [File] }
        struct Refused: Decodable { let what: String, text: String }
        let read: [Read], refused: [Refused]
    }
    struct Feed: Decodable {
        struct Split: Decodable { let what: String, answer: String, list: String, signature: String }
        struct Refused: Decodable { let what: String, answer: String }
        let split: [Split], refused: [Refused]
    }
    struct Hearing: Decodable {
        struct List: Decodable { let version: String, safe: String }
        struct Case: Decodable {
            let what: String, own: String, channel: String, check: String
            let stable: List?, beta: List?
            let newest: String, mends: String, unsafe: Bool, tells: Bool, told: String?
        }
        let cases: [Case]
    }
    let signature: Signature
    let versions: Versions
    let lists: Lists
    let feed: Feed
    let hearing: Hearing

    static func read() throws -> ReleaseVectors {
        try JSONDecoder().decode(ReleaseVectors.self, from: Data(contentsOf: root().appendingPathComponent("packages/contract/vectors/release.json")))
    }
}

/// The repository's root: this file, its folder, Tests, apple-kit,
/// packages, and the folder they are in.
func root() -> URL {
    (0..<5).reduce(URL(fileURLWithPath: #filePath)) { path, _ in path.deletingLastPathComponent() }
}
