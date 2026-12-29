import UIKit
import UniformTypeIdentifiers

/// The pairing's code, copied for a paste at the server's page: on an
/// iPhone and an iPad that page opens in the browser over the app, and
/// the code is out of sight where it is typed.
///
/// A code is what pairs a device, so the copy is kept short of what a
/// copy usually is: on this device alone, never handed to the person's
/// other devices, and gone by itself after `stays`.
enum CodeCopy {
    /// For how long the code can be pasted: longer than it takes to open
    /// the server's page and sign in there.
    static let stays: TimeInterval = 5 * 60

    @MainActor
    static func copy(_ code: String) {
        UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier: code]],
                                      options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(stays)])
    }
}
