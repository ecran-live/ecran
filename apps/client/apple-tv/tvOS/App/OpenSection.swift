import Presentation
import SwiftUI

/// Opens one of the app's sections, for a view that is not the tabs (a
/// browse page's side bar).
struct OpenSection {
    let open: @MainActor (AppSection) -> Void

    @MainActor
    func callAsFunction(_ section: AppSection) { open(section) }
}

extension EnvironmentValues {
    @Entry var openSection = OpenSection(open: { _ in })
}
