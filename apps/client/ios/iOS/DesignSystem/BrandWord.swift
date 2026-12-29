import SwiftUI

/// The word `ecran`, drawn from its outlines as large as its frame
/// allows, its ink touching the frame's top and left.
struct BrandWord: Shape {
    func path(in rect: CGRect) -> Path {
        let word = BrandFiles.word
        let scale = min(rect.width / word.ink.width, rect.height / word.ink.height)
        let fit = CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -word.ink.minX, y: -word.ink.minY)
        return Path(word.outline).applying(fit)
    }

    /// How wide the word is for each point of its height.
    static var proportion: CGFloat { BrandFiles.word.ink.width / BrandFiles.word.ink.height }
}
