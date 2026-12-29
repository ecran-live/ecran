import Domain
import Foundation

/// What there is to play of a film or an episode: `POST /v1/versions`.
struct EcranStreamSource: StreamSource {
    let ask: ServerAsk
    /// A plugin is given 50 seconds by the server, which the device waits
    /// out and a little more.
    var timeout: TimeInterval = 65

    func rows(for playable: Playable) async throws -> [StreamRow] {
        guard let question = VersionsAsk(playable) else {
            throw Failure("This title's id is not one the server can be asked for.", .titleNotAskable, from: .server)
        }
        do {
            let answer: VersionsAnswer = try await ask.send("POST", "/v1/versions", question, timeout: timeout)
            return answer.versions.enumerated().map { $1.row(at: $0, on: ask.address, heldTo: ask.heldTo) }
        } catch {
            throw Failure.server(error)
        }
    }
}
