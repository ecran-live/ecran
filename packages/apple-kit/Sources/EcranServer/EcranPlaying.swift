import Domain
import Foundation

/// Where the parts of the file that plays are: `POST /v1/skip`.
struct EcranSkipTimes: SkipSource {
    let ask: ServerAsk
    var timeout: TimeInterval = 10

    func times(for request: PlaybackRequest) async throws -> SkipTimes? {
        guard let version = ask.reference(of: request.row) else { return nil }
        do {
            let answer: SkipAnswer = try await ask.send("POST", "/v1/skip", version, timeout: timeout)
            return answer.times
        } catch {
            throw Failure.server(error)
        }
    }
}

/// The word that a file began to play: `POST /v1/started`.
struct EcranPlaybackTap: PlaybackTap {
    let ask: ServerAsk
    var timeout: TimeInterval = 10

    func started(_ request: PlaybackRequest) async throws {
        guard let version = ask.reference(of: request.row) else {
            throw Failure("This file is not one of the server's versions.", .titleNotTellable, from: .server)
        }
        do {
            try await ask.tell("/v1/started", version, timeout: timeout)
        } catch {
            throw Failure.server(error)
        }
    }
}

extension ServerAsk {
    /// The reference a version's address carries, to hand back as it was
    /// handed over. Nil for a file that is not this server's: what is in
    /// its address is nobody else's to be told.
    func reference(of row: StreamRow) -> ReferenceSent? {
        guard let url = row.url, let place = address.url("/v1/play/") else { return nil }
        let whole = url.absoluteString, before = place.absoluteString
        guard whole.hasPrefix(before) else { return nil }
        let reference = String(whole.dropFirst(before.count))
        return reference.isInTheWiresAlphabet ? ReferenceSent(play: reference) : nil
    }
}
