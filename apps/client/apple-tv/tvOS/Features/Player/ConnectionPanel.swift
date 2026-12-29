import Presentation
import SwiftUI

/// The connection in numbers, for whoever runs the server: a small
/// panel of its own at the screen's edge, apart from the words the
/// household reads. Drawn, never focused.
struct ConnectionPanel: View {
    @Environment(\.phrases) private var phrases
    let facts: [ConnectionFact]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(phrases.connection.connection)
                .font(.system(size: 17, weight: .semibold))
                .kerning(1.6)
                .foregroundStyle(.white.opacity(0.45))
                .padding(.bottom, 3)
            ForEach(facts) { fact in
                HStack(alignment: .firstTextBaseline, spacing: 18) {
                    Text(fact.label)
                        .foregroundStyle(.white.opacity(0.5))
                        .fixedSize()
                    Spacer(minLength: 0)
                    Text(fact.value)
                        .foregroundStyle(.white.opacity(0.88))
                        .monospacedDigit()
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .font(.system(size: 20, weight: .medium))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .frame(width: 520, alignment: .leading)
        .background(Brand.ground.opacity(0.82), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.08)))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("player.connection")
    }
}
