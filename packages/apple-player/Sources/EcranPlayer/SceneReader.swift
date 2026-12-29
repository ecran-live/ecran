import Domain
import Foundation
import Libavcodec
import Libavformat
import Libavutil
import Libswscale
@preconcurrency import Playback

/// A play's file, open a second time beside the player, for one thing:
/// the keyframe at or just before a place, made small.
///
/// FFmpeg's own libraries, which the player already brings: the file's
/// index finds the keyframe, one frame is decoded by software on one
/// thread (about 14 ms for a 1080p H.264 file on a Mac;
/// the hardware decoder is the player's and is left to it),
/// and it is scaled to the width asked. A keyframe is a whole picture
/// by itself: nothing before or after it is read. This is how the
/// players that make such pictures themselves do it (IINA, KSPlayer,
/// Infuse: "uses key frames from the video").
///
/// Not thread-safe: its owner (`FileScenes`) calls it from one queue.
final class SceneReader {
    enum Failure: Error {
        /// The place is not on this Apple TV yet, by the file's index:
        /// nothing was read, and the reader is as it was.
        case notHere
        /// A read ran into a part of the file that is not here yet
        /// (the file's head, its index, a keyframe the index had no
        /// word of): the reader is not to be used again.
        case gap
        /// The file cannot be read this way; why, for the log.
        case unreadable(String)
    }

    /// "h264, 1920 × 804", for the log.
    let words: String

    private let input: SceneInput
    private var format: UnsafeMutablePointer<AVFormatContext>?
    private var codec: UnsafeMutablePointer<AVCodecContext>?
    private var packet: UnsafeMutablePointer<AVPacket>?
    private var frame: UnsafeMutablePointer<AVFrame>?
    private var scaler: UnsafeMutablePointer<SwsContext>?
    private let stream: Int32
    /// Seconds for one tick of the stream's clock, and the tick the
    /// file begins at.
    private let tick: Double
    private let start: Int64

    /// Opening reads the file's head, with whatever is attached to it
    /// (an anime's fonts are tens of megabytes).
    private static let openAllowance = (bytes: 96 * 1024 * 1024, seconds: 2.0)
    /// A picture reads the index once and then one keyframe: a film
    /// from a disc has them of half a megabyte.
    private static let pictureAllowance = (bytes: 8 * 1024 * 1024, seconds: 0.3)
    /// How many of the stream's packets a look goes through for its keyframe.
    private static let packetsAtMost = 300

    static func open(_ store: ByteStore) -> Result<SceneReader, Failure> {
        guard let input = SceneInput(store: store) else { return .failure(.unreadable("no memory for the reader")) }
        input.allow(bytes: openAllowance.bytes, seconds: openAllowance.seconds)
        var format = avformat_alloc_context()
        guard format != nil else { return .failure(.unreadable("no memory for the reader")) }
        format?.pointee.pb = input.context
        format?.pointee.flags |= AVFMT_FLAG_CUSTOM_IO
        // On a failure FFmpeg has freed what it was given.
        let opened = avformat_open_input(&format, nil, nil, nil)
        guard opened == 0, let format else {
            return .failure(why(input, else: "the file was not opened (\(opened))"))
        }
        var owned: UnsafeMutablePointer<AVFormatContext>? = format
        // The picture's stream, not a cover attached as one.
        var found: (index: Int32, stream: UnsafeMutablePointer<AVStream>)?
        for index in 0..<Int(format.pointee.nb_streams) {
            guard let stream = format.pointee.streams[index] else { continue }
            if found == nil, stream.pointee.codecpar.pointee.codec_type == AVMEDIA_TYPE_VIDEO,
               stream.pointee.disposition & AV_DISPOSITION_ATTACHED_PIC == 0 {
                found = (Int32(index), stream)
            } else {
                stream.pointee.discard = AVDISCARD_ALL
            }
        }
        guard let found, let parameters = found.stream.pointee.codecpar, parameters.pointee.width > 0, parameters.pointee.height > 0 else {
            avformat_close_input(&owned)
            return .failure(.unreadable("the file's head names no picture"))
        }
        guard let decoder = avcodec_find_decoder(parameters.pointee.codec_id), let codec = avcodec_alloc_context3(decoder) else {
            avformat_close_input(&owned)
            return .failure(.unreadable("no decoder for the file's picture"))
        }
        avcodec_parameters_to_context(codec, parameters)
        // One keyframe at a time, as cheaply as it can be had: one
        // thread, nothing but keyframes, no smoothing of the blocks'
        // edges (not seen at this size), no frame held back.
        codec.pointee.thread_count = 1
        codec.pointee.skip_frame = AVDISCARD_NONKEY
        codec.pointee.skip_loop_filter = AVDISCARD_ALL
        codec.pointee.flags |= AV_CODEC_FLAG_LOW_DELAY
        guard avcodec_open2(codec, decoder, nil) == 0 else {
            var gone: UnsafeMutablePointer<AVCodecContext>? = codec
            avcodec_free_context(&gone)
            avformat_close_input(&owned)
            return .failure(.unreadable("the decoder for the file's picture did not open"))
        }
        let base = found.stream.pointee.time_base
        let begins = found.stream.pointee.start_time
        let name = String(cString: avcodec_get_name(parameters.pointee.codec_id))
        return .success(SceneReader(input: input, format: format, codec: codec, stream: found.index,
                                    tick: base.den > 0 ? Double(base.num) / Double(base.den) : 0.001,
                                    start: begins == Int64.min ? 0 : begins,
                                    words: "\(name), \(parameters.pointee.width) × \(parameters.pointee.height)"))
    }

