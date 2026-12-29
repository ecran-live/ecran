import CoreGraphics
import Foundation

/// The picture at a place of a play's file, small: what stands over the
/// bar's knob while an arrow is held, so that a scene is found by eye
/// and not by the clock.
///
/// It is taken from the file's own keyframes, every one the file has,
/// on this Apple TV, from as much of the file as is here: the one at
/// or just before the place asked for, 1 to 4 s before it in most files
/// and up to 10 s in a film ripped from a disc.
public struct ScenePicture: Equatable, Sendable {
    /// Where in the file the picture is, in seconds.
    public let at: Double
    public let width: Int
    public let height: Int
    /// `width × height` pixels, row after row, four bytes each: blue,
    /// green, red and one that means nothing.
    public let pixels: Data

    public init(at: Double, width: Int, height: Int, pixels: Data) {
        self.at = at
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// A keyframe further before the place than this is another scene:
    /// three times the longest gap a file is made with.
    public static let nearEnough = 30.0

    /// Whether this is the picture of that place: its keyframe is at
    /// the place or a little before it. A picture from anywhere else is
    /// not shown: over the knob stands the scene under it, or nothing
    /// (the clock alone).
    public func shows(_ place: Double) -> Bool {
        at <= place + 1 && place - at <= Self.nearEnough
    }
}

extension ScenePicture {
    /// The picture for a screen: its bytes as they are, not copied.
    public var image: CGImage? {
        guard width > 0, height > 0, pixels.count >= width * height * 4,
              let provider = CGDataProvider(data: pixels as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
