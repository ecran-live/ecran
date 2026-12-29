import CryptoKit
import Domain
import Foundation

/// The pictures of the server's catalogue, as an app's picture store asks
/// for them: from this device's own keeping where a picture was fetched
/// within a week, and from the server otherwise, with the device's
/// credential. A picture that is not the server's is none of its business.
///
/// What is kept is a file a picture in the app's caches, named by a hash
/// of its address: the system may take the folder away, and nothing but
/// a fetch is lost.
public final class ServerPictures: @unchecked Sendable {
    private let directory: URL
    private let freshFor: TimeInterval
    private let lock = NSLock()
    private var titles: (any TitleKeeping)?

    /// `directory`: where the pictures are kept on this device.
    public init(directory: URL, freshFor: TimeInterval = 7 * 24 * 3600) {
        self.directory = directory
        self.freshFor = freshFor
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// The server's catalogue the pictures are asked of, from now on.
    public func use(_ titles: (any TitleKeeping)?) {
        lock.withLock { self.titles = titles }
    }

    public enum Answer: Equatable, Sendable {
        /// Not a picture of the server's: it is fetched as any other.
        case notTheServers
        /// The server's, and there is none, or it cannot be asked now.
        case none
        case bytes(Data)
    }

    public func picture(at address: URL) async -> Answer {
        guard let titles = lock.withLock({ titles }), titles.isOwn(address) else { return .notTheServers }
        let file = directory.appendingPathComponent(Self.name(of: address))
        if let kept = try? Data(contentsOf: file),
           let written = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
           Date().timeIntervalSince(written) < freshFor {
            return .bytes(kept)
        }
        guard let fetched = await titles.bytes(at: address) else {
            // The server cannot be asked now: an older copy is better than
            // an empty frame.
            return (try? Data(contentsOf: file)).map(Answer.bytes) ?? .none
        }
        try? fetched.write(to: file, options: .atomic)
        return .bytes(fetched)
    }

    /// Everything kept here is thrown away: when the app is connected to
    /// another server, whose pictures are another's.
    public func forget() {
        for file in (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [] {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private static func name(of address: URL) -> String {
        SHA256.hash(data: Data(address.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
