#if os(macOS)
import Darwin
import Foundation
import Releases

/// The installer's word `install`: the newer app's installer, started
/// from beside the installed app, puts its own app in that one's place.
public enum Swap {
    /// How long the program that asked is given to end, and how long what
    /// else runs from the installed app is given after it: the installers
    /// the system ends with their apps.
    public static let patience: TimeInterval = 60
    public static let grace: TimeInterval = 10

    /// Waits for the program that asked to end, then for nothing to run
    /// from the installed app, and puts this app in its place. Says
    /// whether an app is to be opened, which one stands there then: the
    /// newer one, or the old one where the newer could not be put there.
    ///
    /// Where the program does not end, nothing is moved and nothing is to
    /// be opened: it still runs. Where it ended and another program still
    /// runs from the installed app (Ecran opened twice, or by somebody
    /// else who is signed in to the Mac), nothing is moved either: an app
    /// is not taken from under a program that runs from it.
    public static func take(
        _ asked: Install.Asked, from coming: URL, within seconds: TimeInterval = patience, then grace: TimeInterval = grace,
        running: (URL) -> [pid_t] = Swap.running(from:)
    ) -> URL? {
        let end = Date().addingTimeInterval(seconds)
        while kill(asked.ends, 0) == 0 || errno == EPERM {
            if Date() >= end {
                try? FileManager.default.removeItem(at: coming)
                return nil
            }
            usleep(50_000)
        }
        let last = Date().addingTimeInterval(grace)
        while !running(asked.installed).isEmpty {
            if Date() >= last {
                try? FileManager.default.removeItem(at: coming)
                return asked.installed
            }
            usleep(50_000)
        }
        exchange(installed: asked.installed, coming: coming)
        return asked.installed
    }

    /// The programs that run from inside a folder, whoever started them:
    /// this one aside. The system says where every program runs from, of
    /// another account's too.
    public static func running(from folder: URL) -> [pid_t] {
        guard let real = realpath(folder.path, nil) else { return [] }
        defer { free(real) }
        let inside = String(cString: real) + "/"
        var pids = [pid_t](repeating: 0, count: 16384)
        let count = Int(proc_listallpids(&pids, Int32(MemoryLayout<pid_t>.size * pids.count)))
        guard count > 0 else { return [] }
        var path = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        var found: [pid_t] = []
        for pid in pids.prefix(count) where pid > 0 && pid != getpid() {
            guard proc_pidpath(pid, &path, UInt32(path.count)) > 0 else { continue }
            if path.withUnsafeBufferPointer({ String(cString: $0.baseAddress!) }).hasPrefix(inside) { found.append(pid) }
        }
        return found
    }

    /// The newer app into the installed one's place, each by a rename in
    /// the one folder; the installed one is put back where the newer could
    /// not be moved there, and what is left over is taken away. Says
    /// whether the newer one stands there now.
    @discardableResult
    public static func exchange(installed: URL, coming: URL) -> Bool {
        let files = FileManager.default
        let going = installed.deletingLastPathComponent().appendingPathComponent(Install.going, isDirectory: true)
        try? files.removeItem(at: going)
        guard Bringing.isAFolderItself(coming) else { return false }
        let wasThere = files.fileExists(atPath: installed.path)
        if wasThere {
            do {
                try files.moveItem(at: installed, to: going)
            } catch {
                try? files.removeItem(at: coming)
                return false
            }
        }
        do {
            try files.moveItem(at: coming, to: installed)
        } catch {
            if wasThere { try? files.moveItem(at: going, to: installed) }
            try? files.removeItem(at: coming)
            return false
        }
        try? files.removeItem(at: going)
        return true
    }
}
#endif
