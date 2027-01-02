import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The menu bar's own: what the app can do, each with its key, an item
/// dimmed where it cannot be used now and never hidden.
///
/// - **The app's own menu**: under "About", "Check for Updates…", which
///   opens the settings at their part of a newer version and asks the
///   update feed now, where it may be asked; then what the app contains
///   that others wrote, in a window of its own; under the settings, the
///   server's own pages, in theirs.
/// - **View**: the sections of the library, the list and the search,
///   as the side bar has them. Then the way back from a page that is
///   open over the side bar's own. Under them the system's own: the
///   side bar, full screen.
/// - **Playback**: everything a play can do (`PlaybackMenu`), and the
///   versions of what the window shows, to choose among.
///
/// A menu acts on what the window shows: the library says which section
/// is open, and a play hands over its model, each as a value of the
/// window's that is there only while it has a use.
struct EcranCommands: Commands {
    /// The composition root: "Check for Updates…" is its to do.
    let root: Dependencies
    let language: LanguageModel
    /// Whether there is a way to the server's own pages now: the app is
    /// connected to a server, and this Mac is no guest's.
    let managesAServer: Bool
    @FocusedValue(\.libraryEntry) private var entry
    @FocusedValue(\.asksForSearch) private var asksForSearch
    @FocusedValue(\.player) private var player
    @FocusedValue(\.openPages) private var openPages
    @FocusedValue(\.asksForVersions) private var asksForVersions
    @FocusedValue(\.keepsAHistory) private var keepsAHistory
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some Commands {
        let phrases = language.phrasebook
        CommandGroup(after: .appInfo) {
            // Never dimmed: where nobody is asked, the settings say why.
            Button(phrases.menus.checkForUpdates) {
                root.checkForUpdates()
                openSettings()
            }
            Button(phrases.menus.acknowledgements) { openWindow(id: ThisApp.acknowledgements) }
        }
        CommandGroup(after: .appSettings) {
            Button(phrases.menus.manageThisServer) { openWindow(id: ThisApp.serverPages) }
                .disabled(!managesAServer)
        }
        SidebarCommands()
        CommandGroup(before: .sidebar) {
            ForEach(Array(SideBar.sections.enumerated()), id: \.element) { index, section in
                Button(section.name(in: phrases.sections)) { entry?.wrappedValue = .section(section) }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                    .disabled(entry == nil)
            }
            Button(phrases.browse.myList) { entry?.wrappedValue = .myList }
                .keyboardShortcut("5", modifiers: .command)
                .disabled(entry == nil)
            Button(phrases.history.history) { entry?.wrappedValue = .history }
                .keyboardShortcut("6", modifiers: .command)
                .disabled(entry == nil || keepsAHistory != true)
            Button(phrases.sections.search) { asksForSearch?.wrappedValue = true }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(asksForSearch == nil)
            Divider()
            Button(phrases.menus.goBack) { _ = openPages?.wrappedValue.popLast() }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(openPages == nil)
            Divider()
        }
        CommandMenu(phrases.menus.playback) {
            PlaybackMenu(player: player, phrases: phrases, asksForVersions: asksForVersions)
        }
    }
}

/// Everything a play can do, as a menu: the play's own verbs, each with
/// the key the player's page takes it by. With no play, or where a
/// thing cannot be done now, its item is dimmed: which is which is the
/// kit's (`PlayMenu`), and this view draws it. Its last item lists the
/// versions of what plays, or of the title whose page is open.
struct PlaybackMenu: View {
    let player: PlayerModel?
    let phrases: Phrasebook
    /// Where it is said that the versions of what the window shows are
    /// asked for; nil: it shows nothing that has any.
    let asksForVersions: Binding<Bool>?

    var body: some View {
        let screen = player?.screen
        let menu = PlayMenu(of: screen, in: phrases)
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
        // A menu of nothing would not be dimmed: where there is nothing
        // to choose from, its place is a dimmed item of the same name.
        if menu.subtitles.isLive, let options = screen?.tracks?.subtitles {
            Menu(menu.subtitles.words) {
                ForEach(options) { option in
                    Toggle(option.label, isOn: Binding(get: { option.isOn }, set: { _ in player?.chooseSubtitles(option.track) }))
                }
                // How they are drawn: their size, and a dark box behind them.
                if let look = screen?.subtitleLook {
                    Divider()
                    ForEach(SubtitleLook.Size.allCases, id: \.self) { size in
                        Toggle(phrases.tracks.size(size), isOn: Binding(get: { look.size == size }, set: { _ in
                            player?.drawSubtitles(SubtitleLook(size: size, hasBackground: look.hasBackground))
                        }))
                    }
                    Toggle(phrases.tracks.background, isOn: Binding(get: { look.hasBackground }, set: {
                        player?.drawSubtitles(SubtitleLook(size: look.size, hasBackground: $0))
                    }))
                }
            }
        } else {
            Button(menu.subtitles.words) {}
                .disabled(true)
        }
        if menu.audio.isLive, let options = screen?.tracks?.audio {
            Menu(menu.audio.words) {
                ForEach(options) { option in
                    Toggle(option.label, isOn: Binding(get: { option.isOn }, set: { _ in
                        if let track = option.track { player?.chooseAudio(track) }
                    }))
                }
            }
        } else {
            Button(menu.audio.words) {}
                .disabled(true)
        }
        Divider()
        Button(menu.volumeUp.words) { player?.changeSound(by: 1) }
            .keyboardShortcut(.upArrow, modifiers: [])
            .disabled(!menu.volumeUp.isLive)
        Button(menu.volumeDown.words) { player?.changeSound(by: -1) }
            .keyboardShortcut(.downArrow, modifiers: [])
            .disabled(!menu.volumeDown.isLive)
        Button(menu.mute.words) { player?.toggleMute() }
            .keyboardShortcut("m", modifiers: [])
            .disabled(!menu.mute.isLive)
        Divider()
        Button(phrases.menus.versions) { asksForVersions?.wrappedValue = true }
            .disabled(asksForVersions == nil)
    }
}

extension FocusedValues {
    /// The play that has the window.
    @Entry var player: PlayerModel?
}
