import Presentation
import SwiftUI

/// The app's own colours, the brand's by their names in its file: the
/// violet of the mark on its ink.
enum Brand {
    static let accent = colour("violet")
    static let accentDeep = colour("indigo")
    /// The violet that small words are read in on the ink: the mark's
    /// own is too dark for them there.
    static let lighter = tone(BrandFiles.lighterViolet)
    /// What says that something is wrong and is to be mended, on the ink.
    static let fault = tone(BrandFiles.faultOnDark)
    /// Behind everything.
    static let ground = colour("ink")
    /// A card with nothing in it yet.
    static let placeholder = Color.white.opacity(0.07)

    /// The colour a profile's picture stands on, by the profile's
    /// number (`ProfileColours`): the mark's violet first.
    static func profile(_ colour: Int) -> Color {
        ProfileColours.tone(colour).map { Color(red: $0.red, green: $0.green, blue: $0.blue) } ?? accent
    }

    private static func colour(_ name: String) -> Color {
        tone(BrandFiles.colour(name))
    }

    private static func tone(_ parts: (red: Double, green: Double, blue: Double)) -> Color {
        Color(red: parts.red, green: parts.green, blue: parts.blue)
    }
}
