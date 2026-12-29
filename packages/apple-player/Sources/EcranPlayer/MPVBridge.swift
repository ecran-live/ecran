import Foundation
import Libmpv
import Playback

/// The bridge: libmpv's stream callbacks under a custom
/// protocol, so that playback reads only local bytes. mpv opens
/// `ecranbridge://current`; its reads are served from the `ByteStore`, and
/// block (cancellably) for bytes the downloader has not delivered yet.
///
/// One file, with nothing of the app's in it: a tool that measures a
/// play compiles this same file, and reads the store through the same
/// callbacks.
///
/// Written against `mpv/stream_cb.h` as shipped in MPVKit's Libmpv:
/// - `read_fn` has `read(2)` semantics in blocking mode; a short read is
///   fine, 0 is the end of the file, -1 an error;
/// - `seek_fn` is called with offset 0 right after open, to test
///   seekability; it returns the resulting offset;
/// - `cancel_fn` comes from another thread, must not block, and interrupts
///   the current and every future read;
/// - `close_fn` releases the cookie; mpv calls nothing after it;
/// - the callbacks must not call libmpv.
enum Bridge {
    static let scheme = "ecranbridge"
    static let uri = "\(scheme)://current"

    /// One open of the stream by mpv. The offset belongs to mpv's stream
    /// thread; `cancelled` is guarded by the store's lock.
    private final class Stream {
        let store: ByteStore
        var offset: Int64 = 0
        var cancelled = false
        init(store: ByteStore) { self.store = store }
    }

    /// Registers the protocol on `mpv`. The store must outlive the mpv
    /// core: nothing is called once `mpv_terminate_destroy` has returned.
    static func register(on mpv: OpaquePointer, store: ByteStore) -> CInt {
        mpv_stream_cb_add_ro(mpv, scheme, Unmanaged.passUnretained(store).toOpaque()) { userData, _, info in
            guard let userData, let info else { return CInt(MPV_ERROR_LOADING_FAILED.rawValue) }
            let store = Unmanaged<ByteStore>.fromOpaque(userData).takeUnretainedValue()
            guard store.reading().size != nil else { return CInt(MPV_ERROR_LOADING_FAILED.rawValue) }
            info.pointee.cookie = Unmanaged.passRetained(Stream(store: store)).toOpaque()
            info.pointee.read_fn = { cookie, buffer, count in
                guard let cookie, let buffer else { return -1 }
                let stream = Unmanaged<Stream>.fromOpaque(cookie).takeUnretainedValue()
                let n = stream.store.read(into: UnsafeMutableRawPointer(buffer), count: Int(min(count, UInt64(Int32.max))),
                                          at: stream.offset) { stream.cancelled }
                if n > 0 { stream.offset += Int64(n) }
                return Int64(n)
            }
            info.pointee.seek_fn = { cookie, offset in
                guard let cookie else { return Int64(MPV_ERROR_GENERIC.rawValue) }
                let stream = Unmanaged<Stream>.fromOpaque(cookie).takeUnretainedValue()
                guard offset >= 0, let size = stream.store.reading().size, offset <= size else {
                    return Int64(MPV_ERROR_GENERIC.rawValue)
                }
                stream.offset = offset
                return offset
            }
            info.pointee.size_fn = { cookie in
                guard let cookie else { return Int64(MPV_ERROR_UNSUPPORTED.rawValue) }
                let stream = Unmanaged<Stream>.fromOpaque(cookie).takeUnretainedValue()
                return stream.store.reading().size ?? Int64(MPV_ERROR_UNSUPPORTED.rawValue)
            }
            info.pointee.cancel_fn = { cookie in
                guard let cookie else { return }
                let stream = Unmanaged<Stream>.fromOpaque(cookie).takeUnretainedValue()
                stream.store.signal { stream.cancelled = true }
            }
            info.pointee.close_fn = { cookie in
                guard let cookie else { return }
                Unmanaged<Stream>.fromOpaque(cookie).release()
            }
            return 0
        }
    }
}
