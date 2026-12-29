// Draws the app's image assets: the layered app icon, the Top Shelf images,
// the in-app logo and its mark, TMDB's logo and the accent colour. It writes the whole
// of `tvOS/Assets.xcassets`, the `Contents.json` files included, so the
// catalog is never edited by hand.
//
// Run it from anywhere; it finds the catalog and the brand from its own path:
//
//     swift apps/client/apple-tv/Config/make-icons.swift
//
// An argument, if given, is another directory to write the catalog into.
// Then check the result compiles:
//
//     xcrun actool --compile /tmp/out --platform appletvos \
//       --minimum-deployment-target 18.0 \
//       --app-icon "App Icon & Top Shelf Image" --accent-color AccentColor \
//       --output-partial-info-plist /tmp/out/partial.plist \
//       apps/client/apple-tv/tvOS/Assets.xcassets
//
// Everything it draws is read from `packages/brand`: the colours, the
// mark's numbers and the lockup's proportions from `brand.json`, the word
// from `wordmark.json`, which holds its outlines. The word is never set in
// a font here. Change the face there, then run this. TMDB's logo is the
// one picture that is not drawn: `packages/brand/others/tmdb.svg`, copied.
// Nothing is installed; CoreGraphics draws all of it.

import AppKit
import ImageIO
import UniformTypeIdentifiers

// MARK: - The brand, as the repository keeps it

let brandDirectory = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()    // Config
    .deletingLastPathComponent()    // apps/client/apple-tv
    .deletingLastPathComponent()    // apps/client
    .deletingLastPathComponent()    // apps
    .deletingLastPathComponent()    // the repository
    .appendingPathComponent("packages/brand")

func readJSON(_ name: String) -> [String: Any] {
    let url = brandDirectory.appendingPathComponent(name)
    guard let data = try? Data(contentsOf: url),
          let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { fatalError("could not read \(url.path)") }
    return object
}

func number(_ value: Any?) -> CGFloat {
    guard let value = value as? NSNumber else { fatalError("a number is missing from the brand's files") }
    return CGFloat(truncating: value)
}

func point(_ value: Any?) -> CGPoint {
    guard let pair = value as? [Any], pair.count == 2 else { fatalError("a point is missing from the brand's files") }
    return CGPoint(x: number(pair[0]), y: number(pair[1]))
}

let brandFile = readJSON("brand.json")
let wordmarkFile = readJSON("wordmark.json")

// MARK: - Colours

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func colour(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    let red = CGFloat((hex >> 16) & 0xff) / 255
    let green = CGFloat((hex >> 8) & 0xff) / 255
    let blue = CGFloat(hex & 0xff) / 255
    return CGColor(colorSpace: sRGB, components: [red, green, blue, alpha])!
}

/// A colour of `brand.json`, written there as `#8b5cf6`.
func brandColour(_ name: String) -> UInt32 {
    guard let colours = brandFile["colours"] as? [String: String], let text = colours[name],
          text.hasPrefix("#"), text.count == 7, let hex = UInt32(text.dropFirst(), radix: 16)
    else { fatalError("the brand has no colour \(name)") }
    return hex
}

enum Palette {
    static let violet = brandColour("violet")   // the ground's top left, and the accent
    static let indigo = brandColour("indigo")   // the ground's bottom right
    static let white = brandColour("white")     // the mark, and the word on a dark ground
    static let night: UInt32 = 0x0b0b10         // the Top Shelf's background: the app's own ground
}

// MARK: - The mark, in the tile's own units

/// "The fold": a play triangle folded along its horizontal middle, white
/// above the fold and fainter below it. The numbers of `brand.json`.
enum Fold {
    private static let file = brandFile["fold"] as! [String: Any]
    static let side = number(file["side"])
    static let tileCorner = number(file["tileCorner"])
    static let corners = (file["corners"] as! [Any]).map(point)
    /// How far the outline stands out from the corners, which rounds them.
    static let rounding = number(file["rounding"])
    static let foldY = number(file["foldY"])
    static let lowerOpacity = number(file["lowerOpacity"])

