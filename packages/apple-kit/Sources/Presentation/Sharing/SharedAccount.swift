import Domain
import Foundation

/// One profile's account with the service its history is shared with,
/// for as long as the app runs: it hands out the pass,
/// renews one about to run out, and signs the profile out where the
/// service takes the pass no longer.
///
/// The service gives a new renewal with every pass and takes the old
/// one once: renewals go one at a time, and each new pass is kept
/// before anybody is handed it.
public actor SharedAccount {
    /// A pass with less than this left is renewed before it is used.
    static let renewsBefore: TimeInterval = 600

    private let keep: any SharingKeep
    private let service: any HistorySharing
    private let log: any EventLog
    /// Whose it is, for the log.
    private let viewer: String
    private let now: @Sendable () -> Date
    private var renewing: Task<SharingPass?, Never>?

    public init(keep: any SharingKeep, service: any HistorySharing, log: any EventLog, viewer: String,
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.keep = keep
        self.service = service
        self.log = log
        self.viewer = viewer
        self.now = now
    }

    public nonisolated var isSignedIn: Bool { keep.account() != nil }

    /// Does `work` with the account's pass. Nil where nobody is signed
    /// in, or the service signed the profile out. A pass the service
    /// refuses is renewed once and the work done again.
    public func with<T: Sendable>(_ work: @Sendable (SharingPass) async throws -> T) async throws -> T? {
        guard let pass = await pass() else { return nil }
        do {
            return try await work(pass)
        } catch let failure as Failure where failure.reason == .signedOut {
            guard let renewed = await renewed(from: pass) else { return nil }
            return try await work(renewed)
        }
    }

    private func pass() async -> SharingPass? {
        guard let account = keep.account() else { return nil }
        guard account.pass.expires.timeIntervalSince(now()) < Self.renewsBefore else { return account.pass }
        return await renewed(from: account.pass)
    }

    /// One renewal at a time; whoever asks meanwhile gets its outcome.
    private func renewed(from pass: SharingPass) async -> SharingPass? {
        if let renewing { return await renewing.value }
        // Somebody renewed it already.
        if let kept = keep.account()?.pass, kept != pass { return kept }
        let task = Task { await renew(pass) }
        renewing = task
        let outcome = await task.value
        renewing = nil
        return outcome
    }

    private func renew(_ pass: SharingPass) async -> SharingPass? {
        do {
            let renewed = try await service.renew(pass)
            guard var account = keep.account() else { return nil }
            account.pass = renewed
            keep.keep(account)
            log.note("sharing: the sign-in of \(viewer) was renewed")
            return renewed
        } catch let failure as Failure where failure.reason == .signedOut {
            keep.keep(nil)
            log.note("sharing: the service no longer takes the sign-in of \(viewer): signed out here, until somebody signs in again in the settings")
            return nil
        } catch {
            // Not reached, or not understood: the pass stands as it is,
            // and what was to be done with it is not done this time.
            log.note("sharing: the sign-in of \(viewer) could not be renewed: \((error as? Failure)?.message ?? "the request failed")")
            return nil
        }
    }
}
