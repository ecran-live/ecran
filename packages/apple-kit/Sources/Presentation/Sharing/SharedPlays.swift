import Domain
import Foundation

/// Tells the service the history is shared with what a play does:
/// that it plays, where it was left, that it was finished.
///
/// **Nothing of a play waits for it.** A call returns at once; the
/// telling goes on behind it, one request at a time and no more often
/// than the service allows (`spacing`). A moment overtaken by a newer
/// one of the same film or episode before it was sent is not sent. A
/// finished play that could not be told is kept, and told with its
/// time when the service is next read (`Elsewhere`). Where the profile
/// is not signed in nothing is done and nothing is said.
public final class SharedPlays: PlayTelling, @unchecked Sendable {
    /// The service takes one change a second from an account.
    static let spacing: TimeInterval = 1.2

    private struct Told {
        let moment: SharedMoment
        let play: SharedPlay
        let at: Date
    }

    private let account: SharedAccount
    private let keep: any SharingKeep
    private let service: any HistorySharing
    private let log: any EventLog
    private let pause: @Sendable (TimeInterval) async -> Void
    private let lock = NSLock()
    private var waiting: [Told] = []
    private var sending: Task<Void, Never>?

    public init(account: SharedAccount, keep: any SharingKeep, service: any HistorySharing, log: any EventLog,
                pause: @escaping @Sendable (TimeInterval) async -> Void = { try? await Task.sleep(for: .seconds($0)) }) {
        self.account = account
        self.keep = keep
        self.service = service
        self.log = log
        self.pause = pause
    }

    public func tell(_ moment: SharedMoment, of play: SharedPlay, at: Date) {
        guard account.isSignedIn else { return }
        lock.withLock {
            // What was not sent yet and is no longer true is not sent.
            waiting.removeAll { $0.play.playable == play.playable && $0.moment != .finished }
            waiting.append(Told(moment: moment, play: play, at: at))
            guard sending == nil else { return }
            sending = Task { await self.send() }
        }
    }

    /// Everything told so far has been sent, or given up on. For a test.
    public func settled() async {
        while let task = lock.withLock({ sending }) { await task.value }
    }

    private func send() async {
        while true {
            let next: Told? = lock.withLock {
                if waiting.isEmpty { sending = nil }
                return waiting.isEmpty ? nil : waiting.removeFirst()
            }
            guard let next else { return }
            await send(next)
            await pause(Self.spacing)
        }
    }

    private func send(_ told: Told) async {
        let what = "\(told.play.title.name)\(Self.episode(of: told.play.playable))"
        do {
            let service = service
            let done: Void? = try await account.with { try await service.tell(told.moment, of: told.play, pass: $0) }
            // Signed out meanwhile: the account's own line says so.
            guard done != nil else { return }
            log.note("sharing: told that \(what) \(Self.words(told.moment, part: told.play.part))")
        } catch let failure as Failure where failure.reason == .notKnownThere {
            log.note("sharing: the service does not know \(what): nothing is told of it, and nothing is guessed")
        } catch {
            let why = (error as? Failure)?.message ?? "the request failed"
            guard told.moment == .finished else {
                log.note("sharing: not told that \(what) \(Self.words(told.moment, part: told.play.part)): \(why)")
                return
            }
            keep.keep(untold: keep.untold().filter { $0.playable != told.play.playable } + [UntoldFinish(playable: told.play.playable, at: told.at)])
            log.note("sharing: not told that \(what) was finished: \(why) It is kept, and told when the service is next read")
        }
    }

    private static func words(_ moment: SharedMoment, part: Double) -> String {
        switch moment {
        case .playing: return "plays, \(Int((part * 100).rounded())) % in"
        case .left: return "was left \(Int((part * 100).rounded())) % in"
        case .finished: return "was finished"
        }
    }

    private static func episode(of playable: Playable) -> String {
        if case .episode(_, let season, let number) = playable { return " S\(season)E\(number)" }
        return ""
    }
}
