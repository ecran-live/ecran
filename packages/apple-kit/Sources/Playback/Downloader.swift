import Foundation

/// The app's one-connection downloader.
///
/// - **One connection** fetches the file into a `ByteStore`, at full rate,
///   each connection on its own `URLSession` so a replacement is really a
///   new TCP connection (URLSession cannot be told to open one otherwise).
/// - **Read-driven order:** it fills the first gap at or after mpv's read
///   position, then wraps to the start. A read that blocks on a byte the
///   current connection will not reach soon moves the download position.
/// - **Hang:** fewer than 64 KB in 5 s on the connection. Only a live
///   connection is ever judged, and one exists only while the app is
///   reading, so a deliberate pause could never count (there is none:
///   no pacing).
/// - **Three-way test** on a hang: a replacement at the download position
///   and a probe for bytes already local, each on a fresh connection.
///   Replacement delivers → reconnected. Replacement silent, probe answers
///   → the server is waiting on its sources: keep the replacement, look again
///   later. Both silent → the link is down: back off, then test again.
/// - Bytes received are always kept; only the remainder is asked for again.
/// - **Ahead of the reader**: where the file's last play
///   on this device read first is known before anybody reads it (its
///   index, the place it is taken up from), so those are fetched right
///   after the file's head, in that order, while the file is not open
///   yet (`fetchFirst`). They are a guess the reader overrules: its
///   first read that blocks ends it, as does the reader settling
///   somewhere (`readerMoved`), and the order is read-driven again.
/// - **A changed answer**: once the file's size is known,
///   an answer that reports another size, or that is one the server
///   gives in place of a file it cannot give (`Tuning.refusal` tells
///   those from the file's), is
///   refused before a byte of it is written. It goes through the three-way
///   test like any lost connection; the server plainly answers, so the
///   wait is on the server: the link's back-off steps first (what
///   failed once may work a second later), then a look every
///   `sourcesRetest`. Such an answer as the **first** one ends the
///   download with what the server meant by it.
/// - **A server that says when to ask again** (`Retry-After` on a 429 or
///   a 503) is asked again then, and not before: it plainly answers, so
///   there is nothing to test. It is held to half a minute
///   (`Tuning.longestWait`), so that a play is never put off for long
///   by a number somebody typed.
/// - **A server that says why** it sends nothing (`Tuning.word`, which
///   reads it off the beginning of a refusal's body): `notYet`, `busy`
///   and `unavailable` are waited out as above, `refused` ends the
///   download, and `ended` is an address that is over for a file that
///   is not: whoever owns the download is told (`onWord`) and hands it
///   the file's new one (`goOn(from:)`).
/// - **A server held to its key** (`Trust`): each connection is a new one, so
///   each looks at who answers before it asks. Another server there gets
///   nothing: with nothing local the download ends, with something it is
///   waited out like a link that is down.
/// - **A file kept a part at a time** (`keep(within:)`): while the part is
///   full nothing is fetched and no connection is open, so that the server is
///   not kept waiting; the download goes on once half of it has been read, or
///   the reader jumps. It is never whole.
///
/// Every state change is reported through `onNote` with its reason.
/// All state lives on one serial queue; the URLSession delegates run on it.
public final class Downloader {
    public struct Tuning {
        /// A connection delivering fewer bytes than this in `hangWindow`…
        public var hangBytes = 64 * 1024
        /// …seconds is hung.
        public var hangWindow: TimeInterval = 5
        /// The watchdog's clock. The window judged is the last `hangWindow`
        /// plus the tick in progress, so a hang is called within
        /// `hangWindow` + 2 ticks and never on less than `hangWindow`.
        public var tick: TimeInterval = 0.25
        /// Waits between tests while the link is down (exponential, capped).
        public var backoff: [TimeInterval] = [1, 2, 4, 8]
        /// The longest a server's own word for when to ask again is followed.
        public var longestWait: TimeInterval = 30
        /// While waiting on the sources, test again this often: the kept
        /// connection could itself be dead (no wait without a deadline).
        public var sourcesRetest: TimeInterval = 30
        public var probeBytes: Int64 = 16
        /// A blocked read this close ahead of the connection just waits for
        /// it: the larger of `nearFloor` and `nearSeconds` of the current rate.
        public var nearSeconds = 2.0
        public var nearFloor: Int64 = 2 * 1024 * 1024
        /// How much of the file's beginning is fetched before the places
        /// asked for ahead of the reader: what an opening reads of the
        /// head before it goes to the index and on (under 250 kB, seen
        /// of four films; one that reads more waits for it, as it would).
        public var headBytes: Int64 = 512 * 1024
        /// What the server gives in place of a file it cannot give,
        /// where it has such answers: told by where an answer came
        /// from (`answered`) against what was asked for (`requested`).
        /// `instead` is why the download ends when it is the first
        /// answer; `changed` is why the answer is refused once the
        /// file's size is known. Nil: the answer is taken for the
        /// file's. Whoever knows the server sets it; nothing is known
        /// here.
        public var refusal: @Sendable (_ answered: URL?, _ requested: URL) -> (instead: String, changed: String)? = { _, _ in nil }
        /// What the server means by an answer that is no file's, read
        /// off its status and its body. Nil (the server says nothing
        /// there, as far as is known): no such body is read.
        public var word: (@Sendable (_ status: Int, _ body: Data) -> Word?)?
        /// That much of such a body is read, for so long.
        public var wordBytes = 1024
        public var wordWithin: TimeInterval = 2