    private init(input: SceneInput, format: UnsafeMutablePointer<AVFormatContext>, codec: UnsafeMutablePointer<AVCodecContext>,
                 stream: Int32, tick: Double, start: Int64, words: String) {
        self.input = input
        self.format = format
        self.codec = codec
        self.stream = stream
        self.tick = tick
        self.start = start
        self.words = words
        packet = av_packet_alloc()
        frame = av_frame_alloc()
    }

    deinit {
        sws_freeContext(scaler)
        av_frame_free(&frame)
        av_packet_free(&packet)
        avcodec_free_context(&codec)
        avformat_close_input(&format)
    }

    /// The keyframe at or just before `seconds`, `width` pixels wide
    /// (no wider than the file's own picture). After a failure other
    /// than `notHere` the reader is not to be used again: what FFmpeg
    /// makes of a file after a read that failed is not worth trusting,
    /// and opening anew costs a few milliseconds.
    func picture(near seconds: Double, width: Int) -> Result<ScenePicture, Failure> {
        guard let format, let codec, let packet, let frame else { return .failure(.unreadable("no memory for the reader")) }
        input.allow(bytes: Self.pictureAllowance.bytes, seconds: Self.pictureAllowance.seconds)
        let stamp = start + Int64((max(0, seconds) / tick).rounded())
        // The index says where the keyframe lies: a place that is not
        // here is known without a read (one that fails is a line of
        // FFmpeg's in the player's log, ten a second in a hold: seen on
        // an Apple TV).
        if let lies = keyframe(before: stamp, in: format), !input.has(lies) { return .failure(.notHere) }
        guard av_seek_frame(format, stream, stamp, AVSEEK_FLAG_BACKWARD) >= 0 else {
            return .failure(Self.why(input, else: "the file has no index to find a place by"))
        }
        avcodec_flush_buffers(codec)
        var packets = 0
        while packets < Self.packetsAtMost {
            guard av_read_frame(format, packet) >= 0 else {
                return .failure(Self.why(input, else: "the file ended before a keyframe"))
            }
            defer { av_packet_unref(packet) }
            guard packet.pointee.stream_index == stream else { continue }
            packets += 1
            guard packet.pointee.flags & AV_PKT_FLAG_KEY != 0 else { continue }
            // The keyframe, and then "no more": the decoder gives the
            // one frame now instead of waiting for those after it.
            guard avcodec_send_packet(codec, packet) >= 0 else {
                avcodec_flush_buffers(codec)
                continue
            }
            avcodec_send_packet(codec, nil)
            let received = avcodec_receive_frame(codec, frame)
            avcodec_flush_buffers(codec)
            guard received == 0 else { continue }
            defer { av_frame_unref(frame) }
            let ticks = frame.pointee.best_effort_timestamp == Int64.min ? packet.pointee.pts : frame.pointee.best_effort_timestamp
            guard let picture = scaled(frame, to: width, at: Double(ticks - start) * tick) else {
                return .failure(.unreadable("the picture could not be made small"))
            }
            return .success(picture)
        }
        return .failure(.unreadable("no keyframe within \(Self.packetsAtMost) frames of the place"))
    }

