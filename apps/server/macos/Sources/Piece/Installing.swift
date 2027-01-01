import Darwin
import Foundation
import Security

/// What the system says of who signed an app. The one place that asks it.
public enum Signed {
    /// The team that signed the program that runs and the identifier it was
    /// signed under; nothing where nobody signed it, or no team did.
    public static func own() -> (team: String, identifier: String)? {
        var running: SecCode?
        guard SecCodeCopySelf([], &running) == errSecSuccess, let running else { return nil }
        var code: SecStaticCode?
        guard SecCodeCopyStaticCode(running, [], &code) == errSecSuccess, let code else { return nil }
        var told: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &told) == errSecSuccess,
              let facts = told as? [String: Any],
              let team = facts[kSecCodeInfoTeamIdentifier as String] as? String,
              let identifier = facts[kSecCodeInfoIdentifier as String] as? String else { return nil }
        return (team, identifier)
    }

    /// Whether an app is signed whole, every program in it and for each
    /// processor, and meets a requirement. Anything the system does not
    /// say yes to is no.
    public static func holds(_ app: URL, to requirement: String) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else { return false }
        var wanted: SecRequirement?
        guard SecRequirementCreateWithString(requirement as CFString, [], &wanted) == errSecSuccess, let wanted else { return false }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        return SecStaticCodeCheckValidity(code, flags, wanted) == errSecSuccess
    }
}

extension Install.Spot {
    /// The app's place as the system says it is now.
    public static func read(app: URL) -> Install.Spot {
        let files = FileManager.default
        let folder = app.deletingLastPathComponent()
        let onlyRead = (try? app.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly ?? true
        return Install.Spot(
            app: app.path,
            canBeChanged: files.isWritableFile(atPath: folder.path) && files.isWritableFile(atPath: app.path),
            onADiskThatIsOnlyRead: onlyRead
        )
    }
}

/// Why a newer version was not installed, as the menu and the kept lines
/// say it. None names a file or a folder of the machine's.
public enum NotInstalled: Error, Equatable, Sendable {
    case noImage
    case notOpened
    case noAppInIt
    case notCopied
    case notTheProjects
    case notStarted

    public var said: String {
        switch self {
        case .noImage: return "the image of the newer version is not where the server keeps it"
        case .notOpened: return "the image of the newer version could not be opened"
        case .noAppInIt: return "the image of the newer version has no app in it"
        case .notCopied: return "the newer app could not be put beside this one"
        case .notTheProjects: return "the system does not say that the newer app is signed by whoever signed this one"
        case .notStarted: return "the newer app could not be started"
        }
    }
}

/// A newer app taken out of its image and put beside the one that runs,
/// held to its signature there, and started to take its place.
public enum Installing {
    /// The system's own tool for a disk image, by its whole path: nothing
    /// of a search path chooses what is run.
    static let hdiutil = URL(fileURLWithPath: "/usr/bin/hdiutil")

    /// Takes the app out of an image and puts it beside the installed one,
    /// under its name of one that comes. The image is opened for reading
    /// alone, in a folder of this program's own and in no window, and is
    /// closed again whatever came of it. The copy is held to the
    /// requirement before it is left there: one that is not held is taken
    /// away.
    public static func bring(image: URL, beside plan: Install.Plan, requirement: String) throws(NotInstalled) {
        let files = FileManager.default
        var isFolder: ObjCBool = false
        guard files.fileExists(atPath: image.path, isDirectory: &isFolder), !isFolder.boolValue else { throw .noImage }
        let opened = files.temporaryDirectory.appendingPathComponent("ecran-server-image-\(UUID().uuidString)", isDirectory: true)
        do {
            try files.createDirectory(at: opened, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        } catch {
            throw .notOpened
        }
        defer { try? files.removeItem(at: opened) }
        guard run(hdiutil, ["attach", "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", opened.path, image.path]) else { throw .notOpened }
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
        guard Signed.holds(plan.coming, to: requirement) else {
            try? files.removeItem(at: plan.coming)
            throw .notTheProjects
        }
    }

    /// Starts the newer app's own program with its word. It is no child
    /// that ends with this one: it waits for this program to end.
    public static func start(_ plan: Install.Plan) throws(NotInstalled) {
        let process = Process()
        process.executableURL = plan.program
        process.arguments = plan.arguments
        process.environment = [:]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            try? FileManager.default.removeItem(at: plan.coming)
            throw .notStarted
        }
    }

    /// A folder that is one itself, and no link to one: asked of the name
    /// as it stands in its folder, which a path that ends in a stroke is
    /// not.
    static func isAFolderItself(_ url: URL) -> Bool {
        var found = stat()
        guard lstat(url.path, &found) == 0 else { return false }
        return found.st_mode & S_IFMT == S_IFDIR
    }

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

/// The app's word `install`: the newer app, started from beside the one
/// that ran, takes its place.
public enum Swap {
    /// How long the program that ran is given to end.
    public static let patience: TimeInterval = 60

    /// Waits for the program that ran to end, puts this app in the place of
    /// the installed one, and says which app is to be opened: the newer one
    /// in the old one's place, or the old one where the newer could not be
    /// put there. Where the old program does not end, nothing is moved and
    /// nothing is opened: it still runs.
    public static func take(_ asked: Install.Asked, from coming: URL, within seconds: TimeInterval = patience) -> URL? {
        let end = Date().addingTimeInterval(seconds)
        while kill(asked.ends, 0) == 0 || errno == EPERM {
            if Date() >= end {
                try? FileManager.default.removeItem(at: coming)
                return nil
            }
            usleep(50_000)
        }
        // A server the old app left behind would hold the records against
        // the newer one's.
        for made in ["arm64", "amd64"] {
            Left.end(asked.installed.appendingPathComponent("Contents/MacOS/ecran-server-\(made)", isDirectory: false))
        }
        exchange(installed: asked.installed, coming: coming)
        return asked.installed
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
        guard Installing.isAFolderItself(coming) else { return false }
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
