import SwiftUI

/// The mark on its tile: the fold, white on the brand's violet running
/// into its indigo. Drawn from the brand's numbers, at whatever size
/// its frame is.
struct BrandMark: View {
    var body: some View {
        Canvas { context, size in
            let fold = BrandFiles.fold
            let scale = min(size.width, size.height) / fold.side
            context.scaleBy(x: scale, y: scale)
            let whole = CGRect(x: 0, y: 0, width: fold.side, height: fold.side)
            context.fill(Path(roundedRect: whole, cornerRadius: fold.tileCorner),
                         with: .linearGradient(Gradient(colors: [Brand.accent, Brand.accentDeep]), startPoint: .zero,
                                               endPoint: CGPoint(x: fold.side, y: fold.side)))
            var triangle = Path()
            triangle.addLines(fold.corners)
            triangle.closeSubpath()
            // The half over the fold, then the fainter one under it: each
            // one layer, so that the faintness is even where the fill and
            // the line round it lie over each other.
            let far = 4 * fold.side
            let halves = [(CGRect(x: -far, y: -far, width: 2 * far, height: far + fold.foldY), 1.0),
                          (CGRect(x: -far, y: fold.foldY, width: 2 * far, height: far), fold.lowerOpacity)]
            for (half, opacity) in halves {
                var part = context
                part.clip(to: Path(half))
                part.opacity = opacity
                part.drawLayer { layer in
                    layer.fill(triangle, with: .color(.white))
                    layer.stroke(triangle, with: .color(.white), style: StrokeStyle(lineWidth: 2 * fold.rounding, lineJoin: .round))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
