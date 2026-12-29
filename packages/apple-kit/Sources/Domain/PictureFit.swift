import CoreGraphics
import Foundation

/// Where a picture that was drawn once, at one size, is put in a view
/// of any size.
///
/// A player that is not told when its window changes size draws a
/// film at the size it began with: all of it, with bars beside the film
/// where the film's shape is not the shape it draws at. A window
/// changes size under a hand, and into full screen and out. So what was
/// drawn is scaled and placed, and never drawn anew: as large as lets
/// the film itself fit the view, in its middle. The bars that were
/// drawn beside the film then fall outside the view where the view has
/// the film's shape, and show where it has not.
///
/// **Or as large as lets the film cover the view**, where somebody asks
/// for a screen that is filled: the film's own edges then fall outside
/// a view of another shape, and none of the view is left bare.
public enum PictureFit {
    /// The frame of what was drawn, in the view's own measure.
    ///
    /// - `drawn`: the size the player draws at, whose shape alone matters.
    /// - `film`: the film's shape, its width over its height as it is
    ///   shown; nil until it is known, and what was drawn is then fitted
    ///   whole.
    /// - `fills`: the film covers the view, and loses what of it does
    ///   not fit; else the film is whole, with bars where the view has
    ///   another shape.
    public static func frame(drawn: CGSize, film: Double?, fills: Bool = false, in view: CGSize) -> CGRect {
        let (drawnWide, drawnHigh) = (Double(drawn.width), Double(drawn.height))
        let (wide, high) = (Double(view.width), Double(view.height))
        guard drawnWide > 0, drawnHigh > 0, wide > 0, high > 0 else {
            return CGRect(x: 0, y: 0, width: view.width, height: view.height)
        }
        let shape = drawnWide / drawnHigh
        // How much of what was drawn is the film: all of its width or
        // all of its height, and the rest the bars beside it.
        var across = 1.0, down = 1.0
        if let film, film > 0 {
            if film >= shape { down = shape / film } else { across = film / shape }
        }
        let byWidth = wide / across
        let byHeight = high / down * shape
        let width = fills ? max(byWidth, byHeight) : min(byWidth, byHeight)
        let height = width / shape
        return CGRect(x: (wide - width) / 2, y: (high - height) / 2, width: width, height: height)
    }
}
