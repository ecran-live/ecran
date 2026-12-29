import Foundation

/// What a title's file was found to be when it last played on this
/// device: how many pictures a second, and which release it was. Kept
/// so that the next play of it can ask the TV set for that rate at the
/// press of Play, before the file is opened: the set is
/// then dark while the file is being fetched anyway, and not in the
/// middle of the loading screen.
public struct RememberedPicture: Equatable, Sendable {
    /// One of the rates a set has a mode for (`DisplayRate.known`).
    public let framesPerSecond: Double
    /// The release it was played from, as its row names it.
    public let release: String?

    public init(framesPerSecond: Double, release: String?) {
        self.framesPerSecond = framesPerSecond
        self.release = release
    }
}

/// Where what is remembered of the titles' pictures is kept, by the
/// film's or the series' id. It is about files, not about who watches:
/// one for the device.
public protocol PictureMemory: Sendable {
    func picture(of titleID: String) -> RememberedPicture?
    func remember(_ picture: RememberedPicture, of titleID: String)
}

public extension DisplayRequest {
    /// What a set may be asked for at the press of Play, from what is
    /// remembered of the title: its rate where this play is of the same
    /// release (a film taken up again or watched again), or of another
    /// episode of the same series (a season is nearly always one rate
    /// throughout). Nil otherwise: another release of a film may be
    /// made at another rate, and a wrong guess would have the set
    /// switch twice. The file's own word still decides once it is read.
    init?(remembered: RememberedPicture?, for request: PlaybackRequest) {
        guard let remembered, let hertz = DisplayRate.of(remembered.framesPerSecond) else { return nil }
        let sameRelease = remembered.release != nil && remembered.release == request.row.release
        guard request.episode != nil || sameRelease else { return nil }
        self.init(hertz: hertz, range: .standard)
    }
}
