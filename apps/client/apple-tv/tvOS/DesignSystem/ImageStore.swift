import Storage
import UIKit

/// The catalogue's pictures, fetched once: decoded images in memory, the
/// files in the system's cache on disk. A card that scrolls back into
/// view shows its picture at once instead of asking again, which matters
/// most on the links this app is built for.
@MainActor
final class ImageStore {
    static let shared = ImageStore()

    private let decoded = NSCache<NSURL, UIImage>()
    private var loading: [URL: Task<UIImage?, Never>] = [:]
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
    func ready(_ url: URL?) -> UIImage? {
        url.flatMap { decoded.object(forKey: $0 as NSURL) }
    }

    /// Nil when it could not be fetched or is no picture.
    func image(at url: URL) async -> UIImage? {
        if let image = ready(url) { return image }
        if let task = loading[url] { return await task.value }
        let task = Task<UIImage?, Never> { [session, server] in
            // A picture of the server's catalogue is asked of the server, as
            // the server is asked; any other as it always was.
            var fetched: Data?
            switch await server?.picture(at: url) ?? .notTheServers {
            case .bytes(let data): fetched = data
            case .none: return nil
            case .notTheServers:
                guard let (data, response) = try? await session.data(from: url),
                      (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
                fetched = data
            }
            guard let fetched, let image = UIImage(data: fetched) else { return nil }
            return await image.byPreparingForDisplay() ?? image
        }
        loading[url] = task
        let image = await task.value
        loading[url] = nil
        if let image {
            let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
            decoded.setObject(image, forKey: url as NSURL, cost: cost)
        }
        return image
    }
}