    /// Where in the file the keyframe at or before `stamp` lies, by
    /// the file's index: from its place to the next one the index
    /// knows further on (in a Matroska file its cluster; in an MP4
    /// the frame itself), and no more than a look may read. Nil while
    /// the index is not read (a Matroska file's is read at the first
    /// look) or knows no such place.
    private func keyframe(before stamp: Int64, in format: UnsafeMutablePointer<AVFormatContext>) -> Range<Int64>? {
        guard let stream = format.pointee.streams[Int(stream)] else { return nil }
        let count = avformat_index_get_entries_count(stream)
        guard count > 0 else { return nil }
        let found = av_index_search_timestamp(stream, stamp, AVSEEK_FLAG_BACKWARD)
        guard found >= 0, let entry = avformat_index_get_entry(stream, found) else { return nil }
        let from = entry.pointee.pos
        guard from >= 0 else { return nil }
        var to = from + Int64(Self.pictureAllowance.bytes)
        var next = found + 1
        while next < count, let other = avformat_index_get_entry(stream, next) {
            if other.pointee.pos > from {
                to = min(to, other.pointee.pos)
                break
            }
            next += 1
        }
        return from..<to
    }

    private func scaled(_ frame: UnsafeMutablePointer<AVFrame>, to width: Int, at seconds: Double) -> ScenePicture? {
        let from = (width: frame.pointee.width, height: frame.pointee.height)
        guard from.width > 0, from.height > 0 else { return nil }
        let wide = Int32(min(width, Int(from.width))) / 2 * 2
        let high = max(2, from.height * wide / from.width / 2 * 2)
        scaler = sws_getCachedContext(scaler, from.width, from.height, AVPixelFormat(frame.pointee.format),
                                      wide, high, AV_PIX_FMT_BGRA, Int32(SWS_FAST_BILINEAR.rawValue), nil, nil, nil)
        guard let scaler else { return nil }
        let planes = withUnsafePointer(to: &frame.pointee.data) {
            $0.withMemoryRebound(to: UnsafePointer<UInt8>?.self, capacity: 8) { Array(UnsafeBufferPointer(start: $0, count: 8)) }
        }
        let strides = withUnsafePointer(to: &frame.pointee.linesize) {
            $0.withMemoryRebound(to: Int32.self, capacity: 8) { Array(UnsafeBufferPointer(start: $0, count: 8)) }
        }
        var pixels = Data(count: Int(wide) * Int(high) * 4)
        let rows = pixels.withUnsafeMutableBytes { (raw: UnsafeMutableRawBufferPointer) -> Int32 in
            var into: [UnsafeMutablePointer<UInt8>?] = [raw.baseAddress?.assumingMemoryBound(to: UInt8.self), nil, nil, nil]
            var intoStrides: [Int32] = [wide * 4, 0, 0, 0]
            return sws_scale(scaler, planes, strides, 0, from.height, &into, &intoStrides)
        }
        guard rows > 0 else { return nil }
        return ScenePicture(at: seconds, width: Int(wide), height: Int(high), pixels: pixels)
    }

    /// A read that the input stopped says why; anything else is the file's.
    private static func why(_ input: SceneInput, else words: String) -> Failure {
        switch input.stopped {
        case .notHere: return .gap
        case .overAllowance: return .unreadable("finding the place took more reading than a picture is worth (no index in the file?)")
        case nil: return .unreadable(words)
        }
    }
}
