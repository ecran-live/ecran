// Draws the app's image assets: its icon, TMDB's logo, the accent colour
// and the ground's. It writes the whole of `iOS/Assets.xcassets`, the
// `Contents.json` files included, so the catalog is never edited by
// hand.
//
// Run it from anywhere; it finds the catalog and the brand from its own path:
//
//     swift apps/client/ios/Config/make-icons.swift
//
// An argument, if given, is another directory to write the catalog into.
//
// Everything it draws is read from `packages/brand/brand.json`: the
// colours and the mark's numbers. Change them there, then run this.
// TMDB's logo is the one picture that is not drawn:
// `packages/brand/others/tmdb.svg`, copied.
// Nothing is installed; CoreGraphics draws all of it.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let here = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()    // Config
    .deletingLastPathComponent()    // apps/client/ios
let catalog = CommandLine.arguments.count > 1
    ? URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    : here.appendingPathComponent("iOS/Assets.xcassets")

let brand: [String: Any] = {
    let file = here
        .deletingLastPathComponent()    // apps/client
        .deletingLastPathComponent()    // apps
        .deletingLastPathComponent()    // the repository
        .appendingPathComponent("packages/brand/brand.json")
    guard let data = try? Data(contentsOf: file), let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { fatalError("could not read \(file.path)") }
    return object
}()

func number(_ value: Any?) -> CGFloat {
    guard let value = value as? NSNumber else { fatalError("a number is missing from the brand's file") }
    return CGFloat(truncating: value)
}

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func hex(_ name: String) -> UInt32 {
    guard let colours = brand["colours"] as? [String: String], let text = colours[name], text.hasPrefix("#"), text.count == 7,
          let hex = UInt32(text.dropFirst(), radix: 16)
    else { fatalError("the brand has no colour \(name)") }
    return hex
}

func colour(_ name: String) -> CGColor {
    let hex = hex(name)
    return CGColor(colorSpace: sRGB, components: [CGFloat((hex >> 16) & 0xff) / 255, CGFloat((hex >> 8) & 0xff) / 255, CGFloat(hex & 0xff) / 255, 1])!
}

// The mark, "the fold": a play triangle folded along its middle, whole
// above the fold and fainter below it, in the tile's own units.
let fold = brand["fold"] as! [String: Any]
let side = number(fold["side"])
let corners: [CGPoint] = (fold["corners"] as! [Any]).map { pair in
    let pair = pair as! [Any]
    return CGPoint(x: number(pair[0]), y: number(pair[1]))
}
let rounding = number(fold["rounding"])
let foldY = number(fold["foldY"])
let lowerOpacity = number(fold["lowerOpacity"])

/// A drawing `pixels` wide and high, in the tile's units with y growing
/// downward as the brand has it: the tile fills it whole. Nothing of it
/// is see-through: iOS takes an icon that is a full square, and rounds
/// its corners itself.
func drawing(_ pixels: Int, _ body: (CGContext) -> Void) -> CGImage {
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let scale = CGFloat(pixels) / side
    context.translateBy(x: 0, y: CGFloat(pixels))
    context.scaleBy(x: scale, y: -scale)
    body(context)
    return context.makeImage()!
}

/// The tile's ground, to the square's corners: the brand's violet
/// running into its indigo.
func drawGround(_ context: CGContext) {
    let gradient = CGGradient(colorsSpace: sRGB, colors: [colour("violet"), colour("indigo")] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: side, y: side), options: [])
}

/// The fold, white. Its outline is the triangle grown by the rounding;
/// each half is drawn as one layer, so that the lower half's faintness
/// is even where the fill and the stroke overlap.
func drawFold(_ context: CGContext) {
    let far = 4 * side
    let white = colour("white")
    for (half, opacity) in [(CGRect(x: -far, y: -far, width: 2 * far, height: far + foldY), CGFloat(1)),
                            (CGRect(x: -far, y: foldY, width: 2 * far, height: far), lowerOpacity)] {
        context.saveGState()
        context.clip(to: half)
        context.setAlpha(opacity)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setFillColor(white)
        context.setStrokeColor(white)
        context.setLineWidth(2 * rounding)
        context.setLineJoin(.round)
        context.addLines(between: corners)
        context.closePath()
        context.drawPath(using: .fillStroke)
        context.endTransparencyLayer()
        context.restoreGState()
    }
}

func write(_ image: CGImage, _ file: URL) {
    guard let destination = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil) else { fatalError("could not write \(file.path)") }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fatalError("could not write \(file.path)") }
}

func writeContents(_ directory: URL, _ contents: [String: Any] = [:]) {
    var contents = contents
    contents["info"] = ["author": "xcode", "version": 1]
    let data = try! JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    try! (data + Data("\n".utf8)).write(to: directory.appendingPathComponent("Contents.json"))
}

func makeDirectory(_ url: URL) -> URL {
    try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

// The catalog is written whole: what it held before goes.
try? FileManager.default.removeItem(at: catalog)
writeContents(makeDirectory(catalog))

// The icon: one picture, which iOS makes every size from.
let icon = makeDirectory(catalog.appendingPathComponent("AppIcon.appiconset"))
write(drawing(1024) { context in
    drawGround(context)
    drawFold(context)
}, icon.appendingPathComponent("icon.png"))
writeContents(icon, ["images": [["filename": "icon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"]]])

// The accent colour, the brand's violet; and the ground's, its ink,
// which the screen has while the app starts.
func colours(_ name: String) -> [String: Any] {
    func component(_ shift: UInt32) -> String {
        String(format: "0x%02X", (hex(name) >> shift) & 0xff)
    }
    return ["colors": [[
        "idiom": "universal",
        "color": ["color-space": "srgb", "components": ["red": component(16), "green": component(8), "blue": component(0), "alpha": "1.000"]],
    ]]]
}
writeContents(makeDirectory(catalog.appendingPathComponent("AccentColor.colorset")), colours("violet"))
writeContents(makeDirectory(catalog.appendingPathComponent("Ground.colorset")), colours("ink"))

// TMDB's logo, which its terms ask an app that shows its data to show:
// TMDB's own file, as the repository keeps it, copied and not drawn.
let tmdb = makeDirectory(catalog.appendingPathComponent("TMDB.imageset"))
let theirs = here
    .deletingLastPathComponent()    // apps/client
    .deletingLastPathComponent()    // apps
    .deletingLastPathComponent()    // the repository
    .appendingPathComponent("packages/brand/others/tmdb.svg")
try! FileManager.default.copyItem(at: theirs, to: tmdb.appendingPathComponent("tmdb.svg"))
writeContents(tmdb, [
    "images": [["filename": "tmdb.svg", "idiom": "universal"]],
    "properties": ["preserves-vector-representation": true],
])

print("wrote \(catalog.path)")
