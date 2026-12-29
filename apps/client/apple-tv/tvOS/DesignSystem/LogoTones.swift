import Presentation
import UIKit

/// Whether each of the catalogue's logos is too dark to be read on the
/// app's ground, and each service's wordmark too light for its tile
/// (`LogoInk` is the rule, and asks the picture), measured once per
/// picture.
@MainActor
final class LogoTones {
    static let shared = LogoTones()

    private var known: [URL: Bool] = [:]
    private var knownLight: [URL: Bool] = [:]

    private init() {}

    func isTooDark(_ image: UIImage, at url: URL) -> Bool {
        if let answer = known[url] { return answer }
        let answer = image.cgImage.map { LogoInk.isTooDark($0) } ?? false
        known[url] = answer
        return answer
    }

    func isTooLight(_ image: UIImage, at url: URL) -> Bool {
        if let answer = knownLight[url] { return answer }
        let answer = image.cgImage.map { LogoInk.isTooLight($0) } ?? false
        knownLight[url] = answer
        return answer
    }
}
