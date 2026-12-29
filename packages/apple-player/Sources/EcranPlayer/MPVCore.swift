import Foundation
import Libmpv

/// What libmpv reports, in Swift's types.
enum MPVEvent {
    case flag(String, Bool)
    case number(String, Double)
    /// A property observed without a value (`MPV_FORMAT_NONE`) changed:
    /// its owner reads it when it wants to.
    case changed(String)
    case fileLoaded
    /// The first frame after a load or a seek is ready.
    case playbackRestart
    /// `error` nil: the file ended, or was replaced.
    case endFile(error: String?)
    case log(String)
}

/// What the demuxer's cache looked like at one moment.
struct MPVCacheState {
    /// The timestamp the demuxer has read up to.
    var cacheEnd: Double?
}

/// One libmpv core: the C calls and nothing else. Not thread-safe by
/// itself: its owner calls it from one serial queue. libmpv's wake-up
/// arrives on a thread of mpv's own and only runs `onWake`.
final class MPVCore {
    private var handle: OpaquePointer?
    private let waker: Waker
    private let onProblem: (String) -> Void

    private final class Waker {
        let fire: @Sendable () -> Void
        init(_ fire: @escaping @Sendable () -> Void) { self.fire = fire }
    }

    /// `layer` is the `CAMetalLayer` mpv draws into; it must outlive the
    /// core. `onProblem` gets a libmpv call that failed, in words.
    init?(layer: UnsafeMutableRawPointer, options: [(String, String)], observing: [(String, mpv_format)],
          logLevel: String = "warn", onProblem: @escaping (String) -> Void, onWake: @escaping @Sendable () -> Void) {
        guard let handle = mpv_create() else { return nil }
        self.handle = handle
        self.onProblem = onProblem
        waker = Waker(onWake)
        var wid = Int64(Int(bitPattern: layer))
        check(mpv_set_option(handle, "wid", MPV_FORMAT_INT64, &wid), "wid")
        for (name, value) in options {
            check(mpv_set_option_string(handle, name, value), name)
        }
        check(mpv_request_log_messages(handle, logLevel), "log level")
        check(mpv_initialize(handle), "initialize")
        for (name, format) in observing {
            mpv_observe_property(handle, 0, name, format)
        }
        mpv_set_wakeup_callback(handle, { context in
            guard let context else { return }
            Unmanaged<Waker>.fromOpaque(context).takeUnretainedValue().fire()
        }, Unmanaged.passUnretained(waker).toOpaque())
    }

    /// For what must be registered on the core itself (the bridge).
    var raw: OpaquePointer? { handle }

    func command(_ arguments: [String]) {
        guard let handle else { return }
        var pointers: [UnsafePointer<CChar>?] = arguments.map { UnsafePointer(strdup($0)) }
        pointers.append(nil)
        defer { pointers.forEach { free(UnsafeMutablePointer(mutating: $0)) } }
        check(mpv_command(handle, &pointers), arguments.first ?? "command")
    }

    func set(_ name: String, to value: Bool) {
        guard let handle else { return }
        var flag: CInt = value ? 1 : 0
        check(mpv_set_property(handle, name, MPV_FORMAT_FLAG, &flag), name)
    }

    func set(_ name: String, to value: String) {
        guard let handle else { return }
        check(mpv_set_property_string(handle, name, value), name)
    }

    func text(_ name: String) -> String? {
        guard let handle, let value = mpv_get_property_string(handle, name) else { return nil }
        defer { mpv_free(value) }
        return String(cString: value)
    }

    func number(_ name: String) -> Double? {
        guard let handle else { return nil }
        var value = 0.0
        return mpv_get_property(handle, name, MPV_FORMAT_DOUBLE, &value) >= 0 ? value : nil
    }

    /// `demuxer-cache-state`. It is answered from the demuxer's
    /// bookkeeping, so it keeps answering while a read is blocked. Nil
    /// until a file is loaded.
    func cacheState() -> MPVCacheState? {
        guard let handle else { return nil }
        var node = mpv_node()
        guard mpv_get_property(handle, "demuxer-cache-state", MPV_FORMAT_NODE, &node) >= 0 else { return nil }
        defer { mpv_free_node_contents(&node) }
        guard node.format == MPV_FORMAT_NODE_MAP, let list = node.u.list?.pointee else { return nil }
        var state = MPVCacheState()
        for i in 0..<Int(list.num) {
            guard let key = list.keys[i] else { continue }
            let value = list.values[i]
            switch String(cString: key) {
            case "cache-end": state.cacheEnd = value.double
            default: break
            }
        }
        return state
    }

