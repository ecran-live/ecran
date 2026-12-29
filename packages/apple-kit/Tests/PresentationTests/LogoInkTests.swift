import CoreGraphics
@testable import Presentation
import Testing

@Suite struct LogoInkTests {
    private func pixels(_ colours: [(r: Double, g: Double, b: Double, a: Double)]) -> [UInt8] {
        colours.flatMap { c in [c.r * c.a, c.g * c.a, c.b * c.a, c.a].map { UInt8(($0 * 255).rounded()) } }
    }

    /// A picture of letters in one colour on a clear ground, as a logo is.
    private func picture(red: Double, green: Double, blue: Double, width: Int = 200, height: Int = 80) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.setFillColor(CGColor(srgbRed: red, green: green, blue: blue, alpha: 1))
        context.fill(CGRect(x: width / 4, y: height / 4, width: width / 2, height: height / 2))
        return context.makeImage()
    }

    @Test func aPictureItselfIsAskedTheSameQuestions() throws {
        let black = try #require(picture(red: 0.02, green: 0.02, blue: 0.02))
        let white = try #require(picture(red: 1, green: 1, blue: 1))
        let red = try #require(picture(red: 0.9, green: 0.1, blue: 0.1))
        #expect(LogoInk.isTooDark(black) && !LogoInk.isTooLight(black))
        #expect(!LogoInk.isTooDark(white) && LogoInk.isTooLight(white))
        #expect(!LogoInk.isTooDark(red) && !LogoInk.isTooLight(red))
        // A picture taller than it is wide is drawn small too, and asked.
        #expect(LogoInk.isTooDark(try #require(picture(red: 0, green: 0, blue: 0, width: 40, height: 400))))
    }

    @Test func aBlackLogoIsTooDarkAndAWhiteOrColouredOneIsNot() {
        let clear = (r: 0.0, g: 0.0, b: 0.0, a: 0.0)
        let black = (r: 0.02, g: 0.02, b: 0.02, a: 1.0)
        let white = (r: 1.0, g: 1.0, b: 1.0, a: 1.0)
        let red = (r: 0.9, g: 0.1, b: 0.1, a: 1.0)
        #expect(LogoInk.isTooDark(premultipliedRGBA: pixels([clear, black, black, clear])))
        #expect(!LogoInk.isTooDark(premultipliedRGBA: pixels([clear, white, white, clear])))
        #expect(!LogoInk.isTooDark(premultipliedRGBA: pixels([red, red, clear])))
        // A soft edge of a white letter is white, however faint.
        #expect(!LogoInk.isTooDark(premultipliedRGBA: pixels([(r: 1, g: 1, b: 1, a: 0.3), white])))
        // Dark navy reads no better than black.
        #expect(LogoInk.isTooDark(premultipliedRGBA: pixels([(r: 0.05, g: 0.08, b: 0.3, a: 1)])))
    }

    @Test func aLogoWithAColouredPartKeepsItsColours() {
        let black = (r: 0.0, g: 0.0, b: 0.0, a: 1.0)
        let yellow = (r: 1.0, g: 0.8, b: 0.0, a: 1.0)
        // A fifth of it is bright: drawn white it would lose that.
        #expect(!LogoInk.isTooDark(premultipliedRGBA: pixels(Array(repeating: black, count: 8) + [yellow, yellow])))
        // One bright speck in twenty does not save it.
        #expect(LogoInk.isTooDark(premultipliedRGBA: pixels(Array(repeating: black, count: 19) + [yellow])))
    }

    @Test func aWordmarkDrawnInWhiteIsTooLightForALightTileAndAColouredOneIsNot() {
        let clear = (r: 0.0, g: 0.0, b: 0.0, a: 0.0)
        let white = (r: 1.0, g: 1.0, b: 1.0, a: 1.0)
        let black = (r: 0.0, g: 0.0, b: 0.0, a: 1.0)
        let red = (r: 0.9, g: 0.1, b: 0.1, a: 1.0)
        #expect(LogoInk.isTooLight(premultipliedRGBA: pixels([clear, white, white, clear])))
        #expect(!LogoInk.isTooLight(premultipliedRGBA: pixels([black, black])))
        #expect(!LogoInk.isTooLight(premultipliedRGBA: pixels([red, red, clear])))
        // HBO Max: black beside a light violet. Neither rule turns it.
        let violet = (r: 0.6, g: 0.4, b: 1.0, a: 1.0)
        #expect(!LogoInk.isTooLight(premultipliedRGBA: pixels([black, black, violet, violet, violet])))
        #expect(!LogoInk.isTooDark(premultipliedRGBA: pixels([black, black, violet, violet, violet])))
        #expect(!LogoInk.isTooLight(premultipliedRGBA: []))
    }

    @Test func nothingDrawnIsNotTooDark() {
        #expect(!LogoInk.isTooDark(premultipliedRGBA: []))
        #expect(!LogoInk.isTooDark(premultipliedRGBA: pixels([(r: 0, g: 0, b: 0, a: 0)])))
    }
}
