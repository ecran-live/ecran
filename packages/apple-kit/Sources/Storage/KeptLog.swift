import Domain
import Foundation

/// The event log kept in a file on the device, each line with its
/// time, so that what a play did can be read after it: the console
/// (`StderrLog`) is only there while somebody is attached to it, and
/// what goes wrong in an evening's watching goes wrong with nobody
/// attached (a lost play once had to be explained from the server's
/// lines and by making it happen again).
///
/// Small and bounded: when the file passes `limit` bytes it becomes
/// the old one, which replaces the old one before it. Two files at
/// most. A line that cannot be written is lost and nothing else
/// happens, as with the console. Lines hold no URL: the file
/// is no more private than the log already was.
///
/// Read from a Mac: `xcrun devicectl device copy from --device <udid>
/// --domain-type appDataContainer --domain-identifier live.ecran.app
/// --source Library/Caches/logs/app.log --destination <file>` (and
/// `app.old.log`).
public final class KeptLog: EventLog, @unchecked Sendable {
    public static let fileName = "app.log"
    public static let oldFileName = "app.old.log"

    private let file: URL
    private let old: URL
    private let limit: Int
    private let now: @Sendable () -> Date
    /// Lines are written in order, off the caller's thread.
    private let queue = DispatchQueue(label: "live.ecran.app.kept-log", qos: .utility)
    private var fd: Int32 = -1
    private var size = 0

    /// `directory` is made if it is not there. The system may empty a
    /// caches directory when the device runs out of room: the log is
    /// then gone, and begins again.
    public init(directory: URL, limit: Int = 2_000_000, now: @escaping @Sendable () -> Date = { Date() }) {
        file = directory.appendingPathComponent(Self.fileName)
        old = directory.appendingPathComponent(Self.oldFileName)
        self.limit = limit
        self.now = now
        queue.async { [self] in
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            open()
        }
        note("==== the app started ====")
    }

    deinit {
        if fd >= 0 { close(fd) }
    }

    public func note(_ text: String) {
        let at = now()
        queue.async { [self] in
            write(at, text)
        }
    }

    /// Returns once every line noted so far is in the file.
    public func wait() {
        queue.sync {}
    }

    private func open() {
        fd = Darwin.open(file.path, O_WRONLY | O_CREAT | O_APPEND, 0o600)
        size = fd >= 0 ? Int(lseek(fd, 0, SEEK_END)) : 0
    }

    private func write(_ at: Date, _ text: String) {
        // The file may have been taken away under the app (a full device): begin again.
        if fd < 0 || !FileManager.default.fileExists(atPath: file.path) {
            if fd >= 0 { close(fd) }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            open()
        }
        guard fd >= 0 else { return }
        let stamp = at.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
        let line = Array("\(stamp) \(text)\n".utf8)
        let written = line.withUnsafeBytes { Darwin.write(fd, $0.baseAddress, $0.count) }
        if written > 0 { size += written }
        if size > limit { turnOver() }
    }

    /// The file becomes the old one, and a new one begins.
    private func turnOver() {
        close(fd)
        fd = -1
        try? FileManager.default.removeItem(at: old)
        try? FileManager.default.moveItem(at: file, to: old)
        open()
    }
}