        public init() {}
    }

    /// Whether who answers is the server the file is asked of, looked at
    /// before a byte of the request is sent.
    public typealias Trust = @Sendable (SecTrust) -> Bool

    /// Why the server sends nothing of the file.
    public enum Word: String, Sendable {
        case notYet = "not-yet", busy, unavailable, ended, refused
    }

    public struct Snapshot {
        public var size: Int64?
        public var local: Int64
        /// Where the connection is writing; nil when there is none.
        public var downloadPos: Int64?
        public var bytesPerSec: Double
        /// "nothing", "the sources", "the link", …
        public var waitingOn: String
        public var phase: String
        public var complete: Bool
        /// As much of the file is here as may be: nothing is fetched until
        /// the reader is further on.
        public var resting: Bool
        public var connections: Int
        public var hangs: Int
        /// How long the server took to begin its answer to the last
        /// request that got one, in milliseconds: its headers after the
        /// request was sent. Nil until one has finished.
        public var answeredInMs: Double?
        /// Why the download ended for good, when it did.
        public var failure: String?
    }

    public let store: ByteStore
    /// All four are called on the downloader's queue.
    public var onNote: ((String) -> Void)?
    public var onSize: ((Int64) -> Void)?
    public var onFailure: ((String) -> Void)?
    public var onComplete: (() -> Void)?
    /// The reader waits for this byte, which is not local. Called on the
    /// downloader's queue, for whoever remembers where a file is read.
    public var onWanted: ((Int64) -> Void)?
    /// The server said why it sends nothing; whether nothing of the file
    /// is local. Called on the downloader's queue. With nobody to hear
    /// it, an address that is `ended` ends the download.
    public var onWord: ((Word, _ nothingHere: Bool) -> Void)?

    private var url: URL
    /// Nil: the system's own look at the certificate is what holds.
    private var trust: Trust?
    private let userAgent: String
    private let tuning: Tuning
    private let queue = DispatchQueue(label: "downloader", qos: .userInitiated)
    private let delegateQueue = OperationQueue()
    private var timer: DispatchSourceTimer?

    /// `readdressing`: the address is over, and its owner was asked for
    /// the file's new one. `resting`: as much is here as may be.
    private enum Phase: String { case idle, flowing, resting, testing, sources, backoff, readdressing }
    private var phase = Phase.idle
    private var main: Connection?
    private var probe: Connection?
    private var nextId = 0
    private var hangs = 0
    private var attempt = 0
    private var backoffUntil = DispatchTime.now()
    private var sourcesSince = DispatchTime.now()
    /// When the trouble being worked on was noticed.
    private var troubleSince: DispatchTime?
    /// The byte mpv is blocked on, until it is local.
    private var wantPos: Int64?
    /// Places to fetch ahead of the reader, after the file's head, in
    /// this order; empty: none (any more).
    private var first: [Int64] = []
    /// The size of the file those places were read in: a file of
    /// another size is another file.
    private var firstSize: Int64?
    private var size: Int64?
    private var startedAt = DispatchTime.now()
    /// Bytes received per tick: one second of whole ticks, then the tick
    /// in progress.
    private var recent: [Int]
    private var stopped = false
    private var complete = false
    private var failure: String?
    private var answeredInMs: Double?

    private let mirrorLock = NSLock()
    private var mirror = "nothing"

    /// With a `trust`, every connection is encrypted, to whoever it says yes
    /// to and to nobody else, and no redirect is followed.
    public init(url: URL, trust: Trust? = nil, store: ByteStore, userAgent: String, tuning: Tuning = Tuning()) {
        self.url = url
        self.trust = trust
        self.store = store
        self.userAgent = userAgent
        self.tuning = tuning
        recent = [Int](repeating: 0, count: max(1, Int((1 / tuning.tick).rounded())) + 1)
        delegateQueue.underlyingQueue = queue
        delegateQueue.maxConcurrentOperationCount = 1
        store.onBlocked = { [weak self] offset in
            guard let self else { return }
            self.queue.async { self.readerBlocked(at: offset) }
        }
    }

    // MARK: the outside

    public func start() {
        queue.async { [self] in
            guard timer == nil, !stopped else { return }
            guard isEncryptedWhereHeld else { return }
            startedAt = .now()
            let source = DispatchSource.makeTimerSource(queue: queue)
            source.schedule(deadline: .now() + tuning.tick, repeating: tuning.tick, leeway: .milliseconds(10))
            source.setEventHandler { [weak self] in self?.tickFired() }
            timer = source
            source.resume()
            phase = .flowing
            setWaiting("nothing")
            main = open(.main, range: nil, why: "start")
        }
    }

    /// Before anybody reads the file: after its head, fetch from these
    /// places on, in this order, where the file is `size` bytes (what
    /// its last play read first: its index, the place it is taken up
    /// from). Each is a stretch that runs on to the next local byte.
    /// Called before `start()`, or soon after it.
    public func fetchFirst(_ places: [Int64], ifSizeIs size: Int64) {
        queue.async { [self] in
            guard !stopped, !complete, !places.isEmpty else { return }
            first = places
            firstSize = size
            if let known = self.size { settleFirst(known) }
        }
    }

