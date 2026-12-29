import Foundation

/// How a GET failed. It names no URL.
public enum HTTPError: Error, Equatable, Sendable {
    case timedOut(seconds: Int)
    /// The system's own words for why (no route, no DNS, TLS, …).
    case unreachable(String)
    case status(Int)
    /// A 200 whose body is not what was asked for.
    case unreadable
    /// Who answers there shows another key than the one held to. Nothing
    /// was sent to it.
    case anotherKey
    /// The system made no secure connection to that name: its certificate's
    /// days are over, it is for another name, or nobody the system knows
    /// vouches for it. The system does not always say which, and the app
    /// says none of them apart.
    case notSecure(host: String)

    /// What the system says where it made no secure connection to a name
    /// whose certificate it looks at itself.
    static let insecure: Set<URLError.Code> = [.secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted,
                                               .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid]

    /// The failure as a sentence about `who` ("the server", "Trakt").
    public func words(who: String) -> String {
        let capitalised = who.prefix(1).uppercased() + who.dropFirst()
        switch self {
        case .timedOut(let seconds): return "\(capitalised) did not answer within \(seconds) s."
        case .unreachable(let why): return "Could not reach \(who): \(why)"
        case .status(let code): return "\(capitalised) answered HTTP \(code)."
        case .unreadable: return "\(capitalised) sent an answer this app cannot read."
        case .anotherKey: return "Another server answers where \(who) did."
        case .notSecure(let host): return "No secure connection could be made to \(host): its certificate may be over, or for another name."
        }
    }
}

/// One GET with a deadline (no wait without one). Throws
/// `HTTPError`, or `CancellationError` when the caller went away.
public protocol HTTPClient: Sendable {
    func get(_ url: URL, timeout: TimeInterval) async throws -> Data
}

public extension HTTPClient {
    func json<T: Decodable>(_ type: T.Type, from url: URL, timeout: TimeInterval) async throws -> T {
        let data = try await get(url, timeout: timeout)
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw HTTPError.unreadable
        }
    }
}

public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(userAgent: String) {
        let config = URLSessionConfiguration.default
        config.httpAdditionalHeaders = ["User-Agent": userAgent]
        config.waitsForConnectivity = false
        // Every answer is asked for afresh: the server and the catalogue
        // keep their own caches, and "Try again" must really ask again.
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        session = URLSession(configuration: config)
    }

    public func get(_ url: URL, timeout: TimeInterval) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError where error.code == .timedOut {
            throw HTTPError.timedOut(seconds: Int(timeout))
        } catch let error as URLError where HTTPError.insecure.contains(error.code) {
            throw HTTPError.notSecure(host: url.host ?? "")
        } catch let error as URLError {
            // `localizedDescription` has no URL in it; `userInfo` does.
            throw HTTPError.unreachable(error.localizedDescription)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw HTTPError.unreachable("the request failed")
        }
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw HTTPError.status(http.statusCode)
        }
        return data
    }
}
