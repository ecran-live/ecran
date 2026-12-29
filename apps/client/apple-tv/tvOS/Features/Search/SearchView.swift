import Presentation
import SwiftUI

/// Type a title, get series and films while the letters are typed, and
/// names to pick: the viewer's own before anything is typed, then the
/// ones that finish what was typed. What is on "My List" is marked, and
/// holding a poster puts it on or takes it off.
///
/// Menu goes back to the home page, as from every section but that one
/// (`MainView`), with what was typed left as it is.
///
/// The page is one of two, by the keyboard the settings name: the app's
/// own keys in a typewriter's order (`QwertySearch`), or the Apple TV's
/// own keyboard (`SystemKeyboardSearch`). Both type into the same
/// model, so what was typed on one is there on the other.
struct SearchView: View {
    @State private var model: SearchModel
    @State private var hasAppliedLaunchQuery = false
    @Environment(Dependencies.self) private var dependencies
    private let launchQuery: String?

    init(model: SearchModel, launchQuery: String? = nil) {
        _model = State(initialValue: model)
        self.launchQuery = launchQuery
    }

    var body: some View {
        Group {
            switch dependencies.keyboard.keyboard {
            case .qwerty: QwertySearch(model: model)
            case .system: SystemKeyboardSearch(model: model)
            }
        }
        .background(Brand.ground.ignoresSafeArea())
        .onAppear {
            model.refreshListed()
            guard !hasAppliedLaunchQuery else { return }
            hasAppliedLaunchQuery = true
            if let launchQuery { model.setQuery(launchQuery) }
        }
    }
}
