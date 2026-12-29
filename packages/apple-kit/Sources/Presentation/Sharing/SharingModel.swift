import Domain
import Foundation
import Observation
import Phrasebook

/// The watch history shared with a service outside this Apple TV, as
/// the settings show it for whoever is watching: whether
/// their profile is signed in, the code to sign in with, and signing
/// out. Each profile has its own account, or none.
///
/// **Nothing is typed**: the screen shows a code and where to enter it
/// (as words and as a picture a phone's camera reads), and the service
/// is asked, as often as it allows, whether somebody did.
@MainActor
@Observable
public final class SharingModel {
    public enum State: Equatable {
        /// This build names no app of the service's: nothing to sign in with.
        case notSetUp
        case signedOut
        /// The code is being asked for.
        case asking
        /// The code is on the screen, until it runs out.
        case showing(SignInCode)
        case signedIn(name: String)
        /// The sign-in came to nothing: why, as the screen says it.
        case failed(String)
    }

    public private(set) var state: State

    private let keep: any SharingKeep
    private let service: (any HistorySharing)?
    private let log: any EventLog
    private let viewer: String
    private let phrases: Phrasebook
    private let now: () -> Date
    private let pause: @Sendable (TimeInterval) async -> Void
    /// Told when somebody signed in: what was played elsewhere is read then.
    private let signedIn: @MainActor () -> Void
    @ObservationIgnored private(set) var signing: Task<Void, Never>?

    /// `service`: nil where the build was given no app of the service's.
    /// `viewer`: whose profile it is, for the log.
    public init(keep: any SharingKeep, service: (any HistorySharing)?, log: any EventLog, viewer: String, phrases: Phrasebook = .english,
                now: @escaping () -> Date = { Date() },
                pause: @escaping @Sendable (TimeInterval) async -> Void = { try? await Task.sleep(for: .seconds($0)) },
                signedIn: @escaping @MainActor () -> Void = {}) {
        self.keep = keep
        self.service = service
        self.log = log
        self.viewer = viewer
        self.phrases = phrases
        self.now = now
        self.pause = pause
        self.signedIn = signedIn
        // Said branch by branch, and not as one expression over the
        // account's `map`: for that one the optimiser of Swift 6.4 writes
        // a function its own check then refuses, and no optimised build of
        // the package is made.
        if service == nil {
            state = .notSetUp
        } else if let account = keep.account() {
            state = .signedIn(name: account.name)
        } else {
            state = .signedOut
        }
    }

    /// The code is being asked for, or is on the screen.
    public var isSigningIn: Bool {
        switch state {
        case .asking, .showing: return true
        default: return false
        }
    }

    /// What the settings say of it, under its name.
    public var summary: String {
        switch state {
        case .notSetUp: return phrases.settings.sharingNotSetUp
        case .signedOut, .asking, .showing: return phrases.settings.sharingSignedOut
        case .signedIn(let name): return phrases.settings.sharingSignedIn(as: name)
        case .failed(let why): return why
        }
    }

    /// What its button does, as the button says it; nil where there is nothing to do.
    public var action: String? {
        switch state {
        case .notSetUp: return nil
        case .signedOut, .failed: return phrases.settings.sharingSignIn
        case .asking, .showing: return phrases.common.cancel
        case .signedIn: return phrases.settings.sharingSignOut
        }
    }

    /// The button, pressed.
    public func act() {
        switch state {
        case .notSetUp: break
        case .signedOut, .failed: signIn()
        case .asking, .showing: cancel()
        case .signedIn: signOut()
        }
    }

    public func signIn() {
        guard let service, signing == nil else { return }
        state = .asking
        log.note("sharing: \(viewer) asks for a code to sign in with")
        signing = Task { [weak self] in
            await self?.signIn(with: service)
            self?.signing = nil
        }
    }

    /// The page with the code was left, or its "Cancel" pressed.
    public func cancel() {
        guard signing != nil else { return }
        signing?.cancel()
        signing = nil
        state = .signedOut
        log.note("sharing: the sign-in was left before the code was entered")
    }

    public func signOut() {
        guard let service, let account = keep.account() else { return }
        keep.keep(nil)
        state = .signedOut
        log.note("sharing: \(viewer) signed out; this device's history stays as it is")
        Task { await service.signOut(account.pass) }
    }

    private func signIn(with service: any HistorySharing) async {
        do {
            let code = try await service.signInCode()
            guard !Task.isCancelled else { return }
            state = .showing(code)
            log.note("sharing: a code is on the screen for \(Int(code.expires.timeIntervalSince(now()))) s, to be entered on another device")
            var every = code.every
            while now() < code.expires {
                await pause(every)
                guard !Task.isCancelled else { return }
                switch try await service.signIn(with: code) {
                case .waiting:
                    continue
                case .slowDown:
                    every += 5
                case .refused:
                    return fail(phrases.settings.sharingRefused, log: "the sign-in was refused on the other device")
                case .expired:
                    return fail(phrases.settings.sharingCodeRanOut, log: "the code ran out, or was used already")
                case .signedIn(let pass):
                    // The name is for the settings to say: a sign-in without one is still a sign-in.
                    let name = (try? await service.accountName(pass)) ?? ""
                    guard !Task.isCancelled else { return }
                    keep.keep(SharingAccount(pass: pass, name: name))
                    // Whatever another account left behind is not this one's.
                    keep.keep(SharingMarks())
                    state = .signedIn(name: name)
                    log.note("sharing: \(viewer) signed in\(name.isEmpty ? "" : " as \(name)")")
                    signedIn()
                    return
                }
            }
            fail(phrases.settings.sharingCodeRanOut, log: "the code ran out before anybody entered it")
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            let failure = error as? Failure
            fail(failure.map(phrases.failures.sentence(for:)) ?? phrases.failures.somethingUnexpected,
                 log: failure?.message ?? "the request failed")
        }
    }

    private func fail(_ sentence: String, log line: String) {
        state = .failed(sentence)
        log.note("sharing: no sign-in: \(line)")
    }
}
