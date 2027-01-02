import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The window's left edge: the brand's word, the search's field, the
/// app's sections and the list to click, and at its foot the server,
/// one line where a newer version of the app is ready or the one that
/// runs has a fault of security, who is watching (to change), and the
/// way to the settings.
struct SideBar: View {
    @Binding var open: SideBarEntry
    /// The menu bar asked for the search: the field takes the keys.
    @Binding var asksForSearch: Bool
    let link: ServerLink
    /// The search, typed into here and shown beside the side bar.
    let search: SearchModel
    /// The search is wanted: its page takes the library's place.
    let searchBegan: () -> Void
    @Environment(\.phrases) private var phrases
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.openSettings) private var openSettings

    /// The sections that are pages to browse, in the app's order.
    static let sections: [AppSection] = [.home, .series, .films, .anime]

    var body: some View {
        // While the search's page is open no entry of the list is: the
        // field over the list is where it was asked for.
        List(selection: Binding(get: { open }, set: { if let chosen = $0 { open = chosen } })) {
            ForEach(Self.sections, id: \.self) { entry in
                Label(entry.name(in: phrases.sections), systemImage: entry.symbol)
                    .tag(SideBarEntry.section(entry))
            }
            Label(phrases.browse.myList, systemImage: "plus")
                .tag(SideBarEntry.myList)
                .accessibilityIdentifier("sidebar.mylist")
            // Where the server keeps the plays of its people.
            if dependencies.keepsAHistory {
                Label(phrases.history.history, systemImage: "clock.arrow.circlepath")
                    .tag(SideBarEntry.history)
                    .accessibilityIdentifier("sidebar.history")
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .top, spacing: 0) { head }
        .safeAreaInset(edge: .bottom, spacing: 0) { foot }
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 14) {
            BrandWord()
                .fill(.white)
                .frame(width: 19 * BrandWord.proportion, height: 19)
                .accessibilityLabel("Ecran")
            SearchField(model: search, isAskedFor: $asksForSearch, began: searchBegan)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private var foot: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(link.host, systemImage: "server.rack")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            // A newer version is ready, or the one that runs has a fault
            // of security: the one line about it outside the settings,
            // and the way to their part of it.
            if let newer = dependencies.updates.foot {
                Button {
                    dependencies.showsUpdates = true
                    openSettings()
                } label: {
                    Label(newer, systemImage: "arrow.down.circle")
                        .font(.caption)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
                .foregroundStyle(dependencies.updates.isAFault ? Brand.fault : Brand.lighter)
                .accessibilityIdentifier("sidebar.updates")
            }
            Divider()
            HStack(spacing: 6) {
                WhoIsWatching()
                Spacer(minLength: 0)
                // The settings open in their own window (⌘, too).
                SettingsLink {
                    Image(systemName: AppSection.settings.symbol)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("sidebar.settings")
                .accessibilityLabel(phrases.sections.settings)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
