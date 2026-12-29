/// What the player may open besides the file it is handed: nothing.
///
/// A file is played as the bytes somebody else chose, and its name
/// says nothing of what they are: a playlist can be saved under a
/// film's name. libmpv reads such a file as what it is and goes where
/// it points: it fetches an address the file names, which may be
/// another machine of the home's network, or, for a stream's
/// description, it opens the port the file names and waits on it. Two
/// settings stop both, and neither changes how a film is read:
///
/// - `access-references=no` is mpv's own switch for a file nobody
///   vouches for. Its readers of playlists, edit lists and cue sheets
///   refuse the file, and ffmpeg's readers may open nothing a file
///   names (an HLS list's segments and its key, a file joined from
///   others).
/// - ffmpeg's readers get a list of protocols that holds none which
///   reaches anything (`data` is bytes written out in the address
///   itself). One of them, the reader of a stream's description, opens
///   its sockets by itself and asks nothing but this list.
///
/// With them a film that is no film is a file the player does not
/// recognise, and the play ends as any unreadable file's does.
///
/// One file, with nothing of the app's in it: a tool that plays a
/// disguised file through this same file finds what is true of the
/// app.
enum MPVLimits {
    static let options: [(String, String)] = [
        ("access-references", "no"),
        ("demuxer-lavf-o", "protocol_whitelist=data"),
    ]
}
