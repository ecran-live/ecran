import Phrasebook
import SwiftUI

/// What a page shows in place of its content when that could not be
/// had: a sentence, why in small print, and a way to try again.
struct ProblemNote: View {
    let headline: String
    var detail: String?
    var retry: (() -> Void)?
    @Environment(\.phrases) private var phrases

    var body: some View {
        VStack(spacing: 12) {
            Text(headline)
                .font(.headline)
                .multilineTextAlignment(.center)
            if let detail {
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if let retry {
                Button(phrases.common.tryAgain, action: retry)
            }
        }
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}
