// Draws the app's images into a folder: its icon, as the set of sizes the
// system's own tool makes an icon file from, and the mark the menu bar
// shows.
//
//     swift apps/server/macos/Config/make-icons.swift <a folder>
//     iconutil -c icns <a folder>/AppIcon.iconset
//
// Everything it draws is read from `packages/brand/brand.json`: the
// colours and the mark's numbers. Nothing it writes is kept in the
// repository: `tools/release.sh mac` runs it for each build. Nothing is
// installed; CoreGraphics draws all of it.

import AppKit
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("make-icons: one argument, the folder to write into\n".utf8))
    exit(2)
}
let out = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

let brand: [String: Any] = {
    let file = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()    // Config
        .deletingLastPathComponent()    // apps/server/macos
        .deletingLastPathComponent()    // apps/server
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

func colour(_ name: String, alpha: CGFloat = 1) -> CGColor {
    guard let colours = brand["colours"] as? [String: String], let text = colours[name], text.hasPrefix("#"), text.count == 7,
          let hex = UInt32(text.dropFirst(), radix: 16)
    else { fatalError("the brand has no colour \(name)") }
    return CGColor(colorSpace: sRGB, components: [CGFloat((hex >> 16) & 0xff) / 255, CGFloat((hex >> 8) & 0xff) / 255, CGFloat(hex & 0xff) / 255, alpha])!
}

// The mark, "the fold": a play triangle folded along its middle, whole
// above the fold and fainter below it, in the tile's own units.
let fold = brand["fold"] as! [String: Any]
let side = number(fold["side"])
let tileCorner = number(fold["tileCorner"])
let corners: [CGPoint] = (fold["corners"] as! [Any]).map { pair in
    let pair = pair as! [Any]
    return CGPoint(x: number(pair[0]), y: number(pair[1]))
}
let rounding = number(fold["rounding"])
let foldY = number(fold["foldY"])
let lowerOpacity = number(fold["lowerOpacity"])

/// A drawing `pixels` wide and high, in the tile's units with y growing
/// downward as the brand has it: the tile fills `share` of it, centred.
func drawing(_ pixels: Int, share: CGFloat, _ body: (CGContext) -> Void) -> CGImage {
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(pixels) * share / side
    context.translateBy(x: CGFloat(pixels) * (1 - share) / 2, y: CGFloat(pixels) * (1 + share) / 2)
    context.scaleBy(x: scale, y: -scale)
    body(context)
    return context.makeImage()!
}

func drawTile(_ context: CGContext) {
    let square = CGRect(x: 0, y: 0, width: side, height: side)
    context.saveGState()
    context.addPath(CGPath(roundedRect: square, cornerWidth: tileCorner, cornerHeight: tileCorner, transform: nil))
    context.clip()
    let gradient = CGGradient(colorsSpace: sRGB, colors: [colour("violet"), colour("indigo")] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: side, y: side), options: [])
    context.restoreGState()
}

/// The fold in one colour. Its outline is the triangle grown by the
/// rounding; each half is drawn as one layer, so that the lower half's
/// faintness is even where the fill and the stroke overlap.
func drawFold(_ context: CGContext, _ ink: CGColor) {
    let far = 4 * side
    for (half, opacity) in [(CGRect(x: -far, y: -far, width: 2 * far, height: far + foldY), CGFloat(1)),
                            (CGRect(x: -far, y: foldY, width: 2 * far, height: far), lowerOpacity)] {
        context.saveGState()
        context.clip(to: half)
        context.setAlpha(opacity)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setFillColor(ink)
        context.setStrokeColor(ink)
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
    try! FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let destination = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil) else { fatalError("could not write \(file.path)") }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fatalError("could not write \(file.path)") }
}

// The icon: the tile at the share of the square a Mac's icons keep.
let iconShare: CGFloat = 824.0 / 1024.0
for (points, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
    let image = drawing(points * scale, share: iconShare) { context in
        drawTile(context)
        drawFold(context, colour("white"))
    }
    let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
    write(image, out.appendingPathComponent("AppIcon.iconset/\(name)"))
}

// The menu bar's mark: the fold alone, in one ink, which the menu bar
// tints. It is drawn a little larger than it stands in the tile.
let black = CGColor(colorSpace: sRGB, components: [0, 0, 0, 1])!
for (pixels, name) in [(18, "mark.png"), (36, "mark@2x.png")] {
    write(drawing(pixels, share: 1.3) { drawFold($0, black) }, out.appendingPathComponent(name))
}
