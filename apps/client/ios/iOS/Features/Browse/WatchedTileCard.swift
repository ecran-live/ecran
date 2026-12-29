import Phrasebook
import Presentation
import SwiftUI

/// The tile of what whoever is watching has finished, on the home page
/// under the server's collection: a tick, its name and the ones finished
/// last. It is there once something was finished, and a tap on it opens
/// the page of all of it.
struct WatchedTileCard: View {
    @Environment(\.phrases) private var phrases
    let tile: WatchedTile
    let open: () -> Void

    var body: some View {
        Button(action: open) { card }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.watched")
            .accessibilityLabel(phrases.browse.watchedTile)
    }

    private var card: some View {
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
        .frame(maxWidth: 360, minHeight: 64)
        .lightensUnderThePointer(from: 0.07, to: 0.12)
        .contentShape(RoundedRectangle(cornerRadius: Layout.corner))
    }
}
