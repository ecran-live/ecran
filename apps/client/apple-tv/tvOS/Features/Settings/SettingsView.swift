import Presentation
import SwiftUI

/// Which server the app is connected to, what it remembers, and what can
/// be done about either.
struct SettingsView: View {
    @Environment(\.phrases) private var phrases
    @Environment(Dependencies.self) private var dependencies
    @State private var isReplacing = false
    @State private var isConfirmingForget = false
    @State private var isConfirmingClear = false
    @State private var cleared = false
    /// "Medium", "Large, on a dark background": read when the page shows.
    @State private var subtitles = ""
    /// Whether whoever is watching has intros gone past by themselves:
    /// made when the page shows, and anew for another profile.
    @State private var intros: IntroSkippingModel?
    /// The history whoever is watching shares with Trakt: made when
    /// the page shows, and anew for another profile.
    @State private var sharing: SharingModel?
    /// Whether the Apple TV lets the app ask the TV for a file's rate:
    /// read when the page shows, and when the app is in front again
    /// (the setting is changed outside the app).
    @State private var tvFollowsTheFile = true
    @Environment(\.openRoute) private var openRoute
    /// The page's first button: where down from the tabs lands, whichever
    /// tab is over which button (the gear stood over "Forget this server").
    @FocusState private var firstHasFocus: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 100) {
            VStack(alignment: .leading, spacing: 22) {
                Image("Logo")
                    .resizable()
                    .frame(width: 180, height: 180)
                Text("Ecran")
                    .font(.system(size: 54, weight: .heavy))
                Text(phrases.settings.version(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""))
                    .font(.system(size: 23))
                    .foregroundStyle(.secondary)
                // Whose data the catalogue is: TMDB's terms ask for its
                // logo, smaller than the app's own, and for this
                // sentence where the app can be read.
                Image("TMDB")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 40)
                    .padding(.top, 18)
                    .accessibilityLabel("TMDB")
                    .accessibilityIdentifier("settings.tmdb.logo")
                Text(phrases.settings.usesTMDB)
                    .font(.system(size: 20))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settings.tmdb")
                // Trakt's terms ask for theirs likewise.
                Text(phrases.settings.usesTrakt)
                    .font(.system(size: 20))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settings.trakt")
                // Only where somebody chose to have the TV follow each
                // file and the Apple TV's own setting keeps
                // it from doing so: what that does and where it is
                // changed. A sentence, nothing to press.
                if dependencies.tvMatching.matches, !tvFollowsTheFile {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(phrases.settings.tvPicture)
                            .font(.system(size: 23))
                            .foregroundStyle(.secondary)
                        Text(phrases.settings.tvDoesNotFollow)
                            .font(.system(size: 23))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 18)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("settings.display")
                }
            }
            .frame(width: 460, alignment: .leading)
            // Seven things to say are more than one screen holds: the
            // column moves under the remote, and its last button is
            // reached by going down.
            ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(phrases.settings.server)
                        .font(.system(size: 23))
                        .foregroundStyle(.secondary)
                    Text(dependencies.session.link?.host ?? phrases.settings.notConnected)
                        .font(.system(size: 34, weight: .semibold))
                    // The server's own pages are shown by the apps that can
                    // show a page: here it is said where.
                    if dependencies.serverIsManagedElsewhere {
                        Text(phrases.settings.managedFromOtherDevices)
                            .font(.system(size: 23))
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("settings.server.managed")
                    }
                }
                // Side by side: the page has four things to say and one screen.
                HStack(spacing: 18) {
                    Button(phrases.settings.useAnotherServer) { isReplacing = true }
                        .focused($firstHasFocus)
                    Button(phrases.settings.forgetThisServer, role: .destructive) { isConfirmingForget = true }
                }
                .modifier(Row())
                Divider().padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 6) {
                    Text(dependencies.profiles.viewerName.map(phrases.settings.subtitles(for:)) ?? phrases.settings.subtitles)
                        .font(.system(size: 23))
                        .foregroundStyle(.secondary)
                    Text(subtitles)
                        .font(.system(size: 27))
                        .accessibilityIdentifier("settings.subtitles")
                }
                Button(phrases.settings.languageSizeAndBackground) { openRoute(.subtitles) }
                    .modifier(Row())
                if let intros {
                    Divider().padding(.vertical, 4)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(intros.heading)
                            .font(.system(size: 23))
                            .foregroundStyle(.secondary)
                        Text(intros.summary)
                            .font(.system(size: 27))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("settings.intros")
                    }
                    Button(intros.action) { intros.toggle() }
                        .accessibilityIdentifier("settings.intros.change")
                        .modifier(Row())
                }
                if let sharing {
                    Divider().padding(.vertical, 4)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(dependencies.profiles.viewerName.map(phrases.settings.sharing(for:)) ?? phrases.settings.sharing)
                            .font(.system(size: 23))
                            .foregroundStyle(.secondary)
                        Text(sharing.summary)
                            .font(.system(size: 27))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("settings.sharing")
                    }
                    if let action = sharing.action {
                        Button(action) { sharing.act() }
                            .accessibilityIdentifier("settings.sharing.change")
                            .modifier(Row())
                    }
                }
                Divider().padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 6) {
                    Text(phrases.settings.language)
                        .font(.system(size: 23))
                        .foregroundStyle(.secondary)
                    Text(dependencies.language.summary)
                        .font(.system(size: 27))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("settings.language")
                }
                // Each under its own name: whoever reads only that one
                // finds it, whatever the page speaks now.
                HStack(spacing: 18) {
                    ForEach(dependencies.language.languages, id: \.self) { language in
                        let isOn = dependencies.language.language == language
                        Button { dependencies.language.choose(language) } label: {
                            Label(language.ownName, systemImage: isOn ? "checkmark" : "globe")
                        }
                        .accessibilityLabel(isOn ? phrases.common.chosen(language.ownName) : language.ownName)
                        .accessibilityIdentifier("settings.language.\(language.rawValue)")
                    }
                }
                .modifier(Row())
                Divider().padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 6) {
                    Text(phrases.settings.searchKeyboard)
                        .font(.system(size: 23))
                        .foregroundStyle(.secondary)
                    Text(dependencies.keyboard.summary)
                        .font(.system(size: 27))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("settings.keyboard")
                }
                Button(dependencies.keyboard.action) { dependencies.keyboard.toggle() }
                    .modifier(Row())
                Divider().padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 6) {
                    Text(phrases.settings.tvMatching)
                        .font(.system(size: 23))
                        .foregroundStyle(.secondary)
                    Text(dependencies.tvMatching.summary)
                        .font(.system(size: 27))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("settings.tvmatching")
                }
                Button(dependencies.tvMatching.action) {
                    dependencies.tvMatching.toggle()
                    // Turned off with the set still at a film's rate: it goes back now.
                    if !dependencies.tvMatching.matches { dependencies.display.giveBack() }
                    tvFollowsTheFile = dependencies.display.standing.permission != .off
                }
                .modifier(Row())
                Divider().padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 6) {
                    Text(phrases.settings.stillWatching)
                        .font(.system(size: 23))
                        .foregroundStyle(.secondary)
                    Text(dependencies.stillWatching.summary)
                        .font(.system(size: 27))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("settings.stillwatching")
                }
                Button(dependencies.stillWatching.action) { dependencies.stillWatching.toggle() }
                    .modifier(Row())
                Divider().padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 6) {
                    Text(phrases.settings.connectionDetails)
                        .font(.system(size: 23))
                        .foregroundStyle(.secondary)
                    Text(dependencies.connection.summary)
                        .font(.system(size: 27))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("settings.connection")
                }
                Button(dependencies.connection.action) { dependencies.connection.toggle() }
                    .modifier(Row())
                Divider().padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 6) {
                    Text(dependencies.profiles.viewerName.map(phrases.settings.onThisDevice(for:)) ?? phrases.settings.onThisDevice)
                        .font(.system(size: 23))
                        .foregroundStyle(.secondary)
                    Text(cleared ? phrases.settings.nothingIsRemembered : phrases.settings.whatIsRemembered)
                        .font(.system(size: 27))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button(phrases.settings.clearWhatWasWatched, role: .destructive) { isConfirmingClear = true }
                    .modifier(Row())
            }
            .frame(maxWidth: 700, alignment: .leading)
            .defaultFocus($firstHasFocus, true, priority: .userInitiated)
            }
            .frame(maxWidth: 700)
        }
        // Another profile has its own to clear, and its own subtitles.
        .onChange(of: dependencies.profiles.current.id) {
            cleared = false
            subtitles = dependencies.subtitleStyleModel().summary
            intros = dependencies.introSkippingModel()
            // A sign-in under way is the profile's that began it.
            sharing?.cancel()
            sharing = dependencies.sharingModel()
        }
        // The page says it in the language it speaks now.
        .onChange(of: dependencies.language.language) {
            intros = dependencies.introSkippingModel()
            sharing?.cancel()
            sharing = dependencies.sharingModel()
        }
        .onAppear {
            subtitles = dependencies.subtitleStyleModel().summary
            intros = dependencies.introSkippingModel()
            if sharing == nil { sharing = dependencies.sharingModel() }
            tvFollowsTheFile = dependencies.display.standing.permission != .off
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            tvFollowsTheFile = dependencies.display.standing.permission != .off
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .background(Brand.ground.ignoresSafeArea())
        // The code to sign in with, over the page, for as long as it is asked for or shown.
        .fullScreenCover(isPresented: Binding(get: { sharing?.isSigningIn ?? false }, set: { if !$0 { sharing?.cancel() } })) {
            if let sharing { SharingSignInView(model: sharing) }
        }
        .fullScreenCover(isPresented: $isReplacing) {
            dependencies.joiningPage(onCancel: { isReplacing = false }, onJoined: { isReplacing = false })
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
            Text(dependencies.keepsAHistory ? phrases.settings.whatClearingDoes + " " + phrases.settings.clearingEmptiesTheHistory : phrases.settings.whatClearingDoes)
        }
    }
}

/// One line of the page's buttons, as wide as the page's column: down
/// goes to the line under it and up to the one over it, wherever in
/// its line the focus was. Without it down from "Forget this server"
/// went past two lines to the button that stood under it.
private struct Row: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .focusSection()
    }
}
