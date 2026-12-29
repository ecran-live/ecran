import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The app's settings: which server the app is connected to, the
/// language it speaks, the subtitles of whoever is watching, whether
/// intros are gone past by themselves, whether a long sitting is asked
/// about, whether a film is played over mobile data without a question,
/// the history shared with other devices where this build shares any,
/// and what this device remembers.
///
/// A page behind who is watching where the library is narrow, and the
/// inside of a sheet where it is wide (`SettingsSheet`). **Neither is
/// reached under a play**, which has the screen whole: nothing here
/// has to wait for one to be over.
struct SettingsPage: View {
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.openURL) private var openURL
    /// The server's own pages, while they have the screen.
    @State private var managing: ServerPagesModel?
    /// What whoever is watching reads, and how it looks: made when the
    /// page shows, and anew for another language.
    @State private var subtitles: SubtitleStyleModel?
    @State private var intros: IntroSkippingModel?
    @State private var sharing: SharingModel?
    @State private var isReplacing = false
    @State private var isConfirmingForget = false
    @State private var isConfirmingClear = false
    @State private var cleared = false

    var body: some View {
        let phrases = dependencies.language.phrasebook
        let mobileData = dependencies.mobileData
        Form {
            Section(phrases.settings.server) {
                Text(dependencies.session.link?.host ?? phrases.settings.notConnected)
                    .font(.headline)
                    .accessibilityIdentifier("settings.server")
                // The server's own pages, over the whole screen. A guest's
                // device has no way to them, and is shown none.
                if !dependencies.profiles.isAGuests {
                    Button(phrases.settings.manageThisServer) { managing = dependencies.serverPagesModel { openURL($0) } }
                        .disabled(dependencies.managedServer == nil)
                        .accessibilityIdentifier("settings.server.manage")
                }
                Button(phrases.settings.useAnotherServer) { isReplacing = true }
                    .accessibilityIdentifier("settings.server.another")
                Button(phrases.settings.forgetThisServer, role: .destructive) { isConfirmingForget = true }
                    .accessibilityIdentifier("settings.server.forget")
            }
            Section {
                Picker(phrases.settings.language, selection: Binding(get: { dependencies.language.language },
                                                                     set: { dependencies.language.choose($0) })) {
                    // Each under its own name: whoever reads only that
                    // one finds it, whatever the page speaks now.
                    ForEach(dependencies.language.languages, id: \.self) { language in
                        Text(language.ownName).tag(language)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("settings.language")
            } footer: {
                Text(dependencies.language.summary)
            }
            if let subtitles { SubtitleSettings(model: subtitles) }
            if let intros {
                Section {
                    Toggle(phrases.settings.changeIntros(skippedByThemselves: false),
                           isOn: Binding(get: { intros.skipsByItself }, set: { _ in intros.toggle() }))
                        .accessibilityIdentifier("settings.intros")
                } header: {
                    Text(intros.heading)
                } footer: {
                    Text(intros.summary)
                }
            }
            Section {
                Toggle(phrases.settings.changeStillWatching(asks: false),
                       isOn: Binding(get: { dependencies.stillWatching.asks }, set: { _ in dependencies.stillWatching.toggle() }))
                    .accessibilityIdentifier("settings.stillwatching")
            } header: {
                Text(phrases.settings.stillWatching)
            } footer: {
                Text(dependencies.stillWatching.summary)
            }
            Section {
                Toggle(phrases.settings.playOverMobileData,
                       isOn: Binding(get: { mobileData.plays }, set: { _ in mobileData.toggle() }))
                    .accessibilityIdentifier("settings.mobiledata")
            } header: {
                Text(phrases.settings.mobileData)
            } footer: {
                Text(mobileData.summary)
            }
            if let sharing { SharingSettings(model: sharing) }
            Section {
                Button(phrases.settings.clearWhatWasWatched, role: .destructive) { isConfirmingClear = true }
                    .accessibilityIdentifier("settings.clear")
            } header: {
                Text(dependencies.profiles.viewerName.map(phrases.settings.onThisDevice(for:)) ?? phrases.settings.onThisDevice)
            } footer: {
                Text(cleared ? phrases.settings.nothingIsRemembered : phrases.settings.whatIsRemembered)
                    .accessibilityIdentifier("settings.remembered")
            }
            Section {
                LabeledContent("Ecran", value: phrases.settings.version(ThisApp.version))
            } footer: {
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
                    Text(dependencies.sharesTheHistory ? phrases.settings.usesTMDB + "\n" + phrases.settings.usesTrakt : phrases.settings.usesTMDB)
                }
                .padding(.top, 6)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Brand.ground.ignoresSafeArea())
        .navigationTitle(AppSection.settings.name(in: phrases.sections))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Brand.ground, for: .navigationBar)
        .toolbar(.visible, for: .navigationBar)
        .environment(\.phrases, phrases)
        .onAppear(perform: make)
        // Another language says all of it in other words.
        .onChange(of: dependencies.language.language) { make() }
        .fullScreenCover(isPresented: Binding(get: { managing != nil }, set: { if !$0 { managing = nil } })) {
            if let managing {
                ServerPagesCover(model: managing) { self.managing = nil }
                    .environment(\.phrases, phrases)
                    .tint(Brand.accent)
                    .preferredColorScheme(.dark)
            }
        }
        // A server that is another, or none, has other pages or none.
        .onChange(of: dependencies.managedServer) { managing = nil }
        .sheet(isPresented: $isReplacing) {
            dependencies.joiningPage(onCancel: { isReplacing = false }, onJoined: { isReplacing = false })
                .environment(\.phrases, phrases)
                .tint(Brand.accent)
                .preferredColorScheme(.dark)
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
            .accessibilityIdentifier("settings.clear.confirm")
            Button(phrases.common.cancel, role: .cancel) {}
        } message: {
            Text(dependencies.keepsAHistory ? phrases.settings.whatClearingDoes + " " + phrases.settings.clearingEmptiesTheHistory
                : phrases.settings.whatClearingDoes)
        }
    }

    /// The models of what is whoever's that watches, in the language the
    /// app speaks now. The history shared with another service has its
    /// part only where this build shares any; a sign-in under way is the
    /// profile's that began it.
    private func make() {
        subtitles = dependencies.subtitleStyleModel()
        intros = dependencies.introSkippingModel()
        sharing?.cancel()
        sharing = dependencies.sharesTheHistory ? dependencies.sharingModel() : nil
    }
}

/// The settings where the library is wide: a sheet over it, with the
/// one button that puts it away.
struct SettingsSheet: View {
    @Environment(Dependencies.self) private var dependencies
    let done: () -> Void

    var body: some View {
        NavigationStack {
            SettingsPage()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(dependencies.language.phrasebook.player.done, action: done)
                            .accessibilityIdentifier("settings.done")
                    }
                }
        }
    }
}
