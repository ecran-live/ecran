import SwiftUI

/// How much of a window's top left corner iPadOS's own three buttons
/// take, across: an iPad's window that is not the whole screen has
/// them there, over whatever an app draws itself. Nothing where the
/// window is the whole screen, on an iPhone, and on an iPadOS that has
/// no such window.
extension EnvironmentValues {
    @Entry var windowsButtons: CGFloat = 0
}

extension GeometryProxy {
    /// What the place this proxy measures loses at its top left corner
    /// to the window's own buttons. iPadOS 26 has such windows and the
    /// word for it; an older one has neither.
    var windowsButtons: CGFloat {
        if #available(iOS 26.0, *) {
            return containerCornerInsets.topLeading.width
        }
        return 0
    }
}

extension View {
    /// Moved aside where the window's own buttons stand over the
    /// corner this view is drawn in. iOS's own bars move aside by
    /// themselves; the brand's word at the head of the side bar and of
    /// Home is the app's own drawing. `from`: how far from the
    /// window's edge the view begins.
    func clearOfTheWindowsButtons(from edge: CGFloat) -> some View {
        modifier(ClearOfTheWindowsButtons(edge: edge))
    }
}

private struct ClearOfTheWindowsButtons: ViewModifier {
    @Environment(\.windowsButtons) private var taken
    let edge: CGFloat

    func body(content: Content) -> some View {
        content.padding(.leading, max(0, taken - edge))
    }
}
