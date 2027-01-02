import Foundation
import Releases

/// The installer, asked: the service in the app's own bundle
/// (`Contents/XPCServices/EcranInstaller.xpc`), which the system starts
/// for this app and for no other program (README, "A newer version").
/// The app is given no entitlement to reach it.
///
/// Each ask is a connection of its own, ended once it is answered. **An
/// ask is answered exactly once**: by the installer, by the connection's
/// failure, or by the end of the time it is waited for, whichever comes
/// first; and on whatever thread that is, never needing the main one,
/// where an app that is asked to quit waits for the last of them.
///
/// It hands over what it is handed and decides nothing: what the
/// installer answers is read by the kit (`Install.Here`, `InstallAnswer`),
/// and the installer trusts nothing that comes through here.
struct TheInstaller: InstallerReaching {
    /// The most an answer is waited for: how the app stands where it is
    /// is read in a moment; an install copies an image and the app in
    /// it, and asks the system who signed that.
    static let hereWithin: TimeInterval = 10
    static let installWithin: TimeInterval = 120

    /// The service's name: the installer's identifier.
    let service: String

    init(service: String = ThisApp.installer) {
        self.service = service
    }

    func here(reply: @escaping @Sendable (Install.Here?) -> Void) {
        ask(within: Self.hereWithin, unanswered: nil, reply: reply) { installer, asked in
            installer.here { asked.answer(Install.Here(rawValue: $0)) }
        }
    }

    func install(_ handed: Install.Handed, opens: Bool, reply: @escaping @Sendable (InstallAnswer) -> Void) {
        ask(within: Self.installWithin, unanswered: .silent, reply: reply) { installer, asked in
            installer.install(list: handed.list, signature: handed.signature, image: handed.image, opens: opens) {
                asked.answer(InstallAnswer(answered: $0))
            }
        }
    }

    /// One ask over a connection of its own. `unanswered` is what is said
    /// where the installer says nothing: it could not be reached, or did
    /// not answer in time.
    private func ask<Answer: Sendable>(within most: TimeInterval, unanswered: Answer, reply: @escaping @Sendable (Answer) -> Void,
                                       _ put: (any InstallerAsking, AnsweredOnce<Answer>) -> Void) {
        let way = Way(NSXPCConnection(serviceName: service))
        let asked = AnsweredOnce<Answer> { answer in
            way.end()
            reply(answer)
        }
        guard let installer = way.begin(failed: { asked.answer(unanswered) }) else {
            asked.answer(unanswered)
            return
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + most) { asked.answer(unanswered) }
        put(installer, asked)
    }

    /// The connection of one ask, ended once: the system's own object is
    /// not said to be safe across threads, and is touched behind a lock.
    private final class Way: @unchecked Sendable {
        private let lock = NSLock()
        private var connection: NSXPCConnection?

        init(_ connection: NSXPCConnection) {
            self.connection = connection
        }

        /// The installer at the other end, as what the app asks of it;
        /// `failed` is said where an ask over it gets no answer.
        func begin(failed: @escaping @Sendable () -> Void) -> (any InstallerAsking)? {
            lock.withLock {
                guard let connection else { return nil }
                connection.remoteObjectInterface = NSXPCInterface(with: InstallerAsking.self)
                connection.resume()
                return connection.remoteObjectProxyWithErrorHandler { _ in failed() } as? any InstallerAsking
            }
        }

        func end() {
            let connection = lock.withLock { () -> NSXPCConnection? in
                defer { self.connection = nil }
                return self.connection
            }
            connection?.invalidate()
        }
    }
}
