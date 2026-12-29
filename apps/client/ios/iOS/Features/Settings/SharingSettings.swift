import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The watch history shared with a service outside this device, for
/// whoever is watching: whether their profile is signed in, and the one
/// thing to do about it. Signing in shows a code and where to enter it,
/// over the settings; nothing is typed here. There only in a build that
/// names an app of its builder's at that service.
struct SharingSettings: View {
    @Environment(\.phrases) private var phrases
    @Environment(Dependencies.self) private var dependencies
    let model: SharingModel

    var body: some View {
        Section {
            if let action = model.action {
                Button(action) { model.act() }
                    .accessibilityIdentifier("settings.sharing.change")
            }
        } header: {
            Text(dependencies.profiles.viewerName.map(phrases.settings.sharing(for:)) ?? phrases.settings.sharing)
        } footer: {
            Text(model.summary)
                .accessibilityIdentifier("settings.sharing")
        }
        // The code to sign in with, for as long as it is asked for or shown.
        .sheet(isPresented: Binding(get: { model.isSigningIn }, set: { if !$0 { model.cancel() } })) {
            SharingSignInSheet(model: model)
                .environment(\.phrases, phrases)
                .presentationDetents([.medium])
                .tint(Brand.accent)
                .preferredColorScheme(.dark)
        }
    }
}

/// The sign-in to the service the history is shared with: a code, and
/// where to enter it as an address to tap, which opens over the app.
/// The code is typed there by a hand: it can be selected here, and the
/// app copies nothing by itself. The sheet's one button leaves it.
struct SharingSignInSheet: View {
    @Environment(\.phrases) private var phrases
    let model: SharingModel

    var body: some View {
        VStack(spacing: 18) {
            switch model.state {
            case .showing(let code):
                VStack(spacing: 8) {
                    Text(phrases.settings.sharingOpen)
                        .foregroundStyle(.secondary)
                    Link(Self.shown(code.address), destination: code.address)
                        .font(.title3.weight(.semibold))
                        .accessibilityIdentifier("sharing.address")
                    Text(phrases.settings.sharingEnterThisCode)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                    Text(code.code)
                        .font(.system(size: 36, weight: .heavy, design: .monospaced))
                        .tracking(4)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("sharing.code")
                }
                .multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(phrases.settings.sharingWaitingForTheCode)
                        .foregroundStyle(.secondary)
                }
            default:
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(phrases.settings.sharingAskingForACode)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 30)
            }
            Button(phrases.common.cancel) { model.cancel() }
                .accessibilityIdentifier("sharing.cancel")
        }
        .padding(26)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground.ignoresSafeArea())
    }

    /// "auth.trakt.tv/activate": what the address is shown as.
    private static func shown(_ address: URL) -> String {
        (address.host ?? "") + address.path
    }
}
