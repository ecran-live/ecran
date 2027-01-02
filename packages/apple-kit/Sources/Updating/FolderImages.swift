import CryptoKit
import Foundation
import Releases

/// A newer version's image, kept in one folder of the app's own: one file
/// at the most, under the release's own name for it, and under
/// `coming.new-file` while one comes. A name is a release's file's and no
/// path: nothing is written or read outside the folder.
public final class FolderImages: UpdateImages, @unchecked Sendable {
    /// What a file is called while it comes: no release's file has the
    /// name.
    static let coming = "coming.new-file"

    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// The file of this name in the folder; nothing where the name is not
    /// one a release's list writes, which has no stroke and begins with a
    /// letter or a digit.
    private func file(_ name: String) -> URL? {
        let letters = name.utf8.allSatisfy { ($0 >= 0x61 && $0 <= 0x7A) || ($0 >= 0x30 && $0 <= 0x39) || $0 == 0x2E || $0 == 0x2D }
        guard !name.isEmpty, name.utf8.count <= 96, letters, name.utf8.first != 0x2E, name.utf8.first != 0x2D else { return nil }
        return folder.appendingPathComponent(name, isDirectory: false)
    }

    public func kept(_ name: String) -> (size: Int64, sha256: String)? {
        guard let file = file(name), let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        var hash = SHA256()
        var size: Int64 = 0
        while let part = try? handle.read(upToCount: 1 << 20), !part.isEmpty {
            hash.update(data: part)
            size += Int64(part.count)
        }
        return (size, Self.hex(hash.finalize()))
    }

    public func begin() throws -> any ComingImage {
        empty()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let coming = folder.appendingPathComponent(Self.coming, isDirectory: false)
        guard FileManager.default.createFile(atPath: coming.path, contents: nil) else { throw CocoaError(.fileWriteUnknown) }
        return Coming(at: coming, handle: try FileHandle(forWritingTo: coming)) { [self] name in file(name) }
    }

    public func open(_ name: String) -> FileHandle? {
        file(name).flatMap { try? FileHandle(forReadingFrom: $0) }
    }

    @discardableResult public func empty() -> Bool {
        let files = FileManager.default
        for name in (try? files.contentsOfDirectory(atPath: folder.path)) ?? [] {
            try? files.removeItem(at: folder.appendingPathComponent(name))
        }
        return ((try? files.contentsOfDirectory(atPath: folder.path)) ?? []).isEmpty
    }

    static func hex(_ digest: SHA256.Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }

    /// The file that comes: its bytes hashed as they are written.
    private final class Coming: ComingImage, @unchecked Sendable {
        private let at: URL
        private let handle: FileHandle
        private let named: (String) -> URL?
        private let lock = NSLock()
        private var hash = SHA256()
        private var size: Int64 = 0
        private var sum: String?

        init(at: URL, handle: FileHandle, named: @escaping (String) -> URL?) {
            self.at = at
            self.handle = handle
            self.named = named
        }

        func write(_ bytes: Data) throws {
            try lock.withLock {
                guard sum == nil else { throw CocoaError(.fileWriteUnknown) }
                try handle.write(contentsOf: bytes)
                hash.update(data: bytes)
                size += Int64(bytes.count)
            }
        }

        func end() throws -> (size: Int64, sha256: String) {
            try lock.withLock {
                if sum == nil {
                    try handle.synchronize()
                    try handle.close()
                    sum = FolderImages.hex(hash.finalize())
                }
                return (size, sum ?? "")
            }
        }

        func keep(as name: String) throws {
            try lock.withLock {
                guard sum != nil, let file = named(name) else { throw CocoaError(.fileWriteUnknown) }
                try FileManager.default.moveItem(at: at, to: file)
            }
        }
    }
}