    /// Cancels every connection. The store is left as it is. `then` runs
    /// on the downloader's queue once nothing will write to the store any
    /// more: the place to close it from.
    public func stop(then: (() -> Void)? = nil) {
        queue.async { [self] in
            defer { then?() }
            guard !stopped else { return }
            stopped = true
            timer?.cancel()
            timer = nil
            cancel(&main)
            cancel(&probe)
            phase = .idle
        }
    }

    /// The file's new address, after the old one was said to be `ended`:
    /// the download goes on where it stood.
    public func goOn(from address: URL, trust: Trust? = nil) {
        queue.async { [self] in
            guard !stopped, phase == .readdressing else { return }
            url = address
            self.trust = trust
            guard isEncryptedWhereHeld else { return }
            setWaiting("nothing")
            if openNext(why: "the file's new address") { phase = .flowing }
        }
    }

    /// A new owner for a download under way (a file kept ready, taken by
    /// its play): the callbacks are replaced in one step on the
    /// downloader's queue, and what the download knows at that moment is
    /// returned. Nothing that happens after it is missed, and nothing
    /// from before it is told a second time: the new owner reads the
    /// size, the completion and a failure from the answer.
    public func handOver(onNote: ((String) -> Void)?, onSize: ((Int64) -> Void)?, onFailure: ((String) -> Void)?,
                         onComplete: (() -> Void)?, onWord: ((Word, _ nothingHere: Bool) -> Void)? = nil) -> Snapshot {
        queue.sync {
            self.onNote = onNote
            self.onSize = onSize
            self.onFailure = onFailure
            self.onComplete = onComplete
            self.onWord = onWord
            // The one who was asked for a new address is gone, and
            // nobody else will bring one.
            if phase == .readdressing { fail(Self.addressIsOver) }
            return current
        }
    }

    /// About `bytes` of the file are to be here at a time, from now on: it
    /// is larger than there is room for.
    public func keep(within bytes: Int64) {
        store.keep(within: bytes)
    }

    /// mpv's read position has jumped (a seek). The rule stays "the first
    /// gap at or after the read position": if the connection is filling
    /// some other stretch, it is moved, so a hole in front of the playback
    /// position is closed before playback reaches it.
    public func readerMoved() {
        queue.async { [self] in
            guard !stopped, !complete, size != nil else { return }
            // The reader has settled somewhere: its own word from here.
            first = []
            let reading = store.reading()
            // A read that is blocked has already moved the plan itself.
            if reading.blockedReads > 0 { return }
            wantPos = nil
            guard let gap = store.firstGap(atOrAfter: reading.readerPos) ?? (store.keptWithin == nil ? store.firstGap(atOrAfter: 0) : nil) else { return }
            if let c = main, c.failed == nil, c.writePos == gap.lowerBound { return }
            let why = "re-plan: mpv reads at byte \(reading.readerPos), the first gap after it starts at \(gap.lowerBound)"
            switch phase {
            case .flowing, .resting:
                cancel(&main)
                if openNext(why: why) { phase = .flowing }
            case .testing, .sources:
                startTest(why: why)
            case .backoff, .readdressing, .idle:
                break // the next test plans afresh
            }
        }
    }

    public func snapshot() -> Snapshot {
        queue.sync { current }
    }

    /// On `queue`.
    private var current: Snapshot {
        let r = store.reading()
        return Snapshot(size: size, local: r.local,
                        downloadPos: main.flatMap { $0.failed == nil ? $0.writePos : nil },
                        bytesPerSec: bytesPerSec, waitingOn: waitingOn, phase: phase.rawValue,
                        complete: complete, resting: phase == .resting, connections: nextId, hangs: hangs, answeredInMs: answeredInMs, failure: failure)
    }

    /// What the download is waiting on, readable from any thread.
    public var waitingOn: String {
        mirrorLock.lock()
        defer { mirrorLock.unlock() }
        return mirror
    }

    /// Nothing is asked in the clear of a server that is held to anything.
    private var isEncryptedWhereHeld: Bool {
        guard trust != nil, url.scheme != "https" else { return true }
        fail("this server is spoken to encrypted alone")
        return false
    }

    // MARK: connections

