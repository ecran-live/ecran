/// A device that shows a film on its own screen, or on one the device
/// itself drives (a Mac, an iPhone, an iPad): there is no TV set to ask
/// to follow the file, and nothing is ever asked. To a play it is as
/// where nobody chose to have a set follow.
@MainActor
public final class NoDisplay: DisplayMatching {
    public init() {}

    public var standing: DisplayStanding { DisplayStanding(permission: .notChosen) }

    public func match(_ request: DisplayRequest) async -> DisplayAnswer { .notChosen }

    public func release(anotherFollows: Bool) {}
}
