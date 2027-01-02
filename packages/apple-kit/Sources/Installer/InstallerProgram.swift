#if os(macOS)
import Foundation
import Releases

/// The installer's program whole: the service the app asks, or, started
/// with its word, what puts a newer app in an older one's place.
public enum InstallerProgram {
    /// Runs it, and does not come back. `arguments` are without the
    /// program's own name, and `bundle` is the installer's own.
    public static func run(arguments: [String], bundle: URL) -> Never {
        let app = Installed.app(ofInstaller: bundle)
        // Started with its word by an older installer, the program is no
        // service: it waits for the app that asked to end, takes the
        // installed app's place and, after a press, opens what then
        // stands there. Anything else that begins with the word does
        // nothing.
        if arguments.first == Install.word {
            guard let asked = Install.Asked(arguments: arguments, runsFrom: app) else { exit(64) }
            if let stands = Swap.take(asked, from: app), asked.opens {
                Bringing.run(URL(fileURLWithPath: "/usr/bin/open"), [stands.path])
            }
            exit(0)
        }
        let door = InstallerDoor(app: app)
        let listener = NSXPCListener.service()
        listener.delegate = door
        listener.resume()
        // A service's listener does not come back from being resumed.
        exit(0)
    }
}

/// Who asks the installer: the app it is in, which the system alone
/// connects to a service in an app's bundle.
final class InstallerDoor: NSObject, NSXPCListenerDelegate, Sendable {
    let app: URL

    init(app: URL) {
        self.app = app
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: InstallerAsking.self)
        // The program that must have ended before the app is replaced is
        // the one the system says is at the connection's other end.
        connection.exportedObject = InstallerAnswers(app: app, asker: connection.processIdentifier)
        connection.resume()
        return true
    }
}

/// What the installer answers. Of what it is handed it takes a list, a
/// signature and an image's bytes, and holds each: where the app is, who
/// signed it and which version it is are its own to find.
final class InstallerAnswers: NSObject, InstallerAsking, Sendable {
    let app: URL
    let asker: Int32

    init(app: URL, asker: Int32) {
        self.app = app
        self.asker = asker
    }

    func here(reply: @escaping @Sendable (String) -> Void) {
        reply(Install.here(own: Installed.version(of: app), signed: requirements() != nil, spot: .read(app: app)).rawValue)
    }

    func install(list: Data, signature: Data, image: FileHandle, opens: Bool, reply: @escaping @Sendable (String?) -> Void) {
        do throws(NotInstalled) {
            guard Install.canReplaceItself(.read(app: app)) else { throw .notHere }
            guard let wanted = requirements() else { throw .notSigned }
            let line = try Install.line(of: list, signature: signature, over: Installed.version(of: app))
            let plan = Install.Plan(installed: app, runs: asker, opens: opens)
            try Bringing.bring(image: image, of: line.file, beside: plan, app: wanted.app, installer: wanted.installer)
            try Bringing.start(plan)
            reply(nil)
        } catch {
            reply(error.rawValue)
        }
    }

    /// What a newer app and the installer in it are held to: the team
    /// that signed this installer, and the identifiers this one and its
    /// app were signed under. Nothing where nobody signed this one for a
    /// team.
    private func requirements() -> (app: String, installer: String)? {
        guard let own = AppSignature.own(), let identifier = Install.app(ofInstaller: own.identifier),
              let app = Install.requirement(team: own.team, identifier: identifier),
              let installer = Install.requirement(team: own.team, identifier: own.identifier) else { return nil }
        return (app, installer)
    }
}
#endif
