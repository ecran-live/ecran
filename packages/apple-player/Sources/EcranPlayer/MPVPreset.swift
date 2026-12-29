import Foundation

/// How mpv is set up. The app owns the bytes: mpv reads what is on this
/// Apple TV through the bridge, with a cache of a few seconds in RAM, and is
/// itself never on the network. Loaded paused: the start gate is the app's.
/// The option list is the rig's `bridge` preset, as measured there.
enum MPVPreset {
    /// The Apple TV's own decoder for the picture.
    static let hardwareDecoder = "videotoolbox"

    static var options: [(String, String)] {
        [
            ("vo", "gpu-next"),
            ("gpu-api", "vulkan"),
            ("gpu-context", "moltenvk"),
            ("hwdec", Self.hardwareDecoder),
            ("video-rotate", "no"),
            ("keep-open", "yes"),
            // Subtitles to be read from a sofa: heavier than mpv's own,
            // and inside the part of the picture every TV shows. Their
            // size and background are the viewer's (`MPVSubtitles`).
            ("sub-bold", "yes"),
            ("sub-outline-size", "2.4"),
            ("sub-shadow-offset", "1.2"),
            ("sub-margin-y", "40"),
            // mpv's own cache stays small and in RAM: the file on disk
            // is the buffer. It still runs the demuxer on its own
            // thread, so a blocked read never blocks the player core.
            ("cache", "yes"),
            ("cache-on-disk", "no"),
            ("demuxer-max-bytes", "32MiB"),
            ("demuxer-max-back-bytes", "16MiB"),
            ("demuxer-readahead-secs", "5"),
            ("cache-secs", "5"),
            // If that small cache ever runs dry (a read blocked on the
            // download), mpv pauses rather than starving the decoders.
            ("cache-pause", "yes"),
            ("cache-pause-initial", "no"),
            ("cache-pause-wait", "1"),
            // The gate: loaded paused, released by the app.
            ("pause", "yes"),
        ] + subtitlesInThePicture + noScripts + MPVLimits.options
    }

    /// A text subtitle set by the film's own picture, in its place and
    /// in its size, on a device whose surface fits the film to a view
    /// (`MPVSurface` on a Mac, `MPVSurfaceOnAnIPhone`).
    ///
    /// mpv draws there at the screen's size, and puts bars beside a film
    /// of another shape than the screen's. Left to itself it sets a text
    /// subtitle into the bar under the film, and counts its size from
    /// the whole of what it draws. The surface then shows the film and
    /// lets the bars fall outside the view, and such a subtitle falls
    /// with them: cut off at the window's foot, and larger against the
    /// film than the size that was chosen. Set by the picture, it is in
    /// the view wherever the film is, in a window and in full screen
    /// alike.
    ///
    /// On an Apple TV what mpv draws is the screen itself, bars and all:
    /// a subtitle in the bar is on the screen, and mpv's own way stands.
    static var subtitlesInThePicture: [(String, String)] {
        #if os(tvOS)
        []
        #else
        [
            ("sub-use-margins", "no"),
            ("sub-scale-with-window", "no"),
        ]
        #endif
    }

    /// mpv's own scripts, every one turned off. They are Lua's, which
    /// MPVKit builds into mpv on a Mac alone, and mpv starts eight of
    /// them by itself with every player (the ninth, its own bar, libmpv
    /// leaves off). The app uses none: it draws its own bar, reads the
    /// bytes itself, and takes no key through mpv.
    ///
    /// **And a Mac's app that is handed on cannot run them**: LuaJIT
    /// makes machine code as it runs, and the hardened runtime ends a
    /// program that runs code nobody signed. With them on, the first play
    /// ended the app there, and only there: a build for the Mac it is
    /// made on is not in that runtime. No exception is asked of the
    /// runtime for a thing the app has no use for.
    ///
    /// An mpv built without Lua does not know these options, so they are
    /// set where it has it.
    static var noScripts: [(String, String)] {
        #if os(macOS)
        [
            ("load-scripts", "no"),
            ("osc", "no"),
            ("ytdl", "no"),
            ("load-stats-overlay", "no"),
            ("load-console", "no"),
            ("load-auto-profiles", "no"),
            ("load-select", "no"),
            ("load-positioning", "no"),
            ("load-commands", "no"),
            ("load-context-menu", "no"),
        ]
        #else
        []
        #endif
    }
}
