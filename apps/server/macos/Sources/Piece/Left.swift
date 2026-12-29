import Darwin
import Foundation

/// A server the app left behind: an app that ended without ending its
/// server leaves it running, and a second one started beside it is refused
/// by the first one's hold on the records. So before the app starts its
/// server, one that still runs from the app's own program is ended.
public enum Left {
    /// The programs that run from this very file, this one aside.
    public static func running(_ program: URL) -> [pid_t] {
        guard let real = realpath(program.path, nil) else { return [] }
        defer { free(real) }
        let wanted = String(cString: real)
        var pids = [pid_t](repeating: 0, count: 8192)
        let count = Int(proc_listallpids(&pids, Int32(MemoryLayout<pid_t>.size * pids.count)))
        guard count > 0 else { return [] }
        var path = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        var found: [pid_t] = []
        for pid in pids.prefix(count) where pid > 0 && pid != getpid() {
            guard proc_pidpath(pid, &path, UInt32(path.count)) > 0 else { continue }
            if path.withUnsafeBufferPointer({ String(cString: $0.baseAddress!) }) == wanted { found.append(pid) }
        }
        return found
    }

    /// Ends them: asked first, and ended where they are still there after
    /// `seconds`. Says how many there were.
    @discardableResult
    public static func end(_ program: URL, within seconds: TimeInterval = Server.patience) -> Int {
        let found = running(program)
        guard !found.isEmpty else { return 0 }
        for pid in found { kill(pid, SIGTERM) }
        let end = Date().addingTimeInterval(seconds)
        while Date() < end, !running(program).isEmpty { usleep(50_000) }
        for pid in running(program) { kill(pid, SIGKILL) }
        return found.count
    }
}
