import Presentation
import SwiftUI

/// The app's own colours: the violet of the Ecran mark on a
/// near-black ground.
enum Brand {
    static let accent = Color(red: 0x8b / 255, green: 0x5c / 255, blue: 0xf6 / 255)
    static let accentDeep = Color(red: 0x43 / 255, green: 0x38 / 255, blue: 0xca / 255)
    /// Behind everything: black with a breath of the violet in it.
    static let ground = Color(red: 0.035, green: 0.035, blue: 0.055)
    /// A card with nothing in it yet.
    static let placeholder = Color.white.opacity(0.07)

    /// The colour a profile's picture stands on, by the profile's
    /// number (`ProfileColours`): the mark's violet first.
    static func profile(_ colour: Int) -> Color {
        ProfileColours.tone(colour).map { Color(red: $0.red, green: $0.green, blue: $0.blue) } ?? accent
    }
}
