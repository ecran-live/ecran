import Foundation

/// An answer that is given once, whoever gives it first: the installer,
/// the failure of the way to it, or the end of the time it is waited
/// for. Whoever waits for it is answered exactly once, on the thread of
/// whoever came first; what comes after is dropped.
public final class AnsweredOnce<Answer: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var reply: (@Sendable (Answer) -> Void)?

    public init(_ reply: @escaping @Sendable (Answer) -> Void) {
        self.reply = reply
    }

    /// Gives the answer, where none was given yet. Whether this one was
    /// the answer.
    @discardableResult public func answer(_ answer: Answer) -> Bool {
        let reply = lock.withLock { () -> (@Sendable (Answer) -> Void)? in
            defer { self.reply = nil }
            return self.reply
        }
        guard let reply else { return false }
        reply(answer)
        return true
    }
}
