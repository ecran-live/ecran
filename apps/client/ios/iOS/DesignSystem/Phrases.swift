import Phrasebook
import SwiftUI

extension EnvironmentValues {
    /// Everything a view says, in the language the app speaks and as an
    /// iPhone's or an iPad's app says it. Set once, at the root
    /// (`RootView`), from `Dependencies.language`; a view never writes a
    /// sentence of its own.
    @Entry var phrases = Phrasebook.of(.english, on: .iPhone)
}
