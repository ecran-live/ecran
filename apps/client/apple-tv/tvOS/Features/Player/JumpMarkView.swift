import Presentation
import SwiftUI

/// A jump made over the bare picture, said at the picture's side for a
/// moment: "+10 s" at the right for a jump forward, "−10 s" at the
/// left for one back. No bar comes up for a jump; this is all that
/// says one happened.
///
/// It is not a button and does not look like one: nothing is to be
/// pressed here. How long it stays and what it says are the model's.
struct JumpMarkView: View {
    let mark: JumpMark?

    var body: some View {
        ZStack {
            if let mark, let text = mark.text {
                HStack(spacing: 14) {
                    if !mark.isForward { Image(systemName: "backward.fill") }
                    Text(text)
                        .monospacedDigit()
                    if mark.isForward { Image(systemName: "forward.fill") }
                }
                .font(.system(size: 34, weight: .semibold))
                .padding(.horizontal, 34)
                .frame(height: 84)
                .background(.black.opacity(0.6), in: Capsule())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(text)
                .accessibilityIdentifier("player.jump")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: mark.isForward ? .trailing : .leading)
                .padding(.horizontal, Layout.gutter)
                .transition(.opacity)
                // Forward and back are two marks, not one that slides across.
                .id(mark.isForward)
            }
        }
        .animation(.easeOut(duration: 0.15), value: mark?.isForward)
        .allowsHitTesting(false)
    }
}
