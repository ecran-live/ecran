import Foundation

/// What a service answered: its status as it gave it, and the body.
public struct HTTPAnswer: Sendable {
    public let status: Int
    public let body: Data
    private let headers: [String: String]

    public init(status: Int, body: Data = Data(), headers: [String: String] = [:]) {
        self.status = status
        self.body = body
        self.headers = Dictionary(headers.map { ($0.key.lowercased(), $0.value) }) { first, _ in first }
    }

    /// A header of the answer, whatever case its name was sent in.
    public func header(_ name: String) -> String? {
        headers[name.lowercased()]
    }

    /// Throws `HTTPError.unreadable` for a body that is not this.
    public func json<T: Decodable>(_ type: T.Type) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: body)
        } catch {
            throw HTTPError.unreadable
        }
    }
}

/// One request with a deadline to a service whose statuses
/// mean something: a sign-in that is still waited for, a play already
/// told. The answer is given whatever its status; only a request that
/// got no answer throws (`HTTPError`, or `CancellationError` when the
/// caller went away). `HTTPClient` is the GET that every other adapter
/// needs and no more.
public protocol HTTPExchange: Sendable {
    func send(_ method: String, _ url: URL, headers: [String: String], body: Data?, timeout: TimeInterval) async throws -> HTTPAnswer

    /// The same, to one server alone: whoever does not show this key is sent
    /// nothing (`HTTPError.anotherKey`), and nothing is sent unencrypted.
    func held(to key: HeldKey) -> any HTTPExchange
}

public struct URLSessionHTTPExchange: HTTPExchange {
    private let session: URLSession
    private let userAgent: String
    private let followsRedirects: Bool
    private let key: HeldKey?
    /// One for each key, for as long as this is there: a connection that
    /// was made to one server is never used for another.
    private let forKeys: ForKeys

    private final class ForKeys: @unchecked Sendable {
        private let lock = NSLock()
        private var made: [HeldKey: URLSessionHTTPExchange] = [:]

        func exchange(_ key: HeldKey, make: () -> URLSessionHTTPExchange) -> URLSessionHTTPExchange {
            lock.withLock {
                if let one = made[key] { return one }
                let one = make()
                made[key] = one
                return one
            }
        }
    }

    /// `followsRedirects`: false where an address that sends on to another
    /// is not the service asked: the answer is then the redirect itself,
    /// and nothing of the request goes anywhere else.
    public init(userAgent: String, followsRedirects: Bool = true) {
        self.init(userAgent: userAgent, followsRedirects: followsRedirects, key: nil)
    }

    public func held(to key: HeldKey) -> any HTTPExchange {
        // An address that sends on to another would lead away from the key.
        forKeys.exchange(key) { URLSessionHTTPExchange(userAgent: userAgent, followsRedirects: false, key: key) }
    }

    private init(userAgent: String, followsRedirects: Bool, key: HeldKey?) {
        self.userAgent = userAgent
        self.followsRedirects = followsRedirects
        self.key = key
        forKeys = ForKeys()
        let config = URLSessionConfiguration.ephemeral
        config.httpAdditionalHeaders = ["User-Agent": userAgent]
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        // Nothing of an account is kept by the system beside what the app keeps itself.
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        session = URLSession(configuration: config)
    }

    /// What one request is held to on its way.
    private final class OneRequest: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        private let key: HeldKey?
        private let followsRedirects: Bool
        private let lock = NSLock()
        private var refused = false

        init(key: HeldKey?, followsRedirects: Bool) {
            self.key = key
            self.followsRedirects = followsRedirects
        }

        /// Another key was shown: the system says no more of it than that
        /// the request was cancelled.
        var metAnotherKey: Bool { lock.withLock { refused } }

        func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
                        completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
            guard let key, challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust else {
                return completionHandler(.performDefaultHandling, nil)
            }
            guard let trust = challenge.protectionSpace.serverTrust, key.isShown(by: trust) else {
                lock.withLock { refused = true }
                return completionHandler(.cancelAuthenticationChallenge, nil)
            }
            completionHandler(.useCredential, URLCredential(trust: trust))
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
            completionHandler(followsRedirects ? request : nil)
        }
    }

    public func send(_ method: String, _ url: URL, headers: [String: String], body: Data?, timeout: TimeInterval) async throws -> HTTPAnswer {
        if key != nil, url.scheme != "https" { throw HTTPError.unreachable("this server is spoken to encrypted alone") }
        let one = OneRequest(key: key, followsRedirects: followsRedirects)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.httpBody = body
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request, delegate: one)
        } catch let error as URLError where error.code == .cancelled {
            if one.metAnotherKey { throw HTTPError.anotherKey }
            throw CancellationError()
        } catch let error as URLError where error.code == .timedOut {
            throw HTTPError.timedOut(seconds: Int(timeout))
        } catch let error as URLError where key == nil && HTTPError.insecure.contains(error.code) {
            // Where no key is held to, the certificate is the system's to
            // look at, and this is all it says of one it does not take.
            throw HTTPError.notSecure(host: url.host ?? "")
        } catch let error as URLError {
            // `localizedDescription` has no URL in it; `userInfo` does.
            throw HTTPError.unreachable(error.localizedDescription)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw HTTPError.unreachable("the request failed")
        }
        guard let http = response as? HTTPURLResponse else { throw HTTPError.unreadable }
        var named: [String: String] = [:]
        for (name, value) in http.allHeaderFields {
            if let name = name as? String, let value = value as? String { named[name] = value }
        }
        return HTTPAnswer(status: http.statusCode, body: data, headers: named)
    }
}
