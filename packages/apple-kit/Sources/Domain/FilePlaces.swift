import Foundation

/// Where a file was read when it last played on this device: where its
/// index is, and which byte the place it was left at is near. Kept so
/// that the next play of the file can have exactly those fetched before
/// the file is opened: a play taken up in the middle
/// otherwise learns of each only when it reads there, one request after
/// another, and the seconds in which the TV set switches go
/// to the file's first megabytes, which such a play does not read.
///
/// It is a guess about the next reads, never a rule for them: what the
/// player then reads decides, and a guess that is off costs a few
/// megabytes fetched for nothing.
public struct FilePlaces: Equatable, Sendable {
    /// A moment of the film, and a byte of the file that goes with it.
    public struct Place: Equatable, Sendable {
        public var seconds: Double
        public var byte: Int64

        public init(seconds: Double, byte: Int64) {
            self.seconds = seconds
            self.byte = byte
        }
    }

    /// The file's size: a file of another size is another file.
    public var size: Int64
    /// Where the opening went for the file's index, past its head; nil:
    /// nowhere (an index at the head).
    public var index: Int64?
    /// The moment the play was at when it was last heard from, and the
    /// byte a play taken up at that moment is fetched from: where the
    /// player was reading `lead` seconds of film before it.
    public var left: Place?
    /// How long the film is, in seconds.
    public var duration: Double?

    public init(size: Int64, index: Int64? = nil, left: Place? = nil, duration: Double? = nil) {
        self.size = size
        self.index = index
        self.left = left
        self.duration = duration
    }

    /// How much of the film before the moment a play is taken up from
    /// is fetched with it. The player reads back from that moment for
    /// the subtitles on the screen then (9 to 14 s of film, as
    /// measured), and where it reads runs ahead of what it has
    /// taken in (by some 13 MB, seen once): 20 s before the moment is
    /// a few megabytes before what such a play first reads. A guess
    /// that begins too early costs the megabytes between; one that
    /// begins too late costs one more request for them.
    public static let lead: Double = 20
    /// A place left further than this from where the play begins says
    /// nothing of where that is in the file: a film's bytes are not
    /// spread evenly over its minutes.
    public static let near: Double = 300

    /// What a play of the file reads first after its head, in the order
    /// it reads it: the index, then (a play taken up near where the
    /// last one was left) the bytes of that moment, moved by the film's
    /// average rate where the play begins a little before or after it.
    /// Each is where a stretch begins.
    public func first(startingAt seconds: Double?) -> [Int64] {
        var places: [Int64] = []
        if let index, index > 0, index < size { places.append(index) }
        if let seconds, seconds > 0, let left, let duration, duration > 0, abs(left.seconds - seconds) <= Self.near {
            let rate = Double(size) / duration
            let byte = Int64(max(0, Double(left.byte) - (left.seconds - seconds) * rate))
            if byte > 0, byte < (index ?? size) { places.append(byte) }
        }
        return places
    }

    /// An opening waited for this byte, before its first picture. The
    /// first such byte in the file's last twentieth is where its index
    /// begins, and the answer says whether this was it: a player reads
    /// the index before it goes to the place a play is taken up from,
    /// waits again further on in the index while that arrives, and a
    /// file made for streaming has its index at the head and goes
    /// nowhere. Whoever calls it asks once a play (`true` ends it).
    @discardableResult
    public mutating func openingWanted(_ byte: Int64) -> Bool {
        guard byte >= size - size / 20, size > byte else { return false }
        index = byte
        return true
    }

    /// The play is at `position` in a film of `duration` seconds, and
    /// `trail` says where the player has been reading: what a play
    /// taken up at this moment would be fetched from is kept.
    public mutating func playing(at position: Double, trail: ReadingTrail, duration: Double) {
        guard duration > 0, size > 0, position >= 0, position <= duration,
              let byte = trail.byte(before: position, size: size, duration: duration) else { return }
        left = Place(seconds: position, byte: byte)
        self.duration = duration
    }
}

/// Where the player has been reading in the last minute of film: the
/// moments its reading had reached (the end of what it has taken in),
/// each with the byte it had read up to. From it comes the byte a play
/// taken up at some moment is fetched from (`FilePlaces.lead` seconds
/// of film before that moment). Kept while a play runs, not after it.
public struct ReadingTrail: Sendable {
    private var samples: [FilePlaces.Place] = []

    /// How much of the film it holds.
    static let span: Double = 60

    public init() {}

    /// The player has read the file up to `byte`, which is `seconds`
    /// into the film. A jump (back, or far ahead) begins the trail
    /// anew: what was read before it says nothing of where the film's
    /// bytes are after it.
    public mutating func reading(seconds: Double, byte: Int64) {
        if let last = samples.last {
            if seconds < last.seconds || seconds - last.seconds > Self.span || byte < last.byte { samples = [] }
            else if seconds == last.seconds { return }
        }
        samples.append(FilePlaces.Place(seconds: seconds, byte: byte))
        if let newest = samples.last {
            samples.removeAll { newest.seconds - $0.seconds > Self.span }
        }
    }

    /// Where the player was reading `FilePlaces.lead` seconds of film
    /// before `position`: the newest byte it had read up to by then.
    /// Where the trail does not go back that far (the play began or
    /// jumped less than half a minute ago: the player takes in some
    /// twenty seconds of film before it plays any), that far before
    /// its oldest moment, at the rate the trail itself shows once it
    /// is five seconds long, and at the film's average before that (a
    /// film's bytes are not spread evenly: carried back at the average
    /// through a heavy stretch, a guess began 24 MB too late). Nil
    /// with nothing on the trail, and while it reads somewhere else
    /// than it plays (the index at the file's end).
    public func byte(before position: Double, size: Int64, duration: Double) -> Int64? {
        guard duration > 0, size > 0, let oldest = samples.first, let newest = samples.last,
              abs(Double(newest.byte) / Double(size) - position / duration) <= 0.25 else { return nil }
        let moment = position - FilePlaces.lead
        if let reached = samples.last(where: { $0.seconds <= moment }) { return reached.byte }
        var rate = Double(size) / duration
        if newest.seconds - oldest.seconds >= 5 {
            rate = Double(newest.byte - oldest.byte) / (newest.seconds - oldest.seconds)
        }
        return Int64(max(0, Double(oldest.byte) - (oldest.seconds - moment) * rate))
    }
}

/// Where what is remembered of the files' places is kept, by the file
/// (`FileKey.name`). It is about files, not about who watches: one for
/// the device.
public protocol PlaceMemory: Sendable {
    func places(of file: String) -> FilePlaces?
    func remember(_ places: FilePlaces, of file: String)
}

public extension FileKey {
    /// The file's name among what the device remembers of files: what
    /// it plays and from which release, whatever its address is today
    /// and however the server delivers it.
    var name: String {
        let what: String
        switch playable {
        case .film(let titleID): what = titleID
        case .episode(let seriesID, let season, let number): what = "\(seriesID):\(season):\(number)"
        }
        return [what, release, fileName].compactMap { $0 }.joined(separator: " | ")
    }
}
