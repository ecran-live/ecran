import CoreGraphics
import Foundation
import ImageIO
import Storage

/// The catalogue's pictures, fetched once: decoded pictures in memory,
/// the files in the system's cache on disk. A card that scrolls back
/// into view shows its picture at once instead of asking again.
@MainActor
final class ImageStore {
    static let shared = ImageStore()

    private let decoded = NSCache<NSURL, CGImage>()
    private var loading: [URL: Task<CGImage?, Never>] = [:]
    private let session: URLSession
    /// Where the pictures of the server's catalogue are asked for: set by
    /// the app's root. Nil: every picture is fetched by its address alone.
    var server: ServerPictures?

    private init() {
        decoded.totalCostLimit = 160 * 1024 * 1024
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(memoryCapacity: 16 * 1024 * 1024, diskCapacity: 400 * 1024 * 1024)
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.timeoutIntervalForRequest = 20
        session = URLSession(configuration: config)
    }

    /// The picture if it is already in memory.
    func ready(_ url: URL?) -> CGImage? {
        url.flatMap { decoded.object(forKey: $0 as NSURL) }
    }

    /// Nil when it could not be fetched or is no picture.
    func image(at url: URL) async -> CGImage? {
        if let image = ready(url) { return image }
        if let task = loading[url] { return await task.value }
        let task = Task<CGImage?, Never> { [session, server] in
            // A picture of the server's catalogue is asked of the server, as
            // the server is asked; any other as it always was.
            switch await server?.picture(at: url) ?? .notTheServers {
            case .bytes(let data): return Self.decode(data)
            case .none: return nil
            case .notTheServers: break
            }
            guard let (data, response) = try? await session.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return Self.decode(data)
        }
        loading[url] = task
        let image = await task.value
        loading[url] = nil
        if let image {
            decoded.setObject(image, forKey: url as NSURL, cost: image.bytesPerRow * image.height)
        }
        return image
    }

    /// Decoded here, away from the screen's own thread, and whole: the
    /// first drawing of a picture then waits for nothing.
    private nonisolated static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let whole = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        return CGImageSourceCreateImageAtIndex(source, 0, whole)
    }
}
