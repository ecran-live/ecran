import Phrasebook
import Presentation
import SwiftUI

/// The tile of what whoever is watching has finished, on the home page
/// under the server's collection: a tick, its name and the ones finished
/// last. A click
/// opens the page of them. It is there once something was finished.
struct WatchedTileCard: View {
    @Environment(\.phrases) private var phrases
    let tile: WatchedTile
    let open: () -> Void
    @State private var hasThePointer = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(Brand.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text(phrases.browse.watchedTitles)
                        .font(.headline)
                    Text(tile.leadNames)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .frame(width: 360, height: 64)
            .background(.white.opacity(hasThePointer ? 0.12 : 0.07), in: RoundedRectangle(cornerRadius: Layout.corner))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hasThePointer = $0 }
        .accessibilityIdentifier("home.watched")
        .accessibilityLabel(phrases.browse.watchedTile)
    }
}
