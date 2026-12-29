/// The device the app runs on, as its words name it: "this Apple TV",
/// "this Mac", "this iPhone", "this iPad". Each language says it in its own way (`EnglishDevice`,
/// `RomanianDevice`), and a page that names the device is told which
/// when it is made.
///
/// A sentence about what only one device has (the Apple TV's own
/// keyboard, its setting that matches the TV to a film) names that
/// device in so many words, and is shown on no other.
public enum Device: Sendable, Hashable, CaseIterable {
    case appleTV
    case mac
    case iPhone
    case iPad

    /// Whether its screen is what a hand touches: an iPhone or an iPad.
    /// There the server's page opens in a browser on the device itself,
    /// over the app.
    public var isTouched: Bool { self == .iPhone || self == .iPad }
}
