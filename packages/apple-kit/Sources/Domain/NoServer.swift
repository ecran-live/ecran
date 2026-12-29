import Foundation

/// The ways to no server: what the composition root has where it was
/// handed none. Nothing is asked of anybody; a port that would list or
/// tell fails in words, and one that may know nothing knows nothing.
/// The app shows no page that would ask any of them.
public struct NoServer: ServerWays {
    public init() {}

    static let failure = Failure("This build of the app has no server to ask.")

    public func streams(on link: ServerLink) -> any StreamSource { Nothing() }
    public func tap(on link: ServerLink) -> any PlaybackTap { Nothing() }
    public func skips(on link: ServerLink) -> any SkipSource { Nothing() }
    public func trailers(on link: ServerLink) -> any TrailerSource { Nothing() }
    public func charts(on link: ServerLink) -> any ChartSource { Nothing() }
    public func releases(on link: ServerLink, patience: TimeInterval?) -> any ReleaseSource { Nothing() }
    public func related(on link: ServerLink) -> any RelatedSource { Nothing() }
    public func phrases(in language: AppLanguage) -> (any ServerPhrases)? { nil }
    public func refusal(answered: URL?, requested: URL) -> ServerRefusal? { nil }

    private struct Nothing: StreamSource, PlaybackTap, SkipSource, TrailerSource, ChartSource, ReleaseSource, RelatedSource {
        func rows(for playable: Playable) async throws -> [StreamRow] { throw NoServer.failure }
        func started(_ request: PlaybackRequest) async throws { throw NoServer.failure }
        func times(for request: PlaybackRequest) async throws -> SkipTimes? { nil }
        func trailer(of title: Title) -> Trailer? { nil }
        func titles(of chart: Chart) async throws -> ChartTitles { throw NoServer.failure }
        func here(_ titleIDs: [String]) async throws -> [String: Bool] { [:] }
        func related(to title: Title) async throws -> RelatedTitles? { nil }
    }
}
