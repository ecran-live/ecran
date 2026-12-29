import CoreGraphics
import Foundation

/// Whether a title's name as artwork can be read on the app's dark
/// ground. The catalogue's logos were drawn for whatever page they came
/// from: some are black (Severance) and vanish on a dark picture. Such
/// a one is drawn in white instead, as a shape.
///
/// And the other way about for a streaming service's wordmark, which
/// stands on a light tile: one drawn in white for a dark page is drawn
/// in black instead.
public enum LogoInk {
    /// A pixel lighter than this cannot be read on a light tile.
    public static let lightAbove = 0.8
    /// A pixel darker than this (0 black, 1 white) cannot be read on the ground.
    public static let darkBelow = 0.22
    /// When this much of what is drawn is that dark, the logo is too dark.
    public static let share = 0.9

    /// `pixels`: RGBA, 8 bits each, the colours multiplied by their
    /// alpha (as a bitmap context holds them). A picture with nothing
    /// drawn in it is not too dark: there is nothing to turn white.
    public static func isTooDark(premultipliedRGBA pixels: [UInt8]) -> Bool {
        var drawn = 0.0
        var dark = 0.0
        var index = 0
        while index + 3 < pixels.count {
            let alpha = Double(pixels[index + 3]) / 255
            if alpha >= 0.1 {
                let light = (0.2126 * Double(pixels[index]) + 0.7152 * Double(pixels[index + 1])
                    + 0.0722 * Double(pixels[index + 2])) / 255 / alpha
                drawn += alpha
                if light < darkBelow { dark += alpha }
            }
            index += 4
        }
        return drawn > 0 && dark / drawn >= share
    }

    /// The same question for a light ground: nearly all of what is
    /// drawn is too light to be read on it.
    public static func isTooLight(premultipliedRGBA pixels: [UInt8]) -> Bool {
        var drawn = 0.0
        var light = 0.0
        var index = 0
        while index + 3 < pixels.count {
            let alpha = Double(pixels[index + 3]) / 255
            if alpha >= 0.1 {
                let tone = (0.2126 * Double(pixels[index]) + 0.7152 * Double(pixels[index + 1])
                    + 0.0722 * Double(pixels[index + 2])) / 255 / alpha
                drawn += alpha
                if tone > lightAbove { light += alpha }
            }
            index += 4
        }
        return drawn > 0 && light / drawn >= share
    }

    /// The same two questions of a picture itself, drawn small for the
    /// rule to ask: false where it cannot be drawn.
    public static func isTooDark(_ picture: CGImage) -> Bool {
        pixels(of: picture).map(isTooDark(premultipliedRGBA:)) ?? false
    }

    public static func isTooLight(_ picture: CGImage) -> Bool {
        pixels(of: picture).map(isTooLight(premultipliedRGBA:)) ?? false
    }

    /// The picture drawn 64 across, its colours multiplied by their
    /// alpha: enough to say what tone it is of, at a small cost.
    static func pixels(of picture: CGImage) -> [UInt8]? {
        guard picture.width > 0, picture.height > 0 else { return nil }
        let width = 64
        let height = max(1, min(64, Int((Double(picture.height) / Double(picture.width) * 64).rounded())))
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? pixels : nil
    }
}
