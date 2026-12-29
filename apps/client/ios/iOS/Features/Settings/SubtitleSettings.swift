import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The subtitles of whoever is watching, chosen away from a play: which
/// language is on by itself in a film or a series nobody chose any for,
/// and how they look (the same look the player's sheet changes). Used
/// from the next play on.
struct SubtitleSettings: View {
    @Environment(\.phrases) private var phrases
    let model: SubtitleStyleModel

    var body: some View {
        Section {
            Picker(phrases.settings.subtitleLanguage, selection: Binding(get: { model.reads }, set: { model.read($0) })) {
                ForEach(model.languages, id: \.self) { language in
                    Text(model.name(of: language)).tag(language)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("settings.subtitles.language")
            Picker(phrases.settings.sizeAndBackground, selection: Binding(get: { model.look.size }, set: { model.choose($0) })) {
                ForEach(model.sizes, id: \.self) { size in
                    Text(phrases.tracks.size(size)).tag(size)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("settings.subtitles.size")
            Toggle(phrases.tracks.background, isOn: Binding(get: { model.look.hasBackground }, set: { model.setBackground($0) }))
                .accessibilityIdentifier("settings.subtitles.background")
        } header: {
            Text(model.viewer.map(phrases.settings.subtitles(for:)) ?? phrases.settings.subtitles)
        } footer: {
            Text(phrases.settings.onByItselfUnlessChosen + " " + phrases.settings.samePanelWhilePlaying)
        }
        // The player's sheet may have changed the look since.
        .onAppear { model.refresh() }
    }
}
