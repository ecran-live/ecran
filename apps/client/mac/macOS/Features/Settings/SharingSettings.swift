import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The watch history shared with a service outside this Mac, for
/// whoever is watching: whether their profile is signed in, and the one
/// thing to do about it. Signing in shows a code and where to enter it,
/// over the settings; nothing is typed here.
struct SharingSettings: View {
    @Environment(\.phrases) private var phrases
    @Environment(Dependencies.self) private var dependencies
    let model: SharingModel

    var body: some View {
        Section(dependencies.profiles.viewerName.map(phrases.settings.sharing(for:)) ?? phrases.settings.sharing) {
            Text(model.summary)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("settings.sharing")
            if let action = model.action {
                Button(action) { model.act() }
                    .accessibilityIdentifier("settings.sharing.change")
            }
        }
        // The code to sign in with, for as long as it is asked for or shown.
        .sheet(isPresented: Binding(get: { model.isSigningIn }, set: { if !$0 { model.cancel() } })) {
            SharingSignInSheet(model: model)
                .environment(\.phrases, phrases)
        }
    }
}

/// The sign-in to the service the history is shared with: a code and
/// where to enter it, as an address to click, and as a picture a phone's
/// camera reads. The sheet's one button leaves it.
struct SharingSignInSheet: View {
    @Environment(\.phrases) private var phrases
    let model: SharingModel

    var body: some View {
        VStack(spacing: 22) {
            switch model.state {
            case .showing(let code):
                HStack(alignment: .center, spacing: 36) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(phrases.settings.sharingOpen)
                            .foregroundStyle(.secondary)
                        // On a Mac the page is a click away; the code is
                        // still typed by a hand.
                        Link(Self.shown(code.address), destination: code.address)
                            .font(.title3.weight(.semibold))
                            .accessibilityIdentifier("sharing.address")
                        Text(phrases.settings.sharingEnterThisCode)
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)
                        Text(code.code)
                            .font(.system(size: 40, weight: .heavy, design: .monospaced))
                            .tracking(4)
                            .textSelection(.enabled)
                            .accessibilityIdentifier("sharing.code")
                    }
                    CodePicture(address: code.address, says: phrases.settings.sharingOrPointACamera)
                }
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
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("sharing.cancel")
        }
        .padding(26)
        .frame(width: 580)
    }

    /// "auth.trakt.tv/activate": what the address is shown as.
    private static func shown(_ address: URL) -> String {
        (address.host ?? "") + address.path
    }
}