    fileprivate final class Connection: NSObject, URLSessionDataDelegate {
        enum Role: String { case main, probe }

        let id: Int
        let role: Role
        /// nil: open-ended from byte 0 (the first request, size unknown).
        let requested: Range<Int64>?
        let began = DispatchTime.now()
        let trust: Trust?
        weak var owner: Downloader?
        var session: URLSession?
        var writePos: Int64
        /// Where the response ends, once its headers say.
        var end: Int64?
        var received: Int64 = 0
        /// Bytes per tick: the hang window in whole ticks, then the tick in
        /// progress.
        var buckets: [Int]
        var lastByteAt: DispatchTime?
        var status: Int?
        var proto: String?
        var connectMs: Double?
        var answered = false
        var failed: String?
        /// The server answered, but not with the file being downloaded.
        var refused = false
        /// Another server answered: nothing was sent to it.
        var metAnother = false
        /// How long the server asked to be left alone, where it said so.
        var askAgainAfter: TimeInterval?
        /// The answer is no file's: the beginning of its body, read for
        /// the server's word, and since when.
        var said: Data?
        var saidSince = DispatchTime.now()
        var done = false

        init(id: Int, role: Role, requested: Range<Int64>?, buckets: Int, trust: Trust?, owner: Downloader) {
            self.trust = trust
            self.id = id
            self.role = role
            self.requested = requested
            self.owner = owner
            self.buckets = [Int](repeating: 0, count: buckets)
            writePos = requested?.lowerBound ?? 0
            end = requested?.upperBound
            super.init()
        }

        var age: TimeInterval { seconds(since: began) }
        var windowBytes: Int { buckets.reduce(0, +) }

        func count(_ bytes: Int) {
            received += Int64(bytes)
            buckets[buckets.count - 1] += bytes
            lastByteAt = .now()
        }

        func shift() {
            buckets.removeFirst()
            buckets.append(0)
        }

        func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
            guard let trust, challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust else {
                return completionHandler(.performDefaultHandling, nil)
            }
            guard let shown = challenge.protectionSpace.serverTrust, trust(shown) else {
                metAnother = true
                return completionHandler(.cancelAuthenticationChallenge, nil)
            }
            completionHandler(.useCredential, URLCredential(trust: shown))
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(trust == nil ? request : nil)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
            let allow = owner?.connection(self, got: response) ?? false
            completionHandler(allow ? .allow : .cancel)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            owner?.connection(self, got: data)
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
            guard let t = metrics.transactionMetrics.last else { return }
            proto = t.networkProtocolName
            if let from = t.connectStartDate, let to = t.connectEndDate {
                connectMs = to.timeIntervalSince(from) * 1000
            }
            let tlsMs = t.secureConnectionStartDate.flatMap { from in
                t.secureConnectionEndDate.map { $0.timeIntervalSince(from) * 1000 }
            }
            let firstByteMs = t.requestStartDate.flatMap { from in
                t.responseStartDate.map { $0.timeIntervalSince(from) * 1000 }
            }
            owner?.connection(self, wasOver: t.networkProtocolName, tlsMs: tlsMs, firstByteMs: firstByteMs,
                              reused: t.isReusedConnection, redirects: metrics.redirectCount)
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
            owner?.connection(self, endedWith: error)
        }
    }

    private func open(_ role: Connection.Role, range: Range<Int64>?, why: String) -> Connection {
        nextId += 1
        let c = Connection(id: nextId, role: role, requested: range,
                           buckets: max(1, Int((tuning.hangWindow / tuning.tick).rounded())) + 1, trust: trust, owner: self)
        let config = URLSessionConfiguration.ephemeral
        // The watchdog is the deadline on the main flow; URLSession's own
        // idle timeout only has to outlast the sources' re-test.
        config.timeoutIntervalForRequest = role == .probe ? tuning.hangWindow : tuning.sourcesRetest * 3
        if role == .probe { config.timeoutIntervalForResource = tuning.hangWindow }
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.httpMaximumConnectionsPerHost = 1
        // The session retains its delegate until it is invalidated.
        let session = URLSession(configuration: config, delegate: c, delegateQueue: delegateQueue)
        c.session = session
        var request = URLRequest(url: url)
        request.setValue(range.map { "bytes=\($0.lowerBound)-\($0.upperBound - 1)" } ?? "bytes=0-", forHTTPHeaderField: "Range")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        request.setValue(role == .probe ? userAgent + "-probe" : userAgent, forHTTPHeaderField: "User-Agent")
        session.dataTask(with: request).resume()
        if role == .main {
            note("open #\(c.id) \(range.map { "bytes \($0.lowerBound)–\($0.upperBound - 1)" } ?? "from byte 0") (\(why))")
        }
        return c
    }

    private func cancel(_ slot: inout Connection?) {
        guard let c = slot else { return }
        slot = nil
        c.done = true
        c.session?.invalidateAndCancel()
        c.session = nil
    }

    private func isCurrent(_ c: Connection) -> Bool { c === main || c === probe }

    // MARK: delegate events (on `queue`)

    private func connection(_ c: Connection, got response: URLResponse) -> Bool {
        guard isCurrent(c), !c.done, let http = response as? HTTPURLResponse else { return false }
        c.status = http.statusCode
        if c.role == .probe { return (200..<300).contains(http.statusCode) }
        let contentRange = http.value(forHTTPHeaderField: "Content-Range")
        let range = Self.contentRange(contentRange)
        // Is this the file? Asked before anything is written or learnt.
        // A range past the end of another file comes back as a 416 that
        // still names that file's size, so the 416 is looked at too.
        if [200, 206, 416].contains(http.statusCode) {
            let total = http.statusCode == 200 ? (http.expectedContentLength > 0 ? http.expectedContentLength : nil)
                : range?.total ?? Self.unsatisfiedTotal(contentRange)
            if let refusal = tuning.refusal(http.url, url) {
                if size == nil {
                    fail(refusal.instead)
                } else {
                    refuse(c, refusal.changed)
                }
                return false
            }
            if let known = size, let total, total != known {
                refuse(c, "the answer changed to a file of \(total) bytes; the download is of \(known)")
                return false
            }
        }
        if ![200, 206, 416].contains(http.statusCode) {
            c.askAgainAfter = Self.retryAfter(http.value(forHTTPHeaderField: "Retry-After"), now: Date(), atMost: tuning.longestWait)
            guard tuning.word != nil else {
                refusedOutright(c, status: http.statusCode)
                return false
            }
            c.said = Data()
            c.saidSince = .now()
            return true
        }
        switch http.statusCode {
        case 206:
            guard let range else {
                mainFailed(c, "206 without a usable Content-Range")
                return false
            }
            c.writePos = range.start
            c.end = range.end + 1
            if let total = range.total { learnSize(total) }
            return !stopped
        case 200:
            // The server ignored the Range: the body is the file from byte 0.
            if c.requested != nil, c.requested?.lowerBound != 0 {
                note("#\(c.id): the server ignored the Range and sends the whole file")
            }
            c.writePos = 0
            if http.expectedContentLength > 0 {
                c.end = http.expectedContentLength
                learnSize(http.expectedContentLength)
            }
            return !stopped
        default:
            refusedOutright(c, status: http.statusCode)
            return false
        }
    }

    /// An answer that is no file's, by its status alone.
    private func refusedOutright(_ c: Connection, status: Int) {
        switch status {
        case 401, 403, 404, 410, 416: fail("the server answered HTTP \(status): this file cannot be fetched")
        case 429, 503: mainFailed(c, "HTTP \(status)")
        default:
            // Only these two statuses say when to ask again.
            c.askAgainAfter = nil
            mainFailed(c, "HTTP \(status)")
        }
    }

    static let anotherAnswers = "another server answers at this address"
    static let addressIsOver = "the server said \"ended\": this address is over"

    /// An answer that is no file's, with as much of its body as came: the
    /// server's word for it, else its status.
    private func heard(_ c: Connection, _ body: Data) {
        c.said = nil
        let status = c.status ?? 0
        guard let word = tuning.word?(status, body) else {
            refusedOutright(c, status: status)
            return
        }
        let nothingHere = store.firstLocal == nil
        switch word {
        case .notYet, .busy, .unavailable:
            if c.askAgainAfter == nil { c.askAgainAfter = tuning.backoff[min(attempt, tuning.backoff.count - 1)] }
            mainFailed(c, "the server said \"\(word.rawValue)\"", word: word)
            onWord?(word, nothingHere)
        case .refused:
            onWord?(word, nothingHere)
            fail("the server said \"refused\": this version is not for this device")
        case .ended:
            guard let onWord else {
                fail(Self.addressIsOver)
                return
            }
            c.failed = "the server said \"ended\""
            if troubleSince == nil { troubleSince = .now() }
            cancel(&main)
            cancel(&probe)
            phase = .readdressing
            setWaiting("the server (\"ended\")")
            note("#\(c.id): the server said \"ended\": this address is over; the file's new one is asked for")
            onWord(word, nothingHere)
        }
    }

    private func connection(_ c: Connection, got data: Data) {
        guard isCurrent(c), !c.done else { return }
        if let said = c.said {
            // No byte of this is the file's.
            let body = said + data.prefix(tuning.wordBytes - said.count)
            c.said = body
            if body.count >= tuning.wordBytes { heard(c, body) }
            return
        }
        c.count(data.count)
        guard c.role == .main else { return }
        if let code = store.write(data, at: c.writePos) {
            fail("cannot write to the local file: \(String(cString: strerror(code)))")
            return
        }
        c.writePos += Int64(data.count)
        recent[recent.count - 1] += data.count
        if phase == .flowing, c === main, !hasRoom {
            cancel(&main)
            phase = .resting
            note("as much of the file is here as may be, up to byte \(c.writePos)")
            return
        }
        // The head is local, and there are places to fetch ahead of the
        // reader: the first request, which would go on through the
        // whole file, gives way to them.
        if !first.isEmpty, phase == .flowing, c === main, c.requested == nil, let size,
           c.writePos >= min(tuning.headBytes, size) {
            cancel(&main)
            if openNext(why: "the head is local: next, what this file's last play read first") { phase = .flowing }
        }
    }

    private func connection(_ c: Connection, endedWith error: Error?) {
        guard !c.done else { return }
        if let said = c.said, isCurrent(c) {
            heard(c, said)
            return
        }
        c.done = true
        c.session?.finishTasksAndInvalidate()
        c.session = nil
        guard isCurrent(c) else { return }
        if c.role == .probe {
            c.answered = error == nil && (c.status.map { (200..<300).contains($0) } ?? false)
            if !c.answered { c.failed = error.map(Self.describe) ?? "HTTP \(c.status ?? 0)" }
            if phase == .testing { evaluateTest() }
            return
        }
        if c.metAnother, store.firstLocal == nil {
            // Nothing of the file is here to play meanwhile.
            fail(Self.anotherAnswers)
        } else if c.metAnother {
            mainFailed(c, Self.anotherAnswers)
        } else if error == nil, let end = c.end, c.writePos >= end {
            gapFinished(c)
        } else {
            mainFailed(c, error.map(Self.describe) ?? "closed \(c.end.map { "\($0 - c.writePos) bytes" } ?? "") short")
        }
    }

    /// What a finished main connection was, for the log: on a real link
    /// the protocol and the time to the first byte are part of the story.
    private func connection(_ c: Connection, wasOver proto: String?, tlsMs: Double?, firstByteMs: Double?,
                            reused: Bool, redirects: Int) {
        guard c.role == .main else { return }
        if let firstByteMs, c.status != nil { answeredInMs = firstByteMs }
        func ms(_ v: Double?) -> String { v.map { String(format: "%.0f ms", $0) } ?? "-" }
        note("#\(c.id) was \(proto ?? "?")\(reused ? " on a REUSED connection" : ""): connect \(ms(c.connectMs)) (TLS \(ms(tlsMs))), "
            + "first byte \(ms(firstByteMs)) after the request, HTTP \(c.status.map(String.init) ?? "-"), "
            + "\(c.received) bytes in \(String(format: "%.1f", c.age)) s"
            + (redirects > 0 ? ", \(redirects) redirect(s)" : ""))
    }

    // MARK: the plan

    private enum Plan {
        case range(Range<Int64>)
        case fromStart
        case complete
        /// What lies ahead of the reader is here, and the file is kept a
        /// part at a time.
        case nothingNow
    }

    /// What to fetch next: the byte mpv is blocked on, else what was
    /// asked for ahead of the reader, else the first gap at or after
    /// mpv's read position, else the first gap in the file.
    private func plan() -> Plan {
        guard let size else { return .fromStart }
        if let want = wantPos {
            if !store.has(want), let gap = store.firstGap(atOrAfter: want), gap.lowerBound == want {
                return .range(gap)
            }
            wantPos = nil
        }
        if let gap = gapAhead(size) { return .range(gap) }
        if let gap = store.firstGap(atOrAfter: store.reading().readerPos) { return .range(gap) }
        guard let gap = store.firstGap(atOrAfter: 0) else { return .complete }
        return store.keptWithin == nil ? .range(gap) : .nothingNow
    }

    /// The next stretch of what was asked for ahead of the reader: from
    /// the first place on whose stretch is not whole, where its local
    /// bytes end. A place whose stretch is whole to the file's end gives
    /// way to the next.
    private func gapAhead(_ size: Int64) -> Range<Int64>? {
        while let place = first.first {
            let end = place < size ? store.localEnd(from: max(0, place)) : size
            if end < size, let gap = store.firstGap(atOrAfter: end), gap.lowerBound == end { return gap }
            first.removeFirst()
        }
        return nil
    }

    /// The file's size is known: the places asked for ahead of the
    /// reader stand if it is the file they were read in.
    private func settleFirst(_ size: Int64) {
        guard !first.isEmpty else { return }
        if firstSize == size {
            note("ahead of the reader: after the file's head, from byte "
                + first.map(String.init).joined(separator: ", then from byte ") + ", as this file's last play read it")
        } else {
            note("nothing is fetched ahead of the reader: the file is \(size) bytes, the one remembered was \(firstSize ?? 0)")
            first = []
        }
    }

    /// Opens the main connection on the next stretch. False when the file
    /// is whole.
    private func openNext(why: String) -> Bool {
        switch plan() {
        case .range(let gap):
            main = open(.main, range: gap, why: why)
        case .fromStart:
            main = open(.main, range: nil, why: why)
        case .complete:
            finish()
            return false
        case .nothingNow:
            main = nil
            phase = .resting
            return false
        }
        return true
    }

    /// Whether more of the file may be here. What was fetched ahead of the
    /// reader is not let go of for more of the same before anybody reads.
    private var hasRoom: Bool {
        guard let window = store.keptWithin else { return true }
        return first.isEmpty ? store.makesRoom() : store.reading().local < window
    }

    private func finish() {
        guard !complete else { return }
        complete = true
        cancel(&main)
        cancel(&probe)
        phase = .idle
        setWaiting("nothing")
        note(String(format: "whole file local: %lld bytes in %.1f s, %d connection(s), %d hang(s)",
                    size ?? 0, seconds(since: startedAt), nextId, hangs))
        onComplete?()
    }

    private func learnSize(_ total: Int64) {
        guard size == nil else { return }
        size = total
        store.setSize(total)
        settleFirst(total)
        onSize?(total)
    }

    private func gapFinished(_ c: Connection) {
        if phase == .testing || phase == .sources {
            reconnected(c, how: "finished its stretch")
        }
        main = nil
        attempt = 0
        if openNext(why: "next gap") { phase = .flowing }
    }

    /// The main connection ended without delivering its stretch.
    private func mainFailed(_ c: Connection, _ why: String, word: Word? = nil) {
        c.failed = why
        c.done = true
        c.session?.invalidateAndCancel()
        c.session = nil
        note(String(format: "#%d ended at byte %lld after %lld bytes: %@", c.id, c.writePos, c.received, why))
        if let wait = c.askAgainAfter, phase != .idle, phase != .backoff {
            if troubleSince == nil { troubleSince = .now() }
            backOff(onto: word.map { "the server (\"\($0.rawValue)\")" } ?? "the server (it said when to ask again)",
                    because: "#\(c.id): \(why)", delay: wait)
            return
        }
        switch phase {
        case .flowing:
            if troubleSince == nil { troubleSince = .now() }
            startTest(why: c.refused ? "answer refused" : "connection lost")
        case .testing:
            evaluateTest()
        case .sources:
            startTest(why: "the kept connection ended")
        case .idle, .resting, .backoff, .readdressing:
            break
        }
    }

    /// The server answered, but not with the file being downloaded: nothing
    /// of the answer is kept. Not a silent retry: the three-way test runs,
    /// and what it finds is said on the screen.
    private func refuse(_ c: Connection, _ why: String) {
        c.refused = true
        mainFailed(c, why)
    }

    /// mpv is blocked on a byte that is not local.
    private func readerBlocked(at offset: Int64) {
        guard !stopped, !complete, size != nil, !store.has(offset) else { return }
        onWanted?(offset)
        // Somebody reads, and not where the bytes are: what was asked
        // for ahead of the reader was a guess, and its turn is over.
        first = []
        wantPos = offset
        let near = max(tuning.nearFloor, Int64(bytesPerSec * tuning.nearSeconds))
        if let c = main, c.failed == nil, let end = c.end,
           offset >= c.writePos, offset < end, offset - c.writePos <= near {
            return // the connection is about to deliver it
        }
        switch phase {
        case .flowing, .resting:
            let from = main?.writePos
            cancel(&main)
            if openNext(why: "re-plan: mpv needs byte \(offset)" + (from.map { ", the download was at \($0)" } ?? "")) {
                phase = .flowing
            }
        case .testing, .sources:
            startTest(why: "re-plan: mpv needs byte \(offset)")
        case .backoff, .readdressing, .idle:
            break // the next test starts at `wantPos`
        }
    }

    // MARK: the watchdog and the three-way test

    private func tickFired() {
        guard !stopped else { return }
        defer {
            main?.shift()
            probe?.shift()
            recent.removeFirst()
            recent.append(0)
        }
        // A body that does not come is not waited for.
        if let c = main, let said = c.said {
            if seconds(since: c.saidSince) >= tuning.wordWithin { heard(c, said) }
            return
        }
        switch phase {
        case .flowing:
            guard let c = main else { return }
            if c.age >= tuning.hangWindow, c.windowBytes < tuning.hangBytes { hang(c) }
        case .testing:
            evaluateTest()
        case .sources:
            guard let c = main, c.failed == nil else {
                startTest(why: "the kept connection is gone")
                return
            }
            if c.windowBytes >= tuning.hangBytes {
                reconnected(c, how: "is delivering again")
            } else if seconds(since: sourcesSince) >= tuning.sourcesRetest {
                startTest(why: "re-test")
            }
        case .backoff:
            if DispatchTime.now() >= backoffUntil { startTest(why: "back-off over") }
        case .resting:
            // Half of what may be here was read: room for a stretch that is
            // worth a connection.
            guard let window = store.keptWithin, first.isEmpty else { return }
            let reading = store.reading()
            guard reading.contiguousEnd - reading.readerPos < window * 3 / 8, store.makesRoom() else { return }
            if openNext(why: "there is room for more") { phase = .flowing }
        case .readdressing, .idle:
            break
        }
    }

    private func hang(_ c: Connection) {
        hangs += 1
        attempt = 0
        troubleSince = .now()
        note(String(format: "HANG #%d on #%d at byte %lld: %d bytes in the last %.0f s (under %d), last byte %@",
                    hangs, c.id, c.writePos, c.windowBytes, tuning.hangWindow, tuning.hangBytes,
                    c.lastByteAt.map { String(format: "%.1f s ago", seconds(since: $0)) } ?? "none yet"))
        startTest(why: "hang")
    }

    /// A replacement at the download position and an old-bytes probe, each
    /// on a fresh connection.
    private func startTest(why: String) {
        cancel(&main)
        cancel(&probe)
        let before = phase
        guard openNext(why: "replacement: \(why)") else { return }
        phase = .testing
        if before == .flowing { setWaiting("checking the connection") }
        if let have = store.firstLocal {
            probe = open(.probe, range: have.lowerBound..<min(have.upperBound, have.lowerBound + tuning.probeBytes), why: why)
        }
    }

    private func evaluateTest() {
        guard phase == .testing, let r = main else { return }
        if r.failed == nil, r.received >= Int64(tuning.hangBytes) {
            reconnected(r, how: String(format: "delivered %lld bytes in %.1f s", r.received, r.age))
            return
        }
        let probeText: String
        let probeAnswered: Bool
        let probePending: Bool
        if let p = probe {
            probeAnswered = p.answered
            probePending = !p.done
            probeText = p.answered ? String(format: "probe #%d answered in %.2f s", p.id, p.lastByteAt.map { seconds(from: p.began, to: $0) } ?? p.age)
                : "probe #\(p.id) \(p.done ? "failed (\(p.failed ?? "?"))" : "silent")"
        } else {
            probeAnswered = false
            probePending = false
            probeText = "no probe (nothing local yet)"
        }
        if let why = r.failed {
            if r.refused {
                // The replacement's own answer shows that the server is
                // there, so the probe has nothing to add. The link's steps
                // first, then no churn: every look may be work the
                // server does for it somewhere else.
                backOff(onto: "the server (it answers, but not with this file)",
                        because: "replacement #\(r.id) refused: \(why)",
                        delay: attempt < tuning.backoff.count ? nil : tuning.sourcesRetest)
                return
            }
            // The replacement is dead already; the probe's own 5-s timeout
            // bounds the wait for its word.
            if probePending { return }
            if r.metAnother {
                backOff(onto: "the server (\(Self.anotherAnswers))", because: "replacement #\(r.id) failed: \(why)")
                return
            }
            backOff(onto: probeAnswered ? "the server (it answers, but the download failed: \(why))" : "the link",
                    because: "replacement #\(r.id) failed (\(why)), \(probeText)")
            return
        }
        guard r.age >= tuning.hangWindow else { return }
        let silent = String(format: "replacement #%d silent (%lld bytes in %.0f s)", r.id, r.received, tuning.hangWindow)
        if probeAnswered {
            // Don't churn: keep the replacement and look again later.
            cancel(&probe)
            phase = .sources
            sourcesSince = .now()
            setWaiting(r.received > 0 ? String(format: "a trickle (%.0f B/s; the server answers)", Double(r.received) / r.age) : "the sources")
            note("\(silent), \(probeText) → waiting on \(waitingOn); keeping #\(r.id), test again in \(Int(tuning.sourcesRetest)) s")
        } else if probe == nil {
            backOff(onto: "the link or the sources (nothing local yet to tell them apart)", because: "\(silent), \(probeText)")
        } else {
            backOff(onto: "the link", because: "\(silent), \(probeText)")
        }
    }

    /// `delay` nil: the link's schedule (exponential, capped).
    private func backOff(onto what: String, because: String, delay fixed: TimeInterval? = nil) {
        cancel(&main)
        cancel(&probe)
        let delay = fixed ?? tuning.backoff[min(attempt, tuning.backoff.count - 1)]
        attempt += 1
        phase = .backoff
        backoffUntil = .now() + delay
        setWaiting(what)
        note("\(because) → waiting on \(what); back-off \(String(format: "%g", delay)) s (attempt \(attempt))")
    }

    private func reconnected(_ c: Connection, how: String) {
        cancel(&probe)
        phase = .flowing
        attempt = 0
        let took = troubleSince.map { String(format: " %.1f s after the trouble was noticed", seconds(since: $0)) } ?? ""
        troubleSince = nil
        setWaiting("nothing")
        note("replacement #\(c.id) \(how) → reconnected\(took)"
            + (c.proto.map { " (\($0))" } ?? ""))
    }

    private func fail(_ message: String) {
        guard !stopped else { return }
        stopped = true
        timer?.cancel()
        timer = nil
        cancel(&main)
        cancel(&probe)
        phase = .idle
        setWaiting("nothing (the download failed)")
        note("FAILED: \(message)")
        failure = message
        store.giveUp()
        onFailure?(message)
    }

    // MARK: small things

    /// The rate over the last second of whole ticks.
    private var bytesPerSec: Double {
        Double(recent.dropLast().reduce(0, +)) / (Double(recent.count - 1) * tuning.tick)
    }

    private func setWaiting(_ what: String) {
        mirrorLock.lock()
        mirror = what
        mirrorLock.unlock()
    }

    private func note(_ text: String) { onNote?("dl: \(text)") }

    /// "bytes 100-199/1000" → (100, 199, 1000); the total is nil for "/*".
    static func contentRange(_ header: String?) -> (start: Int64, end: Int64, total: Int64?)? {
        guard let header else { return nil }
        let parts = header.trimmingCharacters(in: .whitespaces).split(whereSeparator: { " -/".contains($0) })
        guard parts.count == 4, parts[0].lowercased() == "bytes",
              let start = Int64(parts[1]), let end = Int64(parts[2]), end >= start else { return nil }
        return (start, end, Int64(parts[3]))
    }

    /// "bytes */1000", the Content-Range of a 416 → 1000.
    static func unsatisfiedTotal(_ header: String?) -> Int64? {
        guard let header else { return nil }
        let parts = header.trimmingCharacters(in: .whitespaces).split(whereSeparator: { " /".contains($0) })
        guard parts.count == 3, parts[0].lowercased() == "bytes", parts[1] == "*" else { return nil }
        return Int64(parts[2])
    }

    /// `Retry-After` in seconds from now: "5", or a date as HTTP writes
    /// one. Nil where there is none, where it is neither, and where it
    /// asks for no wait.
    static func retryAfter(_ header: String?, now: Date, atMost longest: TimeInterval) -> TimeInterval? {
        guard let text = header?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        let seconds: TimeInterval
        if text.utf8.allSatisfy({ (0x30...0x39).contains($0) }) {
            seconds = TimeInterval(text) ?? longest
        } else {
            let format = DateFormatter()
            format.locale = Locale(identifier: "en_US_POSIX")
            format.timeZone = TimeZone(identifier: "GMT")
            format.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
            guard let then = format.date(from: text) else { return nil }
            seconds = then.timeIntervalSince(now)
        }
        return seconds > 0 ? min(seconds, longest) : nil
    }

    private static func describe(_ error: Error) -> String {
        let e = error as NSError
        return e.domain == NSURLErrorDomain ? "URL error \(e.code) \(e.localizedDescription)" : e.localizedDescription
    }
}

private func seconds(since start: DispatchTime) -> TimeInterval {
    seconds(from: start, to: .now())
}

private func seconds(from start: DispatchTime, to end: DispatchTime) -> TimeInterval {
    Double(end.uptimeNanoseconds) / 1e9 - Double(start.uptimeNanoseconds) / 1e9
}
