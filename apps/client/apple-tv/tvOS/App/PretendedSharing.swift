import Domain
import Foundation

/// An experiment from the launch arguments (`-pretendSharing 1`): a
/// service the history is shared with that gives a code nobody can
/// enter. It shows the sign-in page where this build has no app of
/// Trakt's to sign in with, and asks nothing of anybody. Nothing is
/// ever signed in, told or read through it.
struct PretendedSharing: HistorySharing {
    private static let nothing = Failure("The pretended service has no accounts.")

    func signInCode() async throws -> SignInCode {
        SignInCode(secret: "pretended", code: "5055CC52", address: URL(string: "https://auth.trakt.tv/activate")!,
                   expires: Date().addingTimeInterval(600), every: 5)
    }

    func signIn(with code: SignInCode) async throws -> SignInStep { .waiting }
    func renew(_ pass: SharingPass) async throws -> SharingPass { throw Self.nothing }
    func signOut(_ pass: SharingPass) async {}
    func accountName(_ pass: SharingPass) async throws -> String { throw Self.nothing }
    func tell(_ moment: SharedMoment, of play: SharedPlay, pass: SharingPass) async throws { throw Self.nothing }
    func tell(finished plays: [UntoldFinish], pass: SharingPass) async throws { throw Self.nothing }
    func marks(pass: SharingPass) async throws -> SharingMarks { throw Self.nothing }
    func finished(since: Date?, pass: SharingPass) async throws -> [PlayedElsewhere] { throw Self.nothing }
    func left(pass: SharingPass) async throws -> [PlayedElsewhere] { throw Self.nothing }
}