    static let centre = CGPoint(x: side / 2, y: side / 2)
    /// The box of the mark's outline, the rounding included.
    static let box: CGRect = {
        let xs = corners.map(\.x), ys = corners.map(\.y)
        return CGRect(
            x: xs.min()! - rounding, y: ys.min()! - rounding,
            width: xs.max()! - xs.min()! + 2 * rounding, height: ys.max()! - ys.min()! + 2 * rounding
        )
    }()
}

/// Runs `body` with the context's coordinates set to the tile's: the
/// tile's point `anchor` at `at`, and one unit of the tile `scale` wide.
func inTileSpace(_ context: CGContext, anchor: CGPoint = Fold.centre, at: CGPoint, scale: CGFloat, _ body: () -> Void) {
    context.saveGState()
    context.translateBy(x: at.x, y: at.y)
    context.scaleBy(x: scale, y: scale)
    context.translateBy(x: -anchor.x, y: -anchor.y)
    body()
    context.restoreGState()
}

/// The ground's diagonal, from the top left of `rect` to its bottom right:
/// a gradient that stretches with the box, as the brand's drawings have it.
func fillGradient(_ context: CGContext, in rect: CGRect) {
    let gradient = CGGradient(
        colorsSpace: sRGB,
        colors: [colour(Palette.violet), colour(Palette.indigo)] as CFArray,
        locations: [0, 1]
    )!
    context.saveGState()
    context.clip(to: rect)
    context.translateBy(x: rect.minX, y: rect.minY)
    context.scaleBy(x: rect.width, y: rect.height)
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: 0, y: 0),
        end: CGPoint(x: 1, y: 1),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    context.restoreGState()
}

/// The rounded square with its ground, in tile space.
func drawTile(_ context: CGContext) {
    let square = CGRect(x: 0, y: 0, width: Fold.side, height: Fold.side)
    context.saveGState()
    context.addPath(CGPath(
        roundedRect: square,
        cornerWidth: Fold.tileCorner,
        cornerHeight: Fold.tileCorner,
        transform: nil
    ))
    context.clip()
    fillGradient(context, in: square)
    context.restoreGState()
}

/// The fold, in tile space. Its outline is the triangle grown by the
/// rounding: the triangle filled, and stroked twice the rounding wide with
/// round joins. Each half is that outline cut at the line of the fold, and
/// is drawn as one layer, so that the lower half's faintness is even
/// where the fill and the stroke overlap.
func drawFold(_ context: CGContext) {
    let far: CGFloat = 4 * Fold.side
    let halves: [(CGRect, CGFloat)] = [
        (CGRect(x: -far, y: -far, width: 2 * far, height: far + Fold.foldY), 1),
        (CGRect(x: -far, y: Fold.foldY, width: 2 * far, height: far), Fold.lowerOpacity),
    ]
    for (half, opacity) in halves {
        context.saveGState()
        context.clip(to: half)
        context.setAlpha(opacity)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setFillColor(colour(Palette.white))
        context.setStrokeColor(colour(Palette.white))
        context.setLineWidth(2 * Fold.rounding)
        context.setLineJoin(.round)
        context.addLines(between: Fold.corners)
        context.closePath()
        context.drawPath(using: .fillStroke)
        context.endTransparencyLayer()
        context.restoreGState()
    }
}

// MARK: - The word

/// `ecran` as outlines, from `wordmark.json`: in the font's units, y
/// growing downward, the baseline at 0.
enum Wordmark {
    private static let ink = wordmarkFile["ink"] as! [String: Any]
    static let left = number(ink["left"])
    static let top = number(ink["top"])
    static let width = number(ink["right"]) - left
    static let height = number(ink["bottom"]) - top

