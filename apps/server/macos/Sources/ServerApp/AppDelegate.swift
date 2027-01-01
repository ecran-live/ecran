import AppKit
import Piece

/// The menu and the wiring: it decides nothing. What a line of the server's
/// means, how the server stands and what the menu then says are the
/// package's `Piece`.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem?
    private var standing = Standing()
    private var face = Face(Standing())
    private var server: Server?
    private var written: Written?
    private var places: Places?
    private var here = Opening.here
    /// A first start's word, from the line that has it to the line that
    /// says where the server is opened: then it is in the address handed
    /// to the browser, and here no more.
    private var word: String?
    private let atSignIn = AtSignIn()
    /// A newer version is being put beside this app: one try at a time.
    private var installing = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // One app, one server: a second one opened beside the first would
        // end the first one's server as one left behind.
        if let id = Bundle.main.bundleIdentifier, NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 {
            NSApp.terminate(nil)
            return
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Self.mark()
        item.button?.toolTip = Places.name
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        self.item = item

        let places = Places(home: FileManager.default.homeDirectoryForCurrentUser)
        self.places = places
        do {
            try places.make()
        } catch {
            standing.heard(.refused("the folder for its records could not be made"))
            standing.over(stopped: false)
            return
        }
        written = Written(at: places.log)
        let program = Self.program()
        Left.end(program)
        // What installs a newer version here is said once, as the app
        // starts: the app where it can put a newer one in its own place.
        let own = Bundle.main.object(forInfoDictionaryKey: "EcranVersion") as? String ?? "0.0.0"
        let told = Install.told(own: own, signed: Signed.own() != nil, spot: .read(app: Bundle.main.bundleURL))
        standing.own = own
        standing.installsHere = told == "image"
        let server = Server(program: program, records: places.records, home: NSHomeDirectory(), installedBy: told)
        server.heard = { [weak self] line in self?.heard(line) }
        server.over = { [weak self] stopped in self?.standing.over(stopped: stopped) }
        self.server = server
        standing.atSignIn = atSignIn.settle()
        start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        server?.stop()
    }

    // MARK: - The server

    private func start() {
        guard let server, !server.runs else { return }
        written?.begin()
        word = nil
        here = Opening.here
        standing.started()
        do {
            try server.start()
        } catch {
            standing.heard(.refused("the app could not start the server that is inside it"))
            standing.over(stopped: false)
        }
    }

    private func heard(_ line: Line) {
        written?.keep(line)
        switch line.said {
        case .word(let word):
            self.word = word
        case .opensAt(let url):
            here = url
            if let word {
                self.word = nil
                NSWorkspace.shared.open(Opening.page(at: url, word: word))
            }
        case .listens, .newer, .mends, .fetched, .refused, .line:
            break
        case .install(let version):
            // The owner's press at the server's page, or the server by
            // itself: nobody is asked again here.
            if standing.mayInstall(version) { install(version) }
        }
        standing.heard(line.said)
    }

    // MARK: - A newer version

    /// The menu's own press: asked once, since what plays is cut.
    private func askToInstall() {
        guard let version = standing.fetched else { return }
        let alert = NSAlert()
        alert.messageText = "Install version \(version) of Ecran Server?"
        alert.informativeText = "The server stops for a moment and starts again as the newer version. Whatever plays from it is cut."
        alert.addButton(withTitle: "Install and Restart")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { install(version) }
    }

    /// Takes the newer app out of the image the server fetched, holds it to
    /// the signature of this one, starts it to take this one's place, and
    /// ends: which ends the server.
    private func install(_ version: String) {
        guard !installing, let places else { return }
        guard let image = Install.image(in: places, newer: version, own: standing.own),
              let mine = Signed.own(), let requirement = Install.requirement(team: mine.team, identifier: mine.identifier) else {
            notInstalled(.notTheProjects)
            return
        }
        installing = true
        standing.notInstalled = nil
        let plan = Install.Plan(installed: Bundle.main.bundleURL, runs: getpid())
        DispatchQueue.global(qos: .userInitiated).async {
            var failed: NotInstalled?
            do {
                try Installing.bring(image: image, beside: plan, requirement: requirement)
                try Installing.start(plan)
            } catch let why as NotInstalled {
                failed = why
            } catch {
                failed = .notStarted
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self.installing = false
                    if let failed {
                        self.notInstalled(failed)
                    } else {
                        self.written?.keep("the newer version takes this app's place now")
                        NSApp.terminate(nil)
                    }
                }
            }
        }
    }

    private func notInstalled(_ why: NotInstalled) {
        standing.notInstalled = why.said
        written?.keep("the newer version was not installed: \(why.said)")
    }

    // MARK: - The menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        standing.atSignIn = atSignIn.isOn
        face = Face(standing)
        menu.removeAllItems()
        for (index, item) in face.items.enumerated() {
            guard let item else {
                menu.addItem(.separator())
                continue
            }
            let entry = NSMenuItem(title: item.title, action: item.does == nil ? nil : #selector(chose(_:)), keyEquivalent: "")
            entry.target = self
            entry.tag = index
            entry.isEnabled = item.does != nil
            entry.state = item.checked ? .on : .off
            menu.addItem(entry)
        }
    }

    @objc private func chose(_ sender: NSMenuItem) {
        guard face.items.indices.contains(sender.tag), let does = face.items[sender.tag]?.does else { return }
        switch does {
        case .openPage: NSWorkspace.shared.open(here)
        case .openVersion: NSWorkspace.shared.open(Opening.page(at: here, path: "/server"))
        case .install: askToInstall()
        case .start: start()
        case .stop: server?.stop()
        case .atSignIn: standing.atSignIn = atSignIn.turn()
        case .showWritten: if let places { NSWorkspace.shared.open(places.log) }
        case .quit: NSApp.terminate(nil)
        }
    }

    // MARK: - What the bundle holds

    /// The server inside the app, for the processor the app runs on.
    private static func program() -> URL {
        #if arch(arm64)
        let made = "arm64"
        #else
        let made = "amd64"
        #endif
        return Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/ecran-server-\(made)", isDirectory: false)
    }

    /// The brand's mark, which the menu bar tints as it does every mark
    /// there. An app that was not put together as a bundle has no drawing
    /// of it, and shows a sign of the system's own.
    private static func mark() -> NSImage? {
        if let image = Bundle.main.image(forResource: "mark") {
            image.isTemplate = true
            image.size = NSSize(width: 18, height: 18)
            return image
        }
        return NSImage(systemSymbolName: "play.fill", accessibilityDescription: Places.name)
    }
}
