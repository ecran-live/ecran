import Domain
import Observation

/// Which server the app talks to, kept between launches by the ways that
/// joined it. With none, the app shows the page that joins one; with one
/// that no longer takes this device, the page that says so.
@MainActor
@Observable
public final class SessionModel {
    public private(set) var link: ServerLink?
    /// The server that no longer takes this device, until it is joined
    /// again or another is.
    public private(set) var parted: ServerLink?
    /// The server this device was paired with, while another answers at its
    /// address. It is kept as it was: the app looks again at its next start,
    /// and when somebody comes back to it.
    public private(set) var strange: ServerLink?

    private let store: any ServerLinkStore
    private let log: any EventLog
    /// Something plays: its page is not taken from under it. What is on
    /// this device plays on, and the word comes when the play is over.
    /// A page that would take the play away by what it changes (the
    /// app's language, on a device whose settings stay open beside a
    /// play) reads it, and waits.
    public private(set) var isPlaying = false
    @ObservationIgnored private var partedMeanwhile: ServerLink?
    @ObservationIgnored private var strangeMeanwhile = false

    public init(store: any ServerLinkStore, log: any EventLog) {
        self.store = store
        self.log = log
        let kept = store.load()
        if let kept, kept.isParted {
            parted = kept
            log.note("session: \(kept) no longer takes this device")
        } else {
            link = kept
            log.note(kept.map { "session: \($0)" } ?? "session: no server yet")
        }
    }

    /// The app is joined to this server from now on, as the page that
    /// joined it made it.
    public func connect(_ joined: ServerLink) {
        if !store.save(joined) {
            log.note("session: the server could not be kept; it holds for this launch only")
        }
        link = joined
        (parted, strange) = (nil, nil)
        (partedMeanwhile, strangeMeanwhile) = (nil, false)
        log.note("session: \(joined)")
    }

    public func forget() {
        store.save(nil)
        link = nil
        (parted, strange) = (nil, nil)
        (partedMeanwhile, strangeMeanwhile) = (nil, false)
        log.note("session: the server is forgotten")
    }

    /// The server asked on `from` no longer takes this device: what opened
    /// it is forgotten at once, and the page that says so comes now, or
    /// once nothing plays. An answer to a link the app has left since
    /// changes nothing.
    public func part(from: ServerLink, left: ServerLink) {
        guard link == from, partedMeanwhile == nil else { return }
        store.save(left)
        log.note("session: \(left) no longer takes this device\(isPlaying ? "; it is said once the play is over" : "")")
        if isPlaying {
            partedMeanwhile = left
        } else {
            (link, parted) = (nil, left)
        }
    }

    /// Another server answers where the one asked on `on` did: the page that
    /// says so comes now, or once nothing plays. Nothing is forgotten, since
    /// it may be the network somebody is on, and pass.
    public func anotherAnswers(on: ServerLink) {
        guard link == on, partedMeanwhile == nil, !strangeMeanwhile else { return }
        log.note("session: another server answers where \(on) did; nothing was sent to it\(isPlaying ? "; it is said once the play is over" : "")")
        if isPlaying {
            strangeMeanwhile = true
        } else {
            (link, strange) = (nil, on)
        }
    }

    /// Somebody came back to the app: the server is asked again, where
    /// another had answered.
    public func lookAgain() {
        guard let back = strange else { return }
        log.note("session: \(back) is looked for again")
        (link, strange) = (back, nil)
    }

    public func playBegan() { isPlaying = true }

    public func playEnded() {
        isPlaying = false
        if let left = partedMeanwhile {
            (partedMeanwhile, strangeMeanwhile) = (nil, false)
            (link, parted) = (nil, left)
        } else if strangeMeanwhile {
            strangeMeanwhile = false
            (link, strange) = (nil, link)
        }
    }
}
