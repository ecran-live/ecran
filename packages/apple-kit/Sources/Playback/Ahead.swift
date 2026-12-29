import Foundation

/// "Ahead" in seconds on the bridge (past mpv's playback position,
/// not past its reads). mpv's own cache is a few seconds, so the number has
/// to come from the bytes on disk:
///
/// - mpv's demuxer has read the file up to byte `readerPos`, which is the
///   timestamp `demuxEnd` (`cache-end` in `demuxer-cache-state`). That part
///   is exact: `demuxEnd − position` seconds are already inside mpv.
/// - Past it, `contiguousEnd − readerPos` bytes are local. They are turned
///   into seconds with the average bitrate of **the rest of the file**
///   (`size − readerPos` bytes over `duration − demuxEnd` seconds), which
///   corrects itself as the play goes on and is exact once the whole file
///   is local.
/// - Before the demuxer reports anything, or while it reads somewhere else
///   (the index at the tail), the whole-file average is used instead, from
///   the byte the playback position maps to.
public enum Ahead {
    public static func seconds(position: Double, duration: Double, demuxEnd: Double?, size: Int64,
                        readerPos: Int64, complete: Bool, localEnd: (Int64) -> Int64) -> Double? {
        guard duration > 0, size > 0 else { return nil }
        if complete { return max(0, duration - position) }
        if let demuxEnd, demuxEnd >= position, demuxEnd <= duration,
           abs(Double(readerPos) / Double(size) - demuxEnd / duration) <= 0.25 {
            let restBytes = Double(size - readerPos)
            let restSeconds = duration - demuxEnd
            let localPast = Double(max(0, localEnd(readerPos) - readerPos))
            let beyond = restBytes > 0 && restSeconds > 0 ? localPast * restSeconds / restBytes : 0
            return (demuxEnd - position) + beyond
        }
        let playByte = Int64(max(0, min(1, position / duration)) * Double(size))
        return Double(max(0, localEnd(playByte) - playByte)) * duration / Double(size)
    }

    /// How many seconds of the film arrive in a second of the clock, at
    /// the file's average bitrate: what the link delivers over what the
    /// film plays. Nil where the file's size or duration is not known.
    public static func arriving(bytesPerSecond: Double, size: Int64?, duration: Double) -> Double? {
        guard let size, size > 0, duration > 0 else { return nil }
        return max(0, bytesPerSecond) * duration / Double(size)
    }
}
