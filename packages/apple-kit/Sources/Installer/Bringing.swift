#if os(macOS)
import CryptoKit
import Darwin
import Foundation
import Releases

/// A newer app taken out of its image and put beside the installed one,
/// held there, and its own installer started to take the place.
public enum Bringing {
    /// The system's own tool for a disk image, by its whole path: nothing
    /// of a search path chooses what is run.
    static let hdiutil = URL(fileURLWithPath: "/usr/bin/hdiutil")

    /// Copies an open file's bytes into a file of the installer's own, and
    /// holds them to a line of the list as they are copied: as many bytes
    /// as the line says, from the file's beginning, whose SHA-256 is the
    /// line's. Never more bytes than the line says are read, and what was
    /// copied is what is hashed: whoever handed the file over cannot
    /// change it after. The copy takes no file's place, and follows no
    /// link.
    static func take(_ image: FileHandle, of line: ReleaseFile, into copy: URL) throws(NotInstalled) {
        let from = image.fileDescriptor
        let to = open(copy.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard to >= 0 else { throw .notOpened }
        defer { close(to) }
        var hash = SHA256()
        var buffer = [UInt8](repeating: 0, count: 1 << 20)
        var at: Int64 = 0
        while at < line.size {
            let wanted = Int(min(Int64(buffer.count), line.size - at))
            let read = buffer.withUnsafeMutableBytes { pread(from, $0.baseAddress, wanted, at) }
            guard read > 0 else { throw .notTheImage }
            hash.update(data: buffer[..<read])
            var written = 0
            while written < read {
                let wrote = buffer.withUnsafeBytes { write(to, $0.baseAddress! + written, read - written) }
                guard wrote > 0 else { throw .notOpened }
                written += wrote
            }
            at += Int64(read)
        }
        let said = hash.finalize().map { byte in
            let hex = String(byte, radix: 16)
            return hex.count == 1 ? "0" + hex : hex
        }.joined()
        guard said == line.sha256 else { throw .notTheImage }
    }

    /// Takes the app out of an image and puts it beside the installed one,
    /// under its name of one that comes. The image's bytes are copied into
    /// a folder of this program's own as they are held to the list's line,
    /// and the copy is what is opened: for reading alone, in no window,
    /// and closed again whatever came of it. The app put there is held to
    /// one requirement and the installer in it to the other before it is
    /// left: one that is not held is taken away.
    public static func bring(image: FileHandle, of line: ReleaseFile, beside plan: Install.Plan, app: String, installer: String) throws(NotInstalled) {
        let files = FileManager.default
        let own = files.temporaryDirectory.appendingPathComponent("ecran-image-\(UUID().uuidString)", isDirectory: true)
        let opened = own.appendingPathComponent("opened", isDirectory: true)
        do {
            try files.createDirectory(at: own, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            try files.createDirectory(at: opened, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        } catch {
            throw .notOpened
        }
        defer { try? files.removeItem(at: own) }
        let copy = own.appendingPathComponent("image.dmg", isDirectory: false)
        try take(image, of: line, into: copy)
        guard run(hdiutil, ["attach", "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", opened.path, copy.path]) else { throw .notOpened }
        defer { _ = run(hdiutil, ["detach", opened.path, "-force"]) }

        let inside = opened.appendingPathComponent(Install.app, isDirectory: true)
        guard isAFolderItself(inside) else { throw .noAppInIt }
        try? files.removeItem(at: plan.coming)
        do {
            try files.copyItem(at: inside, to: plan.coming)
        } catch {
            try? files.removeItem(at: plan.coming)
            throw .notCopied
        }
        let itsInstaller = plan.coming.appendingPathComponent(Install.service, isDirectory: true)
        guard AppSignature.holds(plan.coming, to: app), isAFolderItself(itsInstaller), AppSignature.holds(itsInstaller, to: installer) else {
            try? files.removeItem(at: plan.coming)
            throw .notSignedAsThisOne
        }
    }

    /// Starts the newer app's own installer with its word. It is no child
    /// that ends with this one, which the system ends with the app: it is
    /// in a session of its own, with nothing of this program's environment
    /// and none of its open files, and waits for the app to end.
    public static func start(_ plan: Install.Plan) throws(NotInstalled) {
        guard start(plan.program, plan.arguments) else {
            try? FileManager.default.removeItem(at: plan.coming)
            throw .notStarted
        }
    }

    /// Starts a program apart from this one: a session of its own, no
    /// environment, none of this program's open files. Says whether it
    /// was started.
    static func start(_ program: URL, _ words: [String]) -> Bool {
        var attributes: posix_spawnattr_t?
        var actions: posix_spawn_file_actions_t?
        guard posix_spawnattr_init(&attributes) == 0 else { return false }
        defer { posix_spawnattr_destroy(&attributes) }
        guard posix_spawn_file_actions_init(&actions) == 0 else { return false }
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT))
        for descriptor in [STDIN_FILENO, STDOUT_FILENO, STDERR_FILENO] {
            posix_spawn_file_actions_addopen(&actions, descriptor, "/dev/null", descriptor == STDIN_FILENO ? O_RDONLY : O_WRONLY, 0)
        }
        var arguments: [UnsafeMutablePointer<CChar>?] = ([program.path] + words).map { strdup($0) } + [nil]
        defer { for word in arguments { free(word) } }
        var environment: [UnsafeMutablePointer<CChar>?] = [nil]
        var started: pid_t = 0
        return posix_spawn(&started, program.path, &actions, &attributes, &arguments, &environment) == 0
    }

    /// A folder that is one itself, and no link to one: asked of the name
    /// as it stands in its folder, which a path that ends in a stroke is
    /// not.
    static func isAFolderItself(_ url: URL) -> Bool {
        var found = stat()
        guard lstat(url.path, &found) == 0 else { return false }
        return found.st_mode & S_IFMT == S_IFDIR
    }

    @discardableResult
    static func run(_ tool: URL, _ arguments: [String]) -> Bool {
        let process = Process()
        process.executableURL = tool
        process.arguments = arguments
        process.environment = [:]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return false
        }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }
}
#endif
