import Domain
import Foundation
import Networking
import SwiftUI

/// How this build joins a server and speaks to it: what the entry point
/// hands the composition root, made by whoever knows that kind of
/// server. The composition root and the screens name none of it.
struct ServerJoining {
    /// The ways to the server, from the app's two ways of asking over
    /// HTTP: `http`, afresh each time, and `kept`, the same with answers
    /// kept on disk.
    let ways: (_ http: any HTTPClient, _ kept: any HTTPClient) -> any ServerWays
    /// Where the server joined is kept between launches; `service` is the
    /// app's bundle id.
    let store: (_ service: String) -> any ServerLinkStore
    /// The page that joins a server: the first page while there is none,
    /// and the settings' way to another. `onCancel` is there where the
    /// page may be left (a server is joined already); `onJoined` once the
    /// page has joined one (`SessionModel.connect`).
    let page: @MainActor (_ onCancel: (() -> Void)?, _ onJoined: @escaping () -> Void) -> AnyView
    /// A server this run is joined to by its launch arguments, as if the
    /// page had joined it; nil where they name none. What cannot be read
    /// is said in the log.
    let launched: (_ arguments: UserDefaults, _ log: any EventLog) -> ServerLink?
    /// The page in place of the app's once a server no longer takes this
    /// device (`SessionModel.parted`), or while `another` answers at its
    /// address (`SessionModel.strange`), which joins it again; nil for a
    /// kind of server that takes no device back and shows no key.
    var parted: (@MainActor (_ link: ServerLink, _ another: Bool) -> AnyView)?
}
