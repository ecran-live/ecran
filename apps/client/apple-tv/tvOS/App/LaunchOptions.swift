import Domain
import Foundation
import Presentation

/// Launch arguments that drive the app without a remote, for a run from
/// a Mac (`devicectl … launch`, `simctl launch`):
///
///     -autoSearch friends                                    typed into the search
///     -autoOpen series/tt0108778                             a title's page
///     -autoOpen series/tt0108778:10:1                        an episode's versions
///     -autoOpen movie/tt0083658                              a film's page
///     -autoOpen list                                         the page of all of "My List"
///     -autoOpen subtitles                                    the page of the subtitles' look
///     -autoTab profiles                                      opens on that tab: search, home, series, films, anime, settings, profiles
///     -autoPlay 1                                            plays that film or episode, as its Play button would
///     -fromStart 1                                           that play, or -playURL's, begins at the beginning whatever was kept of an earlier one
///     -playURL http://<laptop>:8766/episode.mkv              plays a file by its address (`packages/apple-kit/Tests/Tools/badlink.py`)
///     -autoPress 30:pause,36:pause,45:seek60,90:close        the remote, pressed in the player at those seconds
///     -autoPress 20:tracks,25:sub3,40:sub0,50:audio2         the same: the panel, a subtitle track (0: off), a sound track
///     -autoPress 30:large,35:small,40:box1,45:box0           the same: the subtitles' size, a dark background on and off
///     -autoPress 30:skip                                     the same: the centre (also `ok`), which goes past the file's intro while
///                                                            it plays, starts the next episode while it is offered or at the end,
///                                                            brings the bar up where nothing is offered, and in the bar presses
///                                                            what has the focus
///     -autoPress 30:down,31:right,32:ok                      the same: the arrows, which bring the bar up and move in it
///     -storageBudgetGB 1                                     pretends a file may take this much: a larger one is kept a part at a time
///     -pretendTVSwitch 3.1                                   pretends a TV set that takes this many seconds to switch to a file's
///                                                            rate (a simulator has none): the play holds its file as it would
///     -traktClientID <id>                                    the app this run is to Trakt, instead of the build's own
///     -pretendSharing 1                                      the sign-in page with a code nobody can enter, no service behind it
///     -stillWatchingAfter 1:0                                pretends a sitting is long after this many episodes and
///                                                            minutes with no press (3:90 otherwise); with
///                                                            `-askIfStillWatching 1`, the setting on for this run
///     -profile Ana                                           who is watching, by name
///     -addProfile Ana                                        adds a profile of that name, as its page would
///     -connectionDetails 0                                   for this run, the connection's panel as the settings' switch
///                                                            would have it (1: shown), whatever is kept
///     -searchKeyboard system                                 for this run, the search's keyboard as the settings would
///                                                            have it (qwerty: the app's own keys; system: the Apple
///                                                            TV's), whatever is kept
///
/// They are read from the argument domain of `UserDefaults`, which is
/// never written to disk.
/// A press of the remote in the player, and when.
struct TimedPress {
    enum Press {
        case playPause
        /// The centre: what the corner of the screen offers (past the
        /// intro, or the next episode from the credits); else the bar,
        /// and in the bar what has the focus.
        case select
        /// An arrow: 10 s back or forward, the bar, a move in the bar.
        case move(PlayerScreen.Move)
        /// Left or right held down for so long, then let go.
        case hold(PlayerScreen.Move, Double)
        /// A jump by so much, which the remote has no press for.
        case seek(Double)
        case menu
        /// The panel of the sound and the subtitles, as the bar's
        /// "Subtitles" opens it.
        case tracks
        /// A subtitle track chosen on the panel, by its number; nil: off.
        case subtitles(Int?)
        case audio(Int)
        /// How the subtitles are drawn, chosen on the panel.
        case look(SubtitleLook)
        /// The same from a script, which names one thing at a time.
        case size(SubtitleLook.Size)
        case background(Bool)
    }

    let after: Double
    let press: Press
}

struct LaunchOptions {
    var search: String?
    var open: [Route] = []
    /// Which offered row to play once a page's rows are there, from 1.
    var autoPlay: Int?
    /// The remote in the player, pressed without a remote.
    var presses: [TimedPress] = []
    /// An experiment: the storage budget in GB, instead of the real one.
    var storageBudgetGB: Double?
    /// An experiment: a TV set that takes this many seconds to switch, instead of the real one.
    var pretendedTVSwitch: Double?
    /// An experiment: when a sitting is long, instead of the rule.
    var stillWatchingRule: Sitting.Rule?
    /// The id of the app this run is to Trakt, instead of the build's own.
    var traktClientID: String?
    /// An experiment: the sign-in page with a code nobody can enter, and no service behind it.
    var pretendsSharing = false
    /// Who is watching, by name; without it, whoever watched last.
    var profile: String?
    /// A profile to add at the start, by name.
    var addProfile: String?
    /// The tab to open on, by name; without it the home page, or the
    /// search when something is to be typed into it.
    var tab: String?

    var section: MainView.Section {
        switch tab?.lowercased() {
        case "search": return .search
        case "home": return .home
        case "series": return .series
        case "films": return .films
        case "anime": return .anime
        case "settings": return .settings
        case "profiles": return .profiles
        default: return search != nil ? .search : .home
        }
    }