    /// The outlines: moves, lines and quadratic curves, absolute, closed.
    static let path: CGPath = {
        guard let text = wordmarkFile["path"] as? String else { fatalError("the wordmark has no path") }
        let path = CGMutablePath()
        var command: Character = " "
        var numbers: [CGFloat] = []
        func flush() {
            let points = stride(from: 0, to: numbers.count - 1, by: 2).map { CGPoint(x: numbers[$0], y: numbers[$0 + 1]) }
            switch command {
            case "M":
                guard let first = points.first else { fatalError("a move without a point in the wordmark") }
                path.move(to: first)
                points.dropFirst().forEach { path.addLine(to: $0) }
            case "L": points.forEach { path.addLine(to: $0) }
            case "Q":
                guard points.count.isMultiple(of: 2) else { fatalError("a curve without its end in the wordmark") }
                for index in stride(from: 0, to: points.count, by: 2) {
                    path.addQuadCurve(to: points[index + 1], control: points[index])
                }
            case "Z": path.closeSubpath()
            case " ": break
            default: fatalError("the wordmark's path holds \(command), which this script does not draw")
            }
            numbers = []
        }
        var digits = ""
        func endNumber() {
            guard !digits.isEmpty else { return }
            guard let value = Double(digits) else { fatalError("not a number in the wordmark: \(digits)") }
            numbers.append(CGFloat(value))
            digits = ""
        }
        for character in text {
            if character.isLetter {
                endNumber(); flush(); command = character
            } else if character == "," || character == " " {
                endNumber()
            } else if character == "-" && !digits.isEmpty {
                endNumber(); digits = "-"
            } else {
                digits.append(character)
            }
        }
        endNumber(); flush()
        return path
    }()
}

/// The word, white, `height` high, the top left of its letters at `origin`.
func drawWord(_ context: CGContext, origin: CGPoint, height: CGFloat) {
    let scale = height / Wordmark.height
    context.saveGState()
    context.translateBy(x: origin.x, y: origin.y)
    context.scaleBy(x: scale, y: scale)
    context.translateBy(x: -Wordmark.left, y: -Wordmark.top)
    context.addPath(Wordmark.path)
    context.setFillColor(colour(Palette.white))
    context.fillPath()
    context.restoreGState()
}

// MARK: - The Top Shelf

/// The brand's lockup on the app's dark ground: the tile and, right of it,
/// the word, its middle on the line of the fold.
enum TopShelf {
    static let height: CGFloat = 720
    static let tileSide: CGFloat = 320
    static let glowRadius: CGFloat = 600
    static let glowAlpha: CGFloat = 0.6

    private static let lockup = brandFile["lockup"] as! [String: Any]
    static let unit = tileSide / Fold.side
    static let wordHeight = number(lockup["wordHeight"]) * unit
    static let gap = number(lockup["gap"]) * unit
    static let wordWidth = Wordmark.width * wordHeight / Wordmark.height
}

/// The banner, in points: `size` is 1920 or 2320 wide and 720 high. The
/// tile and the word are centred as one group, which keeps both well
/// inside the part of the image every layout shows.
func drawTopShelf(_ context: CGContext, size: CGSize) {
    context.setFillColor(colour(Palette.night))
    context.fill(CGRect(origin: .zero, size: size))

    let groupWidth = TopShelf.tileSide + TopShelf.gap + TopShelf.wordWidth
    let left = ((size.width - groupWidth) / 2).rounded()
    let top = ((size.height - TopShelf.tileSide) / 2).rounded()
    let tileCentre = CGPoint(x: left + TopShelf.tileSide / 2, y: top + TopShelf.tileSide / 2)

    // The glow: indigo, fading as a cosine so it has neither a peak nor an edge.
    let steps = 24
    var glowColours: [CGColor] = []
    var glowLocations: [CGFloat] = []
    for step in 0...steps {
        let t = CGFloat(step) / CGFloat(steps)
        let falloff = pow(cos(t * .pi / 2), 2)
        glowColours.append(colour(Palette.indigo, alpha: TopShelf.glowAlpha * falloff))
        glowLocations.append(t)
    }
    let glow = CGGradient(colorsSpace: sRGB, colors: glowColours as CFArray, locations: glowLocations)!
    context.drawRadialGradient(
        glow,
        startCenter: tileCentre, startRadius: 0,
        endCenter: tileCentre, endRadius: TopShelf.glowRadius,
        options: []
    )

    inTileSpace(context, at: tileCentre, scale: TopShelf.unit) {
        drawTile(context)
        drawFold(context)
    }
    drawWord(
        context,
        origin: CGPoint(
            x: left + TopShelf.tileSide + TopShelf.gap,
            y: top + Fold.foldY * TopShelf.unit - TopShelf.wordHeight / 2
        ),
        height: TopShelf.wordHeight
    )
}

