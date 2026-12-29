import Domain
import Foundation

/// The TV set as the app's own setting has it (Settings > "The TV's
/// frame rate"): where nobody chose to have the set
/// follow each file, nothing is ever asked of it, and no play has a
/// dark screen at its start; where somebody did, this is the set
/// itself.
@MainActor
final class ChosenDisplay: DisplayMatching {
    private let set: SystemDisplay
    private let isChosen: @MainActor () -> Bool

    init(_ set: SystemDisplay, isChosen: @escaping @MainActor () -> Bool) {
        self.set = set
        self.isChosen = isChosen
    }

    var standing: DisplayStanding {
        isChosen() ? set.standing : DisplayStanding(permission: .notChosen)
    }

    func match(_ request: DisplayRequest) async -> DisplayAnswer {
        isChosen() ? await set.match(request) : .notChosen
    }

    func release(anotherFollows: Bool) {
        set.release(anotherFollows: anotherFollows)
    }
}