    static func fromLaunchArguments(_ defaults: UserDefaults = .standard) -> LaunchOptions {
        let autoPlay = defaults.object(forKey: "autoPlay") == nil ? nil : defaults.integer(forKey: "autoPlay")
        let fromStart = defaults.bool(forKey: "fromStart")
        return LaunchOptions(search: defaults.string(forKey: "autoSearch"),
                      open: defaults.string(forKey: "playURL").map { routes(playing: $0, fromStart: fromStart) }
                          ?? defaults.string(forKey: "autoOpen").map {
                              routes(opening: $0, playing: autoPlay != nil, fromStart: fromStart)
                          } ?? [],
                      autoPlay: autoPlay,
                      presses: defaults.string(forKey: "autoPress").map(presses(scripted:)) ?? [],
                      storageBudgetGB: defaults.object(forKey: "storageBudgetGB") == nil ? nil : defaults.double(forKey: "storageBudgetGB"),
                      pretendedTVSwitch: defaults.object(forKey: "pretendTVSwitch") == nil ? nil : defaults.double(forKey: "pretendTVSwitch"),
                      stillWatchingRule: defaults.string(forKey: "stillWatchingAfter").flatMap(rule(written:)),
                      traktClientID: defaults.string(forKey: "traktClientID"),
                      pretendsSharing: defaults.bool(forKey: "pretendSharing"),
                      profile: defaults.string(forKey: "profile"),
                      addProfile: defaults.string(forKey: "addProfile"),
                      tab: defaults.string(forKey: "autoTab"))
    }

    /// `episodes:minutes`, as `-stillWatchingAfter` writes it.
    static func rule(written text: String) -> Sitting.Rule? {
        let parts = text.split(separator: ":")
        guard parts.count == 2, let episodes = Int(parts[0]), let minutes = Double(parts[1]) else { return nil }
        return Sitting.Rule(episodes: episodes, seconds: minutes * 60)
    }

    /// `seconds:press` pairs separated by commas, timed from the player's
    /// appearing: `pause` (toggles), `seek<±seconds>`, `close` (Menu),
    /// `tracks` (the panel), `sub<number>` (0: off), `audio<number>`,
    /// `small`, `medium`, `large` (the subtitles' size), `box1`, `box0`
    /// (a dark background behind them), `skip` or `ok` (the centre),
    /// `left`, `right`, `up`, `down` (the arrows).
    static func presses(scripted text: String) -> [TimedPress] {
        text.split(separator: ",").compactMap { step in
            let parts = step.split(separator: ":", maxSplits: 1)
            guard parts.count == 2, let after = Double(parts[0]) else { return nil }
            switch parts[1] {
            case "pause": return TimedPress(after: after, press: .playPause)
            case "close": return TimedPress(after: after, press: .menu)
            case "skip", "ok": return TimedPress(after: after, press: .select)
            case "left": return TimedPress(after: after, press: .move(.left))
            case "right": return TimedPress(after: after, press: .move(.right))
            case "up": return TimedPress(after: after, press: .move(.up))
            case "down": return TimedPress(after: after, press: .move(.down))
            case "tracks": return TimedPress(after: after, press: .tracks)
            case "small", "medium", "large":
                return SubtitleLook.Size(rawValue: String(parts[1])).map { TimedPress(after: after, press: .size($0)) }
            case "box0", "box1": return TimedPress(after: after, press: .background(parts[1] == "box1"))
            case let word where word.hasPrefix("sub"):
                return Int(word.dropFirst(3)).map { TimedPress(after: after, press: .subtitles($0 == 0 ? nil : $0)) }
            case let word where word.hasPrefix("audio"):
                return Int(word.dropFirst(5)).map { TimedPress(after: after, press: .audio($0)) }
            case let word where word.hasPrefix("holdleft"):
                return Double(word.dropFirst(8)).map { TimedPress(after: after, press: .hold(.left, $0)) }
            case let word where word.hasPrefix("holdright"):
                return Double(word.dropFirst(9)).map { TimedPress(after: after, press: .hold(.right, $0)) }
            case let word where word.hasPrefix("seek"):
                return Double(word.dropFirst(4)).map { TimedPress(after: after, press: .seek($0)) }
            default: return nil
            }
        }
        .sorted { $0.after < $1.after }
    }

    /// A file by its address, as a row nobody listed: for a run against
    /// the imitation bad link (`badlink.py`), without the server.
    static func routes(playing text: String, fromStart: Bool = false) -> [Route] {
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              url.host != nil else { return [] }
        let name = url.lastPathComponent
        let row = StreamRow(id: 0, delivery: .other, source: "A file by its address", release: name, url: url)
        let title = Title(id: "address:\(name)", kind: .film, name: name)
        return [.play(PlayIntent(playable: .film(titleID: title.id), title: title, row: row, fromStart: fromStart))]
    }

    /// `<series|movie>/<imdb id>[:<season>:<episode>]`, `list` or
    /// `subtitles` as the pages to stack up; empty for anything else.
    static func routes(opening text: String, playing: Bool = false, fromStart: Bool = false) -> [Route] {
        if text == "list" { return [.myList] }
        if text == "watched" { return [.watched] }
        if text == "subtitles" { return [.subtitles] }
        let halves = text.split(separator: "/", maxSplits: 1).map(String.init)
        guard halves.count == 2 else { return [] }
        let parts = halves[1].split(separator: ":").map(String.init)
        guard let id = parts.first, Title.isServable(id: id) else { return [] }
        switch (halves[0], parts.count) {
        case ("movie", 1):
            let film = Title(id: id, kind: .film, name: "")
            return playing ? [.title(film), .play(PlayIntent(title: film, fromStart: fromStart))] : [.title(film)]
        case ("series", 1):
            return [.title(Title(id: id, kind: .series, name: ""))]
        case ("series", 3):
            guard let season = Int(parts[1]), let number = Int(parts[2]) else { return [] }
            let series = Title(id: id, kind: .series, name: "")
            let episode = Episode(seriesID: id, season: season, number: number)
            return [.title(series), playing ? .play(PlayIntent(title: series, episode: episode, fromStart: fromStart))
                : .versions(title: series, episode: episode)]
        default:
            return []
        }
    }
}