// MARK: - Writing

let fileManager = FileManager.default

/// Draws into a bitmap `points` large at `scale` pixels a point and writes
/// it as a PNG. The drawing sees points, y growing downward as in the SVG.
/// An opaque image is written without an alpha channel.
func writePNG(
    _ url: URL, points: CGSize, scale: CGFloat = 1, opaque: Bool, _ draw: (CGContext) -> Void
) {
    let width = Int((points.width * scale).rounded())
    let height = Int((points.height * scale).rounded())
    let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
    let context = CGContext(
        data: nil, width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: 0,
        space: sRGB, bitmapInfo: alpha.rawValue
    )!
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: scale, y: -scale)
    context.setShouldAntialias(true)
    context.setAllowsAntialiasing(true)
    draw(context)

    let destination = CGImageDestinationCreateWithURL(
        url as CFURL, UTType.png.identifier as CFString, 1, nil
    )!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    guard CGImageDestinationFinalize(destination) else {
        fatalError("could not write \(url.path)")
    }
    print("\(width)x\(height)  \(url.lastPathComponent)")
}

let catalogInfo: [String: Any] = ["author": "xcode", "version": 1]

func writeContents(_ directory: URL, _ contents: [String: Any] = [:]) {
    var object = contents
    object["info"] = catalogInfo
    let data = try! JSONSerialization.data(
        withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    )
    try! (data + Data("\n".utf8)).write(to: directory.appendingPathComponent("Contents.json"))
}

