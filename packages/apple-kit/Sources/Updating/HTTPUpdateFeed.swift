import Foundation
import Networking
import Releases

/// The update feed, asked over HTTPS: the one adapter that does. Each ask
/// is a request of its own that follows nobody on, keeps nothing and says
/// what the app is (`UpdateFeed.asker`), never which version runs. Where
/// it asks is `UpdateFeed`'s to say, and what an answer is worth is not
/// judged here: a list is handed on as it came, to be held to its
/// signature; a file's bytes as they come, to be held to their line.
///
/// No failure of this carries an address or a byte of what the host said.
public struct HTTPUpdateFeed: UpdateFeedAsking {
    private let download: any HTTPDownload

    public init(download: any HTTPDownload) {
        self.download = download
    }

    /// Bytes as they come, put together behind a lock.
    private final class Gathered: @unchecked Sendable {
        private let lock = NSLock()
        private var bytes = Data()

        func add(_ more: Data) { lock.withLock { bytes.append(more) } }
        var all: Data { lock.withLock { bytes } }
    }

    public func list(of kind: UpdateChannel) async throws(NotHeard) -> Data? {
        let gathered = Gathered()
        let ended: Downloaded
        do {
            ended = try await download.get(UpdateFeed.address(of: kind), most: Int64(UpdateFeed.answerMost),
                                           timeout: UpdateFeed.answerWait, within: UpdateFeed.answerWait) { gathered.add($0) }
        } catch {
            throw .notReached
        }
        switch ended {
        case .status(200): return gathered.all
        // The feed says that it has no release of the kind.
        case .status(404): return nil
        case .longer: throw .tooLarge
        case .status, .notTaken: throw .nothingToGive
        }
    }

    public func file(_ file: ReleaseFile, of version: ReleaseVersion, into: @escaping @Sendable (Data) throws -> Void) async throws(NotFetched) {
        let ended: Downloaded
        do {
            // Never a byte more than the line says: what is longer is not
            // the file, however it begins.
            ended = try await download.get(UpdateFeed.address(of: file, in: version), most: file.size,
                                           timeout: UpdateFeed.answerWait, within: UpdateFeed.fileWait, into: into)
        } catch {
            throw .notReached
        }
        switch ended {
        case .status(200): return
        case .longer: throw .notTheFile
        case .notTaken: throw .notKept
        case .status: throw .notThere
        }
    }
}
