import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The app's settings, in a window of their own, as a Mac's are (⌘,):
/// which server the app is connected to, the language it speaks, the
/// subtitles of whoever is watching, whether intros are gone past by
/// themselves, whether a long sitting is asked about, the history shared
/// with other devices, what this Mac remembers, and a newer version of
/// the app itself.
///
/// The window stays open beside a play. What would take the play away
/// (another language makes every page anew; another server ends it) is
/// not changed while something plays, and says so.
struct SettingsView: View {
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.openWindow) private var openWindow
    /// What whoever is watching reads, and how it looks: made when the
    /// window shows, and anew for another profile or language.
    @State private var subtitles: SubtitleStyleModel?
    @State private var intros: IntroSkippingModel?
    @State private var sharing: SharingModel?
    @State private var isReplacing = false
    @State private var isConfirmingForget = false
    @State private var isConfirmingClear = false
    @State private var cleared = false

    var body: some View {
        let phrases = dependencies.language.phrasebook
        let plays = dependencies.session.isPlaying
        // The part of a newer version is the last but one: whoever asked
        // for it (the menu's "Check for Updates…", the side bar's line)
        // is shown it, and not the window's top.
        ScrollViewReader { parts in
        Form {
            Section(phrases.settings.server) {
                Text(dependencies.session.link?.host ?? phrases.settings.notConnected)
                    .font(.headline)
                    .accessibilityIdentifier("settings.server")
                // The server's own pages, in a window of their own. A
                // guest's Mac has no way to them, and is shown none.
                if !dependencies.profiles.isAGuests {
                    Button(phrases.settings.manageThisServer) { openWindow(id: ThisApp.serverPages) }
                        .disabled(dependencies.managedServer == nil)
                        .accessibilityIdentifier("settings.server.manage")
                }
                HStack {
                    Button(phrases.settings.useAnotherServer) { isReplacing = true }
                    Button(phrases.settings.forgetThisServer, role: .destructive) { isConfirmingForget = true }
                }
                .disabled(plays || dependencies.session.link == nil)
                if plays { note(phrases.settings.waitsForThePlay) }
            }
            Section(phrases.settings.language) {
                Picker(phrases.settings.language, selection: Binding(get: { dependencies.language.language },
                                                                     set: { dependencies.language.choose($0) })) {
                    // Each under its own name: whoever reads only that
                    // one finds it, whatever the window speaks now.
                    ForEach(dependencies.language.languages, id: \.self) { language in
                        Text(language.ownName).tag(language)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(plays)
                .accessibilityIdentifier("settings.language")
                note(plays ? phrases.settings.waitsForThePlay : dependencies.language.summary)
            }
            if let subtitles { SubtitleSettings(model: subtitles) }
            if let intros {
                Section(intros.heading) {
                    Toggle(phrases.settings.changeIntros(skippedByThemselves: false),
                           isOn: Binding(get: { intros.skipsByItself }, set: { _ in intros.toggle() }))
                        .accessibilityIdentifier("settings.intros")
                    note(intros.summary)
                }
            }
            Section(phrases.settings.stillWatching) {
                Toggle(phrases.settings.changeStillWatching(asks: false),
                       isOn: Binding(get: { dependencies.stillWatching.asks }, set: { _ in dependencies.stillWatching.toggle() }))
                    .accessibilityIdentifier("settings.stillwatching")
                note(dependencies.stillWatching.summary)
            }
            if let sharing { SharingSettings(model: sharing) }
            Section(dependencies.profiles.viewerName.map(phrases.settings.onThisDevice(for:)) ?? phrases.settings.onThisDevice) {
                note(cleared ? phrases.settings.nothingIsRemembered : phrases.settings.whatIsRemembered)
                Button(phrases.settings.clearWhatWasWatched, role: .destructive) { isConfirmingClear = true }
                    .accessibilityIdentifier("settings.clear")
            }
            UpdateSettings(model: dependencies.updates)
                .id(Self.updates)
            Section {
                LabeledContent("Ecran", value: phrases.settings.version(ThisApp.version))
                // Whose data the catalogue is, and the history shared
                // with other devices: their terms ask for these
                // sentences where the app can be read, and TMDB's for
                // its logo, smaller than the app's own.
                VStack(alignment: .leading, spacing: 8) {
                    Image("TMDB")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 18)
                        .accessibilityLabel("TMDB")
                        .accessibilityIdentifier("settings.tmdb.logo")
                    note(phrases.settings.usesTMDB)
                }
                note(phrases.settings.usesTrakt)
            }
        }
        .formStyle(.grouped)
        .frame(width: 560, height: 640)
        .environment(\.phrases, phrases)
        .tint(Brand.accent)
        .preferredColorScheme(.dark)
        .onAppear(perform: make)
        // Another profile has its own subtitles, its own intros and its
        // own account; another language says all of it in other words.
        .onChange(of: dependencies.profiles.current.id) {
            cleared = false
            make()
        }
        .onChange(of: dependencies.language.language) { make() }
        // Asked for while the window was closed, or while it shows.
        .task(id: dependencies.showsUpdates) {
            guard dependencies.showsUpdates else { return }
            dependencies.showsUpdates = false
            // A window that was only now opened has its parts laid out a
            // moment after it shows: the scroll waits for that.
            try? await Task.sleep(for: .milliseconds(200))
            withAnimation { parts.scrollTo(Self.updates, anchor: .top) }
        }
        .sheet(isPresented: $isReplacing) {
            dependencies.joiningPage(onCancel: { isReplacing = false }, onJoined: { isReplacing = false })
                .frame(width: 640, height: 480)
                .environment(\.phrases, phrases)
        }
        .confirmationDialog(phrases.settings.forgetThisServerQuestion, isPresented: $isConfirmingForget, titleVisibility: .visible) {
            Button(phrases.settings.forget, role: .destructive) { dependencies.session.forget() }
            Button(phrases.common.cancel, role: .cancel) {}
        } message: {
            Text(phrases.settings.serverIsForgotten)
        }
        .confirmationDialog(phrases.settings.clearWhatWasWatchedQuestion, isPresented: $isConfirmingClear, titleVisibility: .visible) {
            Button(phrases.settings.clear, role: .destructive) {
                dependencies.clearHistory()
                cleared = true
            }
            Button(phrases.common.cancel, role: .cancel) {}
        } message: {
            Text(dependencies.keepsAHistory ? phrases.settings.whatClearingDoes + " " + phrases.settings.clearingEmptiesTheHistory
                : phrases.settings.whatClearingDoes)
        }
        }
    }

    /// The name the part of a newer version is scrolled to by.
    private static let updates = "updates"

    /// The models of what is whoever's that watches, in the language the
    /// app speaks now. A sign-in under way is the profile's that began it.
    private func make() {
        subtitles = dependencies.subtitleStyleModel()
        intros = dependencies.introSkippingModel()
        sharing?.cancel()
        sharing = dependencies.sharingModel()
    }

    /// What a setting does, in small print under it.
    private func note(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
