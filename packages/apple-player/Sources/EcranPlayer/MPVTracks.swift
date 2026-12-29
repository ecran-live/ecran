import Domain
import Libmpv

extension MPVCore {
    /// The loaded file's audio and subtitle tracks, from mpv's
    /// `track-list`, with which of them are on. Empty until a file is
    /// loaded. The picture's own track is not listed: nobody chooses it.
    func tracks() -> [MediaTrack] {
        tree("track-list") { list in
            list.items.compactMap { item -> MediaTrack? in
                let track = item.fields
                guard let id = track["id"]?.int, let kind = Self.kinds[track["type"]?.string ?? ""] else { return nil }
                return MediaTrack(kind: kind, id: Int(id), language: track["lang"]?.string, name: track["title"]?.string,
                                  codec: track["codec"]?.string, channels: track["demux-channel-count"]?.int.map(Int.init),
                                  isForced: track["forced"]?.flag ?? false,
                                  isForHardOfHearing: track["hearing-impaired"]?.flag ?? false,
                                  isOn: track["selected"]?.flag ?? false)
            }
        } ?? []
    }

    /// Plays this track of the kind, by mpv's number for it; nil: none
    /// (`aid`, `sid`).
    func select(_ kind: MediaTrack.Kind, track id: Int?) {
        set(kind == .audio ? "aid" : "sid", to: id.map(String.init) ?? "no")
    }

    private static let kinds = ["audio": MediaTrack.Kind.audio, "sub": .subtitles]
}
