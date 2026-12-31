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
        let server = Server(program: program, records: places.records, home: NSHomeDirectory())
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
        case .listens, .newer, .mends, .refused, .line:
            break
        }
        standing.heard(line.said)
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
