import Domain
import Foundation
import Testing

/// A picture drawn once, at a screen's size, in a view of any size.
@Suite struct PictureFitTests {
    /// What a player draws at: a screen that is neither a film's shape nor a television's.
    private let drawn = CGSize(width: 3024, height: 1964)
    private var shape: Double { drawn.width / drawn.height }

    /// The part of a frame that is the film, with the bars beside it left out.
    private func film(_ proportions: Double, of frame: CGRect) -> CGRect {
        proportions >= shape
            ? frame.insetBy(dx: 0, dy: (frame.height - frame.width / proportions) / 2)
            : frame.insetBy(dx: (frame.width - frame.height * proportions) / 2, dy: 0)
    }

    private func isNear(_ one: CGRect, _ other: CGRect) -> Bool {
        abs(one.minX - other.minX) < 0.01 && abs(one.minY - other.minY) < 0.01
            && abs(one.width - other.width) < 0.01 && abs(one.height - other.height) < 0.01
    }

    @Test(arguments: [(16.0 / 9, CGSize(width: 1600, height: 900)), (16.0 / 9, CGSize(width: 960, height: 540)),
                      (4.0 / 3, CGSize(width: 800, height: 600)), (2.39, CGSize(width: 1195, height: 500))])
    func inAViewOfTheFilmsOwnShapeTheFilmHasTheViewWhole(proportions: Double, view: CGSize) {
        let frame = PictureFit.frame(drawn: drawn, film: proportions, in: view)
        #expect(isNear(film(proportions, of: frame), CGRect(origin: .zero, size: view)))
        // What was drawn keeps its shape: it is scaled, never stretched.
        #expect(abs(frame.width / frame.height - shape) < 0.0001)
    }

    @Test func inFullScreenWhatWasDrawnIsTheScreen() {
        let screen = CGSize(width: 1512, height: 982)
        #expect(isNear(PictureFit.frame(drawn: drawn, film: 16.0 / 9, in: screen), CGRect(origin: .zero, size: screen)))
    }

    @Test(arguments: [CGSize(width: 1000, height: 1000), CGSize(width: 2000, height: 600), CGSize(width: 500, height: 900)])
    func inAViewOfAnotherShapeTheFilmIsWholeAndInTheMiddle(view: CGSize) {
        let proportions = 16.0 / 9
        let shown = film(proportions, of: PictureFit.frame(drawn: drawn, film: proportions, in: view))
        // All of it is in the view, it touches two of the view's sides, and it is centred.
        #expect(shown.minX >= -0.01 && shown.minY >= -0.01 && shown.maxX <= view.width + 0.01 && shown.maxY <= view.height + 0.01)
        #expect(abs(shown.width - view.width) < 0.01 || abs(shown.height - view.height) < 0.01)
        #expect(abs(shown.midX - view.width / 2) < 0.01 && abs(shown.midY - view.height / 2) < 0.01)
    }

    @Test func untilTheFilmsShapeIsKnownWhatWasDrawnIsFittedWhole() {
        let view = CGSize(width: 1600, height: 900)
        let frame = PictureFit.frame(drawn: drawn, film: nil, in: view)
        #expect(abs(frame.height - 900) < 0.01 && frame.width < 1600 && abs(frame.midX - 800) < 0.01)
    }

    /// A screen that is filled: the film covers the view, in its
    /// middle, at its own shape, and what does not fit is outside.
    @Test(arguments: [CGSize(width: 1000, height: 1000), CGSize(width: 2000, height: 600), CGSize(width: 874, height: 402)])
    func aFilmThatFillsCoversTheViewAndKeepsItsShape(view: CGSize) {
        let proportions = 16.0 / 9
        let frame = PictureFit.frame(drawn: drawn, film: proportions, fills: true, in: view)
        let shown = film(proportions, of: frame)
        #expect(shown.minX < 0.01 && shown.minY < 0.01 && shown.maxX > view.width - 0.01 && shown.maxY > view.height - 0.01)
        // One of its two measures is the view's own: it is no larger than it has to be.
        #expect(abs(shown.width - view.width) < 0.01 || abs(shown.height - view.height) < 0.01)
        #expect(abs(shown.midX - view.width / 2) < 0.01 && abs(shown.midY - view.height / 2) < 0.01)
        #expect(abs(shown.width / shown.height - proportions) < 0.0001)
        #expect(abs(frame.width / frame.height - shape) < 0.0001)
    }

    @Test func inAViewOfTheFilmsOwnShapeFillingChangesNothing() {
        let view = CGSize(width: 1600, height: 900)
        #expect(isNear(PictureFit.frame(drawn: drawn, film: 16.0 / 9, fills: true, in: view), PictureFit.frame(drawn: drawn, film: 16.0 / 9, in: view)))
    }

    @Test func aViewOrAPictureOfNoSizeIsTheViewItself() {
        #expect(PictureFit.frame(drawn: .zero, film: 1.5, in: CGSize(width: 10, height: 10)) == CGRect(x: 0, y: 0, width: 10, height: 10))
        #expect(PictureFit.frame(drawn: drawn, film: 1.5, in: .zero) == .zero)
    }
}
