import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The app once it has a server: the library, with the ways about it
/// that its place has room for. Narrow, as an iPhone and an iPad's
/// window made small, or low, as an iPhone on its side: a bar of tabs
/// at the foot. Wide and not low: a side bar down the left edge, as on
/// a Mac (`Layout.hasASideBar`). A page opened from the library (a
/// title's) stands over the section's own, with its way back; a title's
/// versions are a sheet from the foot. A play takes the screen whole
/// over either, and the library is under it as it was left.
///
/// Every play that somebody asks for begins here, and is put to the
/// question of mobile data first (`MobileDataModel`): the episode that
/// follows one by itself is no new play, and is not.
struct MainView: View {
    let link: ServerLink
    /// Whether the settings are open: kept over this view, which is made
    /// anew when the settings change the app's language or its server.
    @Binding var settings: Bool
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.phrases) private var phrases
    @Environment(\.horizontalSizeClass) private var across
    @Environment(\.verticalSizeClass) private var down
    /// What the library has open: kept here, over both ways about, so
    /// that it stays open when the width changes.
    @State private var open = LibraryEntry.section(.home)
    /// The pages open over that one; the last one shows. Kept here for
    /// the same reason.
    @State private var path: [Route]
    /// What plays, and has the screen; nil: the library has it.
    @State private var playing: PlayIntent?
    /// The versions somebody asked for from the library, listed over it.
    @State private var versions: VersionsOf?
    /// A menu asked for the search.
    @State private var asksForSearch = false

    /// `opensAt`: the pages the library begins with over Home: the
    /// settings' page, where this view is made anew under it.
    init(link: ServerLink, settings: Binding<Bool>, opensAt: [Route] = []) {
        self.link = link
        _settings = settings
        _path = State(initialValue: opensAt)
    }

    /// Whether the place has room for the side bar: wide, and not low.
    private var hasASideBar: Bool { Layout.hasASideBar(across: across, down: down) }

    var body: some View {
        let mobileData = dependencies.mobileData

        ZStack {
            GeometryReader { place in
                Group {
                    if hasASideBar {
                        // A page there is drawn by its own width (`SideBarLibrary`).
                        SideBarLibrary(open: $open, path: $path, asksForSearch: $asksForSearch, link: link)
                    } else {
                        TabsLibrary(open: $open, path: $path, asksForSearch: $asksForSearch, link: link)
                            .environment(\.layout, Layout.narrow.fitted(toHeight: place.size.height))
                    }
                }
                // What an iPad's window keeps of its top left corner for its own buttons.
                .environment(\.windowsButtons, place.windowsButtons)
                .onChange(of: place.windowsButtons, initial: true) { _, taken in
                    if taken > 0 { Dependencies.eventLog.note("window: its own buttons take \(Int(taken)) points of the top's left") }
                }
            }
            // Kept as it is under a play, and out of its way: nothing of
            // it shows, takes a tap or is read aloud.
            .opacity(playing == nil ? 1 : 0)
            .allowsHitTesting(playing == nil)
            .accessibilityHidden(playing != nil)
            if let playing {
                PlayPage(launch: dependencies.launchModel(for: playing, on: link), link: link,
                         leave: { self.playing = nil }, follow: { self.playing = $0 })
                    .id(playing)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: playing)
        // Another section, the list or the search is another page: what
        // was open over the one before does not stand over it.
        .onChange(of: open) { path = [] }
        // A menu asked for the search: its page, with nothing over it.
        // Its field takes the keys and the word back (`SearchField`,
        // and the search's tab).
        .onChange(of: asksForSearch) { _, asked in
            guard asked else { return }
            open = .section(.search)
            path = []
        }
        // The settings are a page while the library has the tabs, and a
        // sheet over it while it has the side bar: they stay open when a window
        // is made the other.
        .onChange(of: path) { _, pages in
            if !hasASideBar { settings = pages.contains(.settings) }
        }
        // The settings asked for by a menu, or by the way to them: a
        // page over the tabs; the sheet over the side bar is the root's.
        .onChange(of: settings) { _, open in
            if open, !hasASideBar, !path.contains(.settings) { path.append(.settings) }
        }
        .onChange(of: hasASideBar) { _, now in
            if now {
                path.removeAll { $0 == .settings }
            } else if settings, !path.contains(.settings) {
                path.append(.settings)
            }
        }
        // A version chosen from the library is played: nothing plays yet.
        .sheet(item: $versions) { asked in
            VersionsSheet(of: asked, model: dependencies.streamsModel(for: asked.playable, on: link),
                          close: { versions = nil }) { row in
                versions = nil
                begin(PlayIntent(title: asked.title, episode: asked.episode, row: row))
            }
        }
        .environment(\.startPlay, StartPlay { begin($0) })
        .environment(\.openPage, OpenPage { path.append($0) })
        .environment(\.openVersions, OpenVersions { versions = $0 })
        .environment(\.openSettings, OpenSettings { settings = true })
        // The menus act on the library while it has the screen, and
        // not under a play: its sections, its way back while a page is
        // open over one, the search and the settings.
        .handsTheMenus(\.libraryEntry, playing == nil ? $open : nil)
        .handsTheMenus(\.asksForSearch, playing == nil ? $asksForSearch : nil)
        .handsTheMenus(\.openPages, playing == nil && !path.isEmpty ? $path : nil)
        .handsTheMenus(\.opensSettings, playing == nil ? $settings : nil)
        .environment(\.posterVerbs, PosterVerbs(play: { play($0) }, versions: { listVersions(of: $0) }))
        .environment(\.isUnderAPlay, playing != nil)
        // A guest is told, once, what the server they play from keeps
        // of them: the same sentence the page their link opened said.
        .alert(phrases.profiles.whatThisServerKeeps, isPresented: Binding(get: { dependencies.profiles.tellsAGuest },
                                                                          set: { if !$0 { dependencies.profiles.guestWasTold() } })) {
            Button(phrases.profiles.understood) { dependencies.profiles.guestWasTold() }
        } message: {
            Text(phrases.profiles.keepsOfAGuest)
        }
        // Before a film is played over mobile data: "Play" is kept,
        // "Not now" keeps nothing and plays nothing.
        .alert(phrases.settings.playOverMobileDataQuestion,
               isPresented: Binding(get: { mobileData.asked != nil }, set: { if !$0 { mobileData.notNow() } })) {
            Button(phrases.settings.notNow, role: .cancel) { mobileData.notNow() }
            Button(phrases.settings.playSo) {
                if let intent = mobileData.play() { playing = intent }
            }
        } message: {
            Text(phrases.settings.notOnWiFi)
        }
    }

    /// Somebody asked for a play: it begins, or waits for the answer to
    /// the question of mobile data.
    private func begin(_ intent: PlayIntent) {
        if let intent = dependencies.mobileData.begin(intent) { playing = intent }
    }

    /// "Play" on a poster's menu and on a page's large picture: what the
    /// title's page would play.
    private func play(_ title: Title) {
        let page = dependencies.titleModel(for: title, on: link)
        Task {
            if let intent = await page.intentOnceKnown() { begin(intent) }
        }
    }

    /// "Versions…" on a poster's menu: the versions of what its Play
    /// would play.
    private func listVersions(of title: Title) {
        let page = dependencies.titleModel(for: title, on: link)
        Task {
            if let asked = await page.versionsOnceKnown() { versions = asked }
        }
    }
}
