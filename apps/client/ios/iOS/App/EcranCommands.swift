import Domain
import Phrasebook
import Presentation
import SwiftUI

/// What the app can do, each with its key, for an iPad that has a
/// keyboard: iPadOS lists these while ⌘ is held, and has them as the
/// menus of its menu bar where it has one. **An item that cannot be
/// used now is dimmed, never hidden, and a key is never the only way
/// to a thing**: each item does what a button of a page does.
///
/// - **The settings**, in the system's own place for an app's (⌘,).
/// - **View**: the sections of the library, the list, the history and
///   the search, as the side bar has them, and the way back from a
///   page that is open over one.
/// - **Playback**: everything a play can do (`PlaybackMenu`).
///
/// A menu acts on what the window shows, through a value the page that
/// shows it hands on while it has a use (`OnTheScreen`): a binding or
/// a model, which stays the same while nothing changed, never a
/// closure. Each menu's items are a view, which is drawn again when
/// what it reads changes.
struct EcranCommands: Commands {
    let dependencies: Dependencies
    /// How often what the window shows has changed (`OnTheScreen`):
    /// read by the app's body, so that these are made anew with it.
    let changes: Int

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            SettingsItem(shows: dependencies.onTheScreen, phrases: dependencies.language.phrasebook)
        }
        CommandGroup(before: .sidebar) {
            LibraryMenu(shows: dependencies.onTheScreen, keepsAHistory: dependencies.keepsAHistory, phrases: dependencies.language.phrasebook)
        }
        CommandMenu(dependencies.language.phrasebook.menus.playback) {
            PlaybackMenu(shows: dependencies.onTheScreen, phrases: dependencies.language.phrasebook)
        }
    }
}

/// The way to the settings, in the system's own place for an app's:
/// iPadOS hands ⌘, to no other command.
private struct SettingsItem: View {
    let shows: OnTheScreen
    let phrases: Phrasebook

    var body: some View {
        Button(phrases.menus.settings) { shows.opensSettings?.wrappedValue = true }
            .keyboardShortcut(",", modifiers: .command)
            .disabled(shows.opensSettings == nil)
    }
}

/// The library's sections, the list, the history and the search, as
/// the side bar has them, and the way back from a page that is open
/// over one. All dimmed under a play.
private struct LibraryMenu: View {
    let shows: OnTheScreen
    let keepsAHistory: Bool
    let phrases: Phrasebook

    var body: some View {
        let entry = shows.libraryEntry
        ForEach(Array(LibraryEntry.browsed.enumerated()), id: \.element) { index, section in
            Button(section.name(in: phrases.sections)) { entry?.wrappedValue = .section(section) }
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                .disabled(entry == nil)
        }
        Button(phrases.browse.myList) { entry?.wrappedValue = .myList }
            .keyboardShortcut("5", modifiers: .command)
            .disabled(entry == nil)
        Button(phrases.history.history) { entry?.wrappedValue = .history }
            .keyboardShortcut("6", modifiers: .command)
            .disabled(entry == nil || !keepsAHistory)
        Button(phrases.sections.search) { shows.asksForSearch?.wrappedValue = true }
            .keyboardShortcut("f", modifiers: .command)
            .disabled(shows.asksForSearch == nil)
        Divider()
        Button(phrases.menus.goBack) { _ = shows.openPages?.wrappedValue.popLast() }
            .keyboardShortcut("[", modifiers: .command)
            .disabled(shows.openPages == nil)
        Divider()
    }
}

/// Everything a play can do, as a menu: the play's own verbs, each with
/// its key. With no play, or where a thing cannot be done now, its item
/// is dimmed: which is which is the kit's (`PlayMenu`), and this view
/// draws it.
///
/// **Not the sound**: on these devices it is the device's own keys',
/// and the player's model is handed no level. The subtitles and the
/// sound of the file are the sheet a button of the bar opens.
struct PlaybackMenu: View {
    let shows: OnTheScreen
    let phrases: Phrasebook

    var body: some View {
        let player = shows.player
        let asksForVersions = shows.asksForVersions
        let fillsTheScreen = shows.fillsTheScreen
        let asksToLeave = shows.asksToLeave
        // What the play's page last said of its menu, while a play has the screen.
        let menu = (player == nil ? nil : shows.playMenu) ?? PlayMenu(of: nil, in: phrases)
        Button(menu.playPause.words) { player?.togglePause() }
            .keyboardShortcut(.space, modifiers: [])
            .disabled(!menu.playPause.isLive)
        Button(menu.back.words) { player?.seek(by: -PlayerModel.step) }
            .keyboardShortcut(.leftArrow, modifiers: [])
            .disabled(!menu.back.isLive)
        Button(menu.forward.words) { player?.seek(by: PlayerModel.step) }
            .keyboardShortcut(.rightArrow, modifiers: [])
            .disabled(!menu.forward.isLive)
        Divider()
        Button(menu.skip.words) { player?.skipIntro() }
            .keyboardShortcut("s", modifiers: [])
            .disabled(!menu.skip.isLive)
        Button(menu.nextEpisode.words) { player?.press(.nextEpisode) }
            .keyboardShortcut(.rightArrow, modifiers: .command)
            .disabled(!menu.nextEpisode.isLive)
        Button(menu.watchTheCredits.words) { _ = player?.watchCredits() }
            .disabled(!menu.watchTheCredits.isLive)
        Divider()
        Button(menu.subtitles.words) { player?.openTracks(on: .subtitles) }
            .disabled(!menu.subtitles.isLive)
        Button(menu.audio.words) { player?.openTracks(on: .audio) }
            .disabled(!menu.audio.isLive)
        Divider()
        let fills = fillsTheScreen?.wrappedValue == true
        Button(fills ? menu.whole.words : menu.fill.words) { fillsTheScreen?.wrappedValue.toggle() }
            .keyboardShortcut("f", modifiers: [])
            .disabled(fillsTheScreen == nil || !menu.fill.isLive)
        Button(phrases.menus.versions) { asksForVersions?.wrappedValue = true }
            .disabled(asksForVersions == nil)
        Divider()
        Button(menu.leave.words) { asksToLeave?.wrappedValue = true }
            .keyboardShortcut(.escape, modifiers: [])
            .disabled(asksToLeave == nil || !menu.leave.isLive)
    }
}
