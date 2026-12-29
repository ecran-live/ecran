import Domain
import Foundation
import Networking
import SwiftUI

/// How this build joins a server and speaks to it: what the entry point
/// hands the composition root, made by whoever knows that kind of
/// server. The composition root and the pages name none of it.
struct ServerJoining {
    /// The ways to the server, from the app's two ways of asking over
    /// HTTP: `http`, afresh each time, and `kept`, the same with answers
    /// kept on disk.
    let ways: (_ http: any HTTPClient, _ kept: any HTTPClient) -> any ServerWays
    /// Where the server joined is kept between launches; `service` is the
    /// app's bundle id.
    let store: (_ service: String) -> any ServerLinkStore
    /// The page that joins a server: the first page while there is none.
    /// `onCancel` is there where the page may be left (a server is joined
    /// already); `onJoined` once the page has joined one.
    let page: @MainActor (_ onCancel: (() -> Void)?, _ onJoined: @escaping () -> Void) -> AnyView
    /// The page in place of the app's once a server no longer takes this
    /// device, or while `another` answers at its address, which joins it
    /// again; nil for a kind of server that takes no device back and
    /// shows no key.
    var parted: (@MainActor (_ link: ServerLink, _ another: Bool) -> AnyView)?
}
