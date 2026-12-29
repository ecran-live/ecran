import AppKit
import SwiftUI

/// Shows the engine's surface as it is.
struct SurfaceHost: NSViewControllerRepresentable {
    let surface: NSViewController

    func makeNSViewController(context: Context) -> NSViewController { surface }
    func updateNSViewController(_ controller: NSViewController, context: Context) {}
}