    /// A property as libmpv's own tree, which lives only while `read` runs.
    /// Nil when the property cannot be read (no file is loaded).
    func tree<T>(_ name: String, _ read: (mpv_node) -> T) -> T? {
        guard let handle else { return nil }
        var node = mpv_node()
        guard mpv_get_property(handle, name, MPV_FORMAT_NODE, &node) >= 0 else { return nil }
        defer { mpv_free_node_contents(&node) }
        return read(node)
    }

    /// Hands over every event libmpv has waiting.
    func drain(_ handler: (MPVEvent) -> Void) {
        while let handle, let event = mpv_wait_event(handle, 0)?.pointee, event.event_id != MPV_EVENT_NONE {
            switch event.event_id {
            case MPV_EVENT_PROPERTY_CHANGE:
                guard let property = event.data?.assumingMemoryBound(to: mpv_event_property.self).pointee else { continue }
                let name = String(cString: property.name)
                guard let data = property.data else {
                    if property.format == MPV_FORMAT_NONE { handler(.changed(name)) }
                    continue
                }
                switch property.format {
                case MPV_FORMAT_FLAG:
                    handler(.flag(name, data.assumingMemoryBound(to: Int32.self).pointee != 0))
                case MPV_FORMAT_DOUBLE:
                    handler(.number(name, data.assumingMemoryBound(to: Double.self).pointee))
                default:
                    break
                }
            case MPV_EVENT_FILE_LOADED:
                handler(.fileLoaded)
            case MPV_EVENT_PLAYBACK_RESTART:
                handler(.playbackRestart)
            case MPV_EVENT_END_FILE:
                guard let end = event.data?.assumingMemoryBound(to: mpv_event_end_file.self).pointee else { continue }
                handler(.endFile(error: end.reason == MPV_END_FILE_REASON_ERROR ? String(cString: mpv_error_string(end.error)) : nil))
            case MPV_EVENT_LOG_MESSAGE:
                guard let message = event.data?.assumingMemoryBound(to: mpv_event_log_message.self).pointee else { continue }
                let text = "\(String(cString: message.prefix)): \(String(cString: message.text))"
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                handler(.log(text))
            default:
                break
            }
        }
    }

    /// Detaches the wake-up first (it holds an unretained pointer), then
    /// destroys the core: a blocked read is cancelled, the stream closed,
    /// and no callback runs after this returns.
    func destroy() {
        guard let handle else { return }
        self.handle = nil
        mpv_set_wakeup_callback(handle, nil, nil)
        mpv_terminate_destroy(handle)
    }

    deinit { destroy() }

    private func check(_ status: CInt, _ what: String) {
        if status < 0 { onProblem("mpv error \(what): \(String(cString: mpv_error_string(status)))") }
    }
}

extension mpv_node {
    var int: Int64? {
        switch format {
        case MPV_FORMAT_INT64: return u.int64
        case MPV_FORMAT_DOUBLE: return Int64(u.double_)
        default: return nil
        }
    }

    var double: Double? {
        switch format {
        case MPV_FORMAT_DOUBLE: return u.double_
        case MPV_FORMAT_INT64: return Double(u.int64)
        default: return nil
        }
    }

    var flag: Bool? { format == MPV_FORMAT_FLAG ? u.flag != 0 : nil }

    var string: String? {
        guard format == MPV_FORMAT_STRING, let text = u.string else { return nil }
        return String(cString: text)
    }

    /// The items of a list; empty for anything else.
    var items: [mpv_node] {
        guard format == MPV_FORMAT_NODE_ARRAY, let list = u.list?.pointee, let values = list.values else { return [] }
        return (0..<Int(list.num)).map { values[$0] }
    }

    /// The fields of a map by their names; empty for anything else.
    var fields: [String: mpv_node] {
        guard format == MPV_FORMAT_NODE_MAP, let list = u.list?.pointee, let values = list.values, let keys = list.keys else { return [:] }
        var fields: [String: mpv_node] = [:]
        for i in 0..<Int(list.num) {
            if let key = keys[i] { fields[String(cString: key)] = values[i] }
        }
        return fields
    }
}
