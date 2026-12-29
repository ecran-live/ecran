import Domain
import Foundation
import WebKit

/// What the server's own pages kept on this device, a store a server: those
/// of a server the app is paired with no longer are taken away whole, so
/// that a server that was forgotten leaves no sign-in behind. Which are
/// those is the kit's (`PagesRule.left`).
@MainActor
enum PagesStores {
    /// `current`: the store of the server the app has, where it has one.
    static func keepOnly(_ current: UUID?, log: any EventLog) async {
        for store in PagesRule.left(of: await WKWebsiteDataStore.allDataStoreIdentifiers, besides: current) {
            // A store is not taken away under a web view that still has
            // it: the window that showed it is closing at this moment.
            for attempt in 1...3 {
                do {
                    try await WKWebsiteDataStore.remove(forIdentifier: store)
                    log.note("server pages: what the pages of a server that is this device's no longer kept here was taken away")
                    break
                } catch {
                    guard attempt < 3 else {
                        log.note("server pages: what a server's pages kept here is still in use; it is taken away at the next start")
                        break
                    }
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }
    }
}
