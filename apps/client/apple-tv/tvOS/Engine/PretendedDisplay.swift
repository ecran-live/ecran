import Domain
import Foundation

/// A TV set that switches in so many seconds, for a run in the
/// simulator, which has no set to switch and allows no asking
/// (`-pretendTVSwitch 3.1`): what a play does around a switch (the file
/// held until the set has answered, what is fetched meanwhile, the
/// loading screen's sentence) can then be seen and timed there. Nothing
/// is switched, and the app's own display is not touched.
@MainActor
final class PretendedDisplay: DisplayMatching {
    private let seconds: Double

    init(seconds: Double) {
        self.seconds = seconds
    }

    var standing: DisplayStanding { DisplayStanding(permission: .allowed) }

    func match(_ request: DisplayRequest) async -> DisplayAnswer {
        try? await Task.sleep(for: .seconds(seconds))
        return .switched(seconds: seconds)
    }

    func release(anotherFollows: Bool) {}
}
