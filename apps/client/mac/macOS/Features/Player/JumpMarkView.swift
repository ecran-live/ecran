import Presentation
import SwiftUI

/// A jump made over the bare picture, said at the picture's side for a
/// moment: "+10 s" at the right for a jump forward, "−10 s" at the left
/// for one back. No bar comes up for an arrow's press; this is all that
/// says one happened.
///
/// It is not a button and does not look like one: nothing is to be
/// clicked here. How long it stays and what it says are the model's.
struct JumpMarkView: View {
    let mark: JumpMark?

    var body: some View {
        ZStack {
            if let mark, let text = mark.text {
                HStack(spacing: 8) {
                    if !mark.isForward { Image(systemName: "backward.fill") }
                    Text(text)
                        .monospacedDigit()
                    if mark.isForward { Image(systemName: "forward.fill") }
                }
                .font(.title3.weight(.semibold))
                .padding(.horizontal, 18)
                .frame(height: 44)
                .background(.black.opacity(0.6), in: Capsule())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(text)
                .accessibilityIdentifier("player.jump")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: mark.isForward ? .trailing : .leading)
                .padding(.horizontal, 40)
                .transition(.opacity)
                // Forward and back are two marks, not one that slides across.
                .id(mark.isForward)
            }
        }
        .animation(.easeOut(duration: 0.15), value: mark?.isForward)
        .allowsHitTesting(false)
    }
}
