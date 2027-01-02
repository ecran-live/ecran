import CoreGraphics
import Foundation

/// The brand as the repository keeps it (`packages/brand`), read from
/// the two files of it the app carries: the colours and the mark's
/// numbers (`brand.json`), and the word's outlines (`wordmark.json`).
/// Nothing of the mark or the word is written a second time here, and
/// the word is never set in a font.
enum BrandFiles {
    /// The mark: a triangle folded along a line, on a tile `side` wide.
    struct Fold {
        let side: CGFloat
        let tileCorner: CGFloat
        let corners: [CGPoint]
        /// How round its corners are: half the width of the line drawn round it.
        let rounding: CGFloat
        let foldY: CGFloat
        let lowerOpacity: Double
    }

    /// The word `ecran` as outlines, in the font's units: the box its
    /// ink fills, and the outlines themselves. The outlines are made
    /// once and never changed after, which the compiler cannot see of a
    /// `CGPath`.
    struct Word: @unchecked Sendable {
        let ink: CGRect
        let outline: CGPath
    }

    static let fold: Fold = {
        let fold = brand.fold
        return Fold(side: fold.side, tileCorner: fold.tileCorner,
                    corners: fold.corners.map { CGPoint(x: $0[0], y: $0[1]) },
                    rounding: fold.rounding, foldY: fold.foldY, lowerOpacity: fold.lowerOpacity)
    }()

    static let word: Word = {
        let file: WordFile = read("wordmark")
        let ink = CGRect(x: file.ink.left, y: file.ink.top, width: file.ink.right - file.ink.left, height: file.ink.bottom - file.ink.top)
        return Word(ink: ink, outline: OutlineText.path(file.path))
    }()

    /// A colour of the brand's by its name there, as red, green and blue from 0 to 1.
    static func colour(_ name: String) -> (red: Double, green: Double, blue: Double) {
        parts(of: brand.colours[name], called: name)
    }

    /// The lighter of the brand's two other violets, and its colour for
    /// a fault as it is read on a dark ground.
    static var lighterViolet: (red: Double, green: Double, blue: Double) { parts(of: brand.violets["lighter"], called: "the lighter violet") }
    static var faultOnDark: (red: Double, green: Double, blue: Double) { parts(of: brand.states["fault"]?["onDark"], called: "a fault, on dark") }

    private static func parts(of text: String?, called name: String) -> (red: Double, green: Double, blue: Double) {
        guard let text, text.hasPrefix("#"), let hex = UInt32(text.dropFirst(), radix: 16) else {
            preconditionFailure("the brand has no colour called \(name)")
        }
        return (Double((hex >> 16) & 0xff) / 255, Double((hex >> 8) & 0xff) / 255, Double(hex & 0xff) / 255)
    }

    private static let brand: BrandFile = read("brand")

    /// A build without the brand's files is not the app.
    private static func read<File: Decodable>(_ name: String) -> File {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"), let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data) else {
            preconditionFailure("\(name).json of the brand is not in the app, or cannot be read")
        }
        return file
    }

    private struct BrandFile: Decodable {
        struct Fold: Decodable {
            let side: Double
            let tileCorner: Double
            let corners: [[Double]]
            let rounding: Double
            let foldY: Double
            let lowerOpacity: Double
        }

        let colours: [String: String]
        let violets: [String: String]
        let states: [String: [String: String]]
        let fold: Fold
    }

    private struct WordFile: Decodable {
        struct Ink: Decodable {
            let left: Double
            let top: Double
            let right: Double
            let bottom: Double
        }

        let ink: Ink
        let path: String
    }
}
