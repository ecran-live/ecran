import Domain
import Presentation
import SwiftUI

/// The sign-in to the service the history is shared with,
/// over the settings: a code and where to enter it, as words and
/// as a picture a phone's camera reads. Nothing is typed here; the
/// page's one button leaves it.
struct SharingSignInView: View {
    @Environment(\.phrases) private var phrases
    let model: SharingModel

    var body: some View {
        VStack(spacing: 44) {
            switch model.state {
            case .showing(let code):
                HStack(alignment: .center, spacing: 90) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text(phrases.settings.sharingOpen)
                            .font(.system(size: 31))
                            .foregroundStyle(.secondary)
                        Text(Self.shown(code.address))
                            .font(.system(size: 46, weight: .semibold))
                            .accessibilityIdentifier("sharing.address")
                        Text(phrases.settings.sharingEnterThisCode)
                            .font(.system(size: 31))
                            .foregroundStyle(.secondary)
                            .padding(.top, 14)
                        Text(code.code)
                            .font(.system(size: 96, weight: .heavy, design: .monospaced))
                            .tracking(8)
                            .accessibilityIdentifier("sharing.code")
                    }
                    CodePicture(address: code.address, says: phrases.settings.sharingOrPointACamera)
                }
                HStack(spacing: 16) {
                    ProgressView()
                    Text(phrases.settings.sharingWaitingForTheCode)
                        .font(.system(size: 27))
                        .foregroundStyle(.secondary)
                }
            default:
                HStack(spacing: 16) {
                    ProgressView()
                    Text(phrases.settings.sharingAskingForACode)
                        .font(.system(size: 31))
                        .foregroundStyle(.secondary)
                }
            }
            Button(phrases.common.cancel) { model.cancel() }
                .accessibilityIdentifier("sharing.cancel")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground.ignoresSafeArea())
        // Menu leaves it as its button does.
        .onExitCommand { model.cancel() }
    }

    /// "auth.trakt.tv/activate": what somebody types on a phone.
    private static func shown(_ address: URL) -> String {
        (address.host ?? "") + address.path
    }
}
