import SwiftUI

/// A title's wide picture at the top of a page, at the page's right:
/// fading into the ground on the left, where the page's words are, and
/// at the bottom, where what follows begins.
struct WidePicture: View {
    let url: URL?
    var height: CGFloat = Layout.hero

    var body: some View {
        RemoteImage(url: url, symbol: nil)
            .id(url)
            .transition(.opacity)
            .frame(width: height * 16 / 9, height: height)
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.5)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .mask {
                LinearGradient(stops: [.init(color: .black, location: 0.5), .init(color: .clear, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .accessibilityHidden(true)
    }
}
