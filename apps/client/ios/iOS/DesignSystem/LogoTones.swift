import CoreGraphics
import Foundation
import Presentation

/// Whether each of the catalogue's logos is too dark to be read on the
/// app's ground (`LogoInk` is the rule, and asks the picture), measured
/// once per picture.
@MainActor
final class LogoTones {
    static let shared = LogoTones()

    private var known: [URL: Bool] = [:]

    private init() {}

    func isTooDark(_ picture: CGImage, at url: URL) -> Bool {
        if let answer = known[url] { return answer }
        let answer = LogoInk.isTooDark(picture)
        known[url] = answer
        return answer
    }
}
