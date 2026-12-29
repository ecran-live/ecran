import SwiftUI
import UIKit

/// Shows the engine's surface as it is.
struct SurfaceHost: UIViewControllerRepresentable {
    let surface: UIViewController

    func makeUIViewController(context: Context) -> UIViewController { surface }
    func updateUIViewController(_ controller: UIViewController, context: Context) {}
}
