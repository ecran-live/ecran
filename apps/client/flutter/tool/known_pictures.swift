// Writes the pictures the kit's encoder is held to
// (kit/test/picture/known), each made by macOS's own encoder, Core
// Image's, of a made-up address. On a Mac:
//
//     swift tool/known_pictures.swift
//
// A file is the text in its first line, then the picture's rows, a dark
// module a `#` and a light one a `.`, with nothing around it. The files
// are kept: the kit's tests read them and run nothing of this.

import CoreImage
import Foundation

// Names, and no address in numbers: Core Image writes a run of digits,
// dots and colons in the standard's shorter way for them, which the
// kit's encoder does not have, so such a picture is another one.
let texts = [
    "http://a.local",
    "https://cellar.example.com",
    "https://home-media.example.com",
    "https://server.example.com/devices/pair",
    "https://ocean.garden-night.example.com",
    "https://ecran.server.example.com/devices/pair",
    "https://bridge-garden.north-screen.example.com/devices/pair",
    "https://a-server-with-a-long-name.home.example.com:8443/devices/pair",
    "https://screen.series-south.west.south-bridge.films.example.com/devices/pair",
    "https://a-server-whose-name-is-as-long-as-a-picture-of-this-kind-holds.example.com:8443/devices/pair",
]

let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let folder = here.appendingPathComponent("../kit/test/picture/known").standardizedFileURL
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

for (index, text) in texts.enumerated() {
    let filter = CIFilter(name: "CIQRCodeGenerator")!
    filter.setValue(Data(text.utf8), forKey: "inputMessage")
    filter.setValue("M", forKey: "inputCorrectionLevel")
    let image = filter.outputImage!
    let width = Int(image.extent.width), height = Int(image.extent.height)
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    CIContext().render(
        image, toBitmap: &pixels, rowBytes: width * 4, bounds: image.extent,
        format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
    var rows: [[Bool]] = (0..<height).map { row in (0..<width).map { pixels[(row * width + $0) * 4] < 128 } }
    // The light modules around it are cut away.
    rows = rows.filter { $0.contains(true) }
    let first = rows.map { $0.firstIndex(of: true)! }.min()!
    let last = rows.map { $0.lastIndex(of: true)! }.max()!
    rows = rows.map { Array($0[first...last]) }
    precondition(rows.count == last - first + 1, "the picture of \(text) is no square")
    // The corner with no square of its own is the bottom right one.
    if !rows[3][rows.count - 4] { rows.reverse() }
    let lines = [text] + rows.map { String($0.map { $0 ? "#" : "." }) }
    let file = folder.appendingPathComponent("\(index + 1).txt")
    try (lines.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)
    print("\(file.lastPathComponent): \(rows.count) a side, \(text.utf8.count) characters")
}
