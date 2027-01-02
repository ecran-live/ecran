import Foundation

/// How a GET whose body is handed on as it comes ended.
public enum Downloaded: Equatable, Sendable {
    /// The service answered this status. Where it is 200 its body was
    /// handed on whole; where it is anything else, none of it was.
    case status(Int)
    /// More came than the most that is taken: the request was ended, and
    /// what was handed on is not the body whole.
    case longer
    /// Whoever takes the body refused a part of it: the request was ended.
    case notTaken
}

/// One GET whose body is handed on as it comes, and never more of it than
/// a most: for an answer that is held to a size before it is looked at,
/// and for a file that is too large to hold in memory. An address that
/// sends on to another is not followed: the answer is then that status,
/// and nothing is asked of anybody else. Throws `HTTPError` where no
/// answer came, or `CancellationError` when the caller went away.
public protocol HTTPDownload: Sendable {
    /// `timeout`: the most the request waits for the next bytes; `within`:
    /// the most it takes whole.
    func get(_ url: URL, most: Int64, timeout: TimeInterval, within: TimeInterval,
             into: @escaping @Sendable (Data) throws -> Void) async throws -> Downloaded
}

public struct URLSessionHTTPDownload: HTTPDownload {
    private let userAgent: String

    public init(userAgent: String) {
        self.userAgent = userAgent
    }

    /// One request, as its bytes come.
    private final class OneDownload: NSObject, URLSessionDataDelegate, @unchecked Sendable {
        private let most: Int64
        private let into: @Sendable (Data) throws -> Void
        private let lock = NSLock()
        private var came: Int64 = 0
        /// The service answered 200, and its body is being handed on.
        private var comes = false
        /// How this ended the request itself, where it did; and what it
        /// found wrong with the answer, where that is why.
        private var decided: Downloaded?
        private var wrong: HTTPError?
        /// How the request ended, once it has: for whoever waits, or
        /// comes to wait after.
        private var over: Result<Downloaded, any Error>?
        private var waiting: CheckedContinuation<Downloaded, any Error>?

        init(most: Int64, into: @escaping @Sendable (Data) throws -> Void) {
            self.most = most
            self.into = into
        }

        /// Waits for the request's end. One that ended before anybody
        /// waited answers at once.
        func wait() async throws -> Downloaded {
            try await withCheckedThrowingContinuation { continuation in
                let ended: Result<Downloaded, any Error>? = lock.withLock {
                    if over == nil { waiting = continuation }
                    return over
                }
                if let ended { continuation.resume(with: ended) }
            }
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
            // Not followed: the answer is the one that sends on.
            completionHandler(nil)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                        completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void) {
            let goesOn: Bool = lock.withLock {
                guard let http = response as? HTTPURLResponse else {
                    wrong = .unreadable
                    return false
                }
                // Nothing of a body that is no answer to what was asked,
                // and one that says it is longer than the most is not begun.
                if http.statusCode != 200 {
                    decided = .status(http.statusCode)
                } else if http.expectedContentLength > most {
                    decided = .longer
                } else {
                    comes = true
                }
                return comes
            }
            completionHandler(goesOn ? .allow : .cancel)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            let fits: Bool = lock.withLock {
                guard comes, decided == nil else { return false }
                came += Int64(data.count)
                if came > most { decided = .longer }
                return came <= most
            }
            guard fits else { return dataTask.cancel() }
            do {
                try into(data)
            } catch {
                lock.withLock { decided = .notTaken }
                dataTask.cancel()
            }
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
            let (ended, waits): (Result<Downloaded, any Error>, CheckedContinuation<Downloaded, any Error>?) = lock.withLock {
                let ended: Result<Downloaded, any Error>
                if let wrong {
                    ended = .failure(wrong)
                } else if let decided {
                    // Ended by this itself: over as it said, whatever the
                    // system says of a request that was cancelled.
                    ended = .success(decided)
                } else if let error {
                    ended = .failure(error)
                } else if comes {
                    ended = .success(.status(200))
                } else {
                    ended = .failure(HTTPError.unreadable)
                }
                over = ended
                defer { waiting = nil }
                return (ended, waiting)
            }
            waits?.resume(with: ended)
        }
    }

    public func get(_ url: URL, most: Int64, timeout: TimeInterval, within: TimeInterval,
                    into: @escaping @Sendable (Data) throws -> Void) async throws -> Downloaded {
        let config = URLSessionConfiguration.ephemeral
        config.httpAdditionalHeaders = ["User-Agent": userAgent]
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = within
        let one = OneDownload(most: most, into: into)
        // A session a request: a connection that was made for one is used
        // for no other.
        let session = URLSession(configuration: config, delegate: one, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let task = session.dataTask(with: URLRequest(url: url))
        return try await withTaskCancellationHandler {
            task.resume()
            do {
                return try await one.wait()
            } catch let error as URLError where error.code == .cancelled {
                throw CancellationError()
            } catch let error as URLError where error.code == .timedOut {
                throw HTTPError.timedOut(seconds: Int(timeout))
            } catch let error as URLError where HTTPError.insecure.contains(error.code) {
                throw HTTPError.notSecure(host: url.host ?? "")
            } catch let error as URLError {
                // `localizedDescription` has no URL in it; `userInfo` does.
                throw HTTPError.unreachable(error.localizedDescription)
            } catch let error as HTTPError {
                throw error
            } catch {
                throw HTTPError.unreachable("the request failed")
            }
        } onCancel: {
            task.cancel()
        }
    }
}
