import Phrasebook
import SwiftUI

extension EnvironmentValues {
    /// Everything a view says, in the language the app speaks. Set once,
    /// at the root (`RootView`), from `Dependencies.language`; a view
    /// never writes a sentence of its own.
    @Entry var phrases = Phrasebook.english
}
