import Foundation
import Libavformat
@preconcurrency import Playback

/// What FFmpeg reads a play's file through when it looks for the
/// picture at a place: the bytes of the `ByteStore` that
/// are on this Apple TV now, and nothing else.
///
/// It never waits for a byte and never asks the downloader for one
/// (`ByteStore.peek`): a place that is not here yet has no picture,
/// and looking for one must not pull the download away from where the
/// play is. A file with holes read as it lies on the disk would give
/// pictures of the wrong scene (seen on a Mac: a file
/// two thirds fetched answered with keyframes minutes away).
///
/// Every look has an allowance, in bytes and in time: a file without
/// an index would otherwise be read from its beginning to the place.
final class SceneInput {
    /// Why a read gave nothing.
    enum Stop {
        /// That part of the file is not on this Apple TV yet.
        case notHere
        /// The look took more bytes or longer than a picture is worth.
        case overAllowance
    }

    private(set) var context: UnsafeMutablePointer<AVIOContext>?
    private(set) var stopped: Stop?
    private let store: ByteStore
    private var offset: Int64 = 0
    private var bytesLeft = 0
    private var deadline: UInt64 = 0

    private static let bufferBytes = 64 * 1024

    init?(store: ByteStore) {
        self.store = store
        guard let buffer = av_malloc(Self.bufferBytes) else { return nil }
        context = avio_alloc_context(buffer.assumingMemoryBound(to: UInt8.self), Int32(Self.bufferBytes), 0,
                                     Unmanaged.passUnretained(self).toOpaque(), sceneRead, nil, sceneSeek)
        if context == nil {
            av_free(buffer)
            return nil
        }
    }

    deinit {
        // FFmpeg may have put another buffer in the first one's place.
        if let context { av_free(context.pointee.buffer) }
        avio_context_free(&context)
    }

    /// Whether every byte of that stretch of the file is here now.
    func has(_ stretch: Range<Int64>) -> Bool {
        let end = min(stretch.upperBound, store.knownSize ?? stretch.upperBound)
        return store.localEnd(from: stretch.lowerBound) >= end && end > stretch.lowerBound
    }

    /// What the look that begins now may read, and for how long.
    func allow(bytes: Int, seconds: Double) {
        stopped = nil
        bytesLeft = bytes
        deadline = DispatchTime.now().uptimeNanoseconds + UInt64(seconds * 1e9)
    }

    fileprivate func read(into buffer: UnsafeMutablePointer<UInt8>, count: Int) -> Int32 {
        guard stopped == nil else { return FFmpegCode.exit }
        guard bytesLeft > 0, DispatchTime.now().uptimeNanoseconds < deadline else {
            stopped = .overAllowance
            return FFmpegCode.exit
        }
        let n = store.peek(into: buffer, count: min(count, bytesLeft), at: offset)
        if n == 0 { return FFmpegCode.endOfFile }
        guard n > 0 else {
            stopped = .notHere
            return FFmpegCode.exit
        }
        offset += Int64(n)
        bytesLeft -= n
        return Int32(n)
    }

    fileprivate func seek(to target: Int64, whence: Int32) -> Int64 {
        let size = store.knownSize
        if whence & AVSEEK_SIZE != 0 { return size ?? Int64(FFmpegCode.notSupported) }
        let to: Int64
        switch whence & ~AVSEEK_FORCE {
        case SEEK_SET: to = target
        case SEEK_CUR: to = offset + target
        case SEEK_END:
            guard let size else { return Int64(FFmpegCode.notSupported) }
            to = size + target
        default: return Int64(FFmpegCode.invalid)
        }
        guard to >= 0 else { return Int64(FFmpegCode.invalid) }
        offset = to
        return to
    }
}

/// FFmpeg's error numbers, which its headers give as macros Swift does
/// not read.
enum FFmpegCode {
    /// `AVERROR_EOF`
    static let endOfFile: Int32 = -0x2046_4F45
    /// `AVERROR_EXIT`: "immediate exit was requested".
    static let exit: Int32 = -0x5449_5845
    /// `AVERROR(EAGAIN)`
    static let again: Int32 = -EAGAIN
    static let notSupported: Int32 = -ENOSYS
    static let invalid: Int32 = -EINVAL
}

private let sceneRead: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<UInt8>?, Int32) -> Int32 = { opaque, buffer, count in
    guard let opaque, let buffer, count > 0 else { return FFmpegCode.invalid }
    return Unmanaged<SceneInput>.fromOpaque(opaque).takeUnretainedValue().read(into: buffer, count: Int(count))
}

private let sceneSeek: @convention(c) (UnsafeMutableRawPointer?, Int64, Int32) -> Int64 = { opaque, offset, whence in
    guard let opaque else { return Int64(FFmpegCode.invalid) }
    return Unmanaged<SceneInput>.fromOpaque(opaque).takeUnretainedValue().seek(to: offset, whence: whence)
}
