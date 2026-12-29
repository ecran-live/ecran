import Domain
import Phrasebook

/// What a screen has of its data. A failure is already a sentence.
public enum Loadable<Value: Sendable>: Sendable {
    case idle
    case loading
    case loaded(Value)
    case failed(String)

    public var value: Value? {
        if case .loaded(let value) = self { return value }
        return nil
    }

    var isIdle: Bool {
        if case .idle = self { return true }
        return false
    }
}

extension Loadable: Equatable where Value: Equatable {}

extension Loadable {
    /// Runs `work` and words its outcome, a failure in the language of
    /// `failures`. Nil when the caller was cancelled: whoever cancelled
    /// decides what the screen shows next. `exactly` is given a
    /// failure's own sentence, in English, for the log. It runs on the
    /// caller's actor, so `work` may touch the caller's state.
    static func outcome(in failures: any FailurePhrases = Phrasebook.english.failures,
                        exactly: ((String) -> Void)? = nil,
                        isolation: isolated (any Actor)? = #isolation,
                        of work: () async throws -> Value) async -> Loadable<Value>? {
        do {
            return .loaded(try await work())
        } catch let failure as Failure {
            exactly?(failure.message)
            return .failed(failures.sentence(for: failure))
        } catch is NoCatalogue {
            // The server has no catalogue to ask: one sentence, which says
            // what its owner does about it.
            exactly?(Phrasebook.english.failures.noCatalogueYet)
            return .failed(failures.noCatalogueYet)
        } catch is CancellationError {
            return nil
        } catch {
            exactly?(Phrasebook.english.failures.somethingUnexpected)
            return .failed(failures.somethingUnexpected)
        }
    }
}