func makeDirectory(_ url: URL) -> URL {
    try! fileManager.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// An image set: one drawing at each of `scales`, named `name.png`,
/// `name@2x.png` and so on.
func writeImageSet(
    _ directory: URL, name: String, idiom: String, points: CGSize, scales: [Int], opaque: Bool,
    _ draw: @escaping (CGContext) -> Void
) {
    let directory = makeDirectory(directory)
    var images: [[String: Any]] = []
    for scale in scales {
        let filename = scale == 1 ? "\(name).png" : "\(name)@\(scale)x.png"
        writePNG(
            directory.appendingPathComponent(filename),
            points: points, scale: CGFloat(scale), opaque: opaque, draw
        )
        images.append(["filename": filename, "idiom": idiom, "scale": "\(scale)x"])
    }
    writeContents(directory, ["images": images])
}

/// The icon's two layers, front first, as tvOS stacks them: the fold over
/// its ground. Each draws in an icon `size` points large; the icon is the
/// tile as high as the icon and as wide as it needs to be, so the fold
/// stands where it does in the tile, and the parallax turns both layers
/// about the same point.
func iconLayers(size: CGSize) -> [(name: String, opaque: Bool, draw: (CGContext) -> Void)] {
    let centre = CGPoint(x: size.width / 2, y: size.height / 2)
    let scale = size.height / Fold.side
    return [
        ("Front", false, { context in
            inTileSpace(context, at: centre, scale: scale) { drawFold(context) }
        }),
        // Full bleed and square cornered: tvOS rounds the icon itself.
        ("Back", true, { context in
            fillGradient(context, in: CGRect(origin: .zero, size: size))
        }),
    ]
}

func writeImageStack(_ directory: URL, size: CGSize, scales: [Int]) {
    let directory = makeDirectory(directory)
    var layers: [[String: Any]] = []
    for layer in iconLayers(size: size) {
        let layerDirectory = makeDirectory(
            directory.appendingPathComponent("\(layer.name).imagestacklayer")
        )
        writeContents(layerDirectory)
        writeImageSet(
            layerDirectory.appendingPathComponent("Content.imageset"),
            name: layer.name, idiom: "tv", points: size, scales: scales, opaque: layer.opaque,
            layer.draw
        )
        layers.append(["filename": layerDirectory.lastPathComponent])
    }
    writeContents(directory, ["layers": layers])
}

// MARK: - The catalog

let defaultCatalog = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appendingPathComponent("tvOS/Assets.xcassets")
let catalog = makeDirectory(
    CommandLine.arguments.dropFirst().first.map { URL(fileURLWithPath: $0) } ?? defaultCatalog
)
writeContents(catalog)

// The app icon and the Top Shelf images, which tvOS wants in one folder.
let brand = makeDirectory(catalog.appendingPathComponent("App Icon & Top Shelf Image.brandassets"))
let homeIcon = CGSize(width: 400, height: 240)
let storeIcon = CGSize(width: 1280, height: 768)
let shelf = CGSize(width: 1920, height: TopShelf.height)
let wideShelf = CGSize(width: 2320, height: TopShelf.height)

writeImageStack(brand.appendingPathComponent("App Icon.imagestack"), size: homeIcon, scales: [1, 2])
writeImageStack(
    brand.appendingPathComponent("App Icon - App Store.imagestack"), size: storeIcon, scales: [1]
)
writeImageSet(
    brand.appendingPathComponent("Top Shelf Image.imageset"),
    name: "TopShelf", idiom: "tv", points: shelf, scales: [1, 2], opaque: true
) { drawTopShelf($0, size: shelf) }
writeImageSet(
    brand.appendingPathComponent("Top Shelf Image Wide.imageset"),
    name: "TopShelfWide", idiom: "tv", points: wideShelf, scales: [1, 2], opaque: true
) { drawTopShelf($0, size: wideShelf) }

func brandAsset(_ filename: String, role: String, size: CGSize) -> [String: Any] {
    [
        "filename": filename, "idiom": "tv", "role": role,
        "size": "\(Int(size.width))x\(Int(size.height))",
    ]
}
writeContents(brand, ["assets": [
    brandAsset("App Icon - App Store.imagestack", role: "primary-app-icon", size: storeIcon),
    brandAsset("App Icon.imagestack", role: "primary-app-icon", size: homeIcon),
    brandAsset("Top Shelf Image Wide.imageset", role: "top-shelf-image-wide", size: wideShelf),
    brandAsset("Top Shelf Image.imageset", role: "top-shelf-image", size: shelf),
]])

// The logo as the brand has it, tile and all: a 256 point image.
let logoSize = CGSize(width: Fold.side, height: Fold.side)
writeImageSet(
    catalog.appendingPathComponent("Logo.imageset"),
    name: "Logo", idiom: "universal", points: logoSize, scales: [1, 2, 3], opaque: false
) { context in
    inTileSpace(context, at: Fold.centre, scale: 1) {
        drawTile(context)
        drawFold(context)
    }
}

// The mark alone, for dark artwork. With no tile around it, it is drawn
// larger: 5 units of margin above and below, where the tile leaves 53.
let markMargin: CGFloat = 5
writeImageSet(
    catalog.appendingPathComponent("LogoMark.imageset"),
    name: "LogoMark", idiom: "universal", points: logoSize, scales: [1, 2, 3], opaque: false
) { context in
    let scale = Fold.side / (Fold.box.height + 2 * markMargin)
    inTileSpace(context, anchor: CGPoint(x: Fold.box.midX, y: Fold.box.midY), at: Fold.centre, scale: scale) {
        drawFold(context)
    }
}

// TMDB's logo, which its terms ask an app that shows its data to show:
// TMDB's own file, as the repository keeps it, copied and not drawn.
let tmdb = makeDirectory(catalog.appendingPathComponent("TMDB.imageset"))
try? fileManager.removeItem(at: tmdb.appendingPathComponent("tmdb.svg"))
try! fileManager.copyItem(at: brandDirectory.appendingPathComponent("others/tmdb.svg"), to: tmdb.appendingPathComponent("tmdb.svg"))
writeContents(tmdb, [
    "images": [["filename": "tmdb.svg", "idiom": "universal"]],
    "properties": ["preserves-vector-representation": true],
])

// The accent: the ground's violet.
let accent = makeDirectory(catalog.appendingPathComponent("AccentColor.colorset"))
func component(_ shift: UInt32) -> String {
    String(format: "0x%02X", (Palette.violet >> shift) & 0xff)
}
writeContents(accent, ["colors": [[
    "idiom": "universal",
    "color": [
        "color-space": "srgb",
        "components": [
            "red": component(16), "green": component(8), "blue": component(0), "alpha": "1.000",
        ],
    ],
]]])

print("wrote \(catalog.path)")
