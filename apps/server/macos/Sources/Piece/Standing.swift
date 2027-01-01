import Foundation

/// How the server stands, as the app knows it from having started it and
/// from what it wrote.
public struct Standing: Equatable, Sendable {
    public enum Server: Equatable, Sendable {
        case starting
        case running
        case stopped
        /// It did not start, or ended by itself, and why where it said.
        case ended(String?)
    }

    public var server: Server = .stopped
    /// The version that is out, where the server said one is, and whether
    /// it mends a fault of security in the one that runs.
    public var newer: String?
    public var mends = false
    /// The app's own version, and whether it puts a newer one in its own
    /// place where it is: said once, as the app starts.
    public var own = "0.0.0"
    public var installsHere = false
    /// The version whose image the server fetched and this app may install.
    public private(set) var fetched: String?
    /// Why the last try to install one came to nothing.
    public var notInstalled: String?
    /// Whether the app opens when its person signs in.
    public var atSignIn = false
    private var why: String?

    public init() {}

    public mutating func started() {
        server = .starting
        why = nil
        newer = nil
        mends = false
        fetched = nil
    }

    public mutating func heard(_ said: Said) {
        switch said {
        case .listens: server = .running
        case .newer(let version): (newer, mends) = (version, false)
        case .mends(let version): (newer, mends) = (version, true)
        case .refused(let reason): why = reason
        case .fetched(let version):
            // Only where this app installs, and only a version after its
            // own: a line that names another installs nothing.
            if installsHere, let told = Install.Version(version), let mine = Install.Version(own), !mine.isNone, told.isAfter(mine) {
                fetched = version
            }
        case .word, .opensAt, .install, .line: break
        }
    }

    /// The server's program is over: stopped from the menu, or by itself.
    public mutating func over(stopped: Bool) {
        server = stopped ? .stopped : .ended(why)
    }

    /// Whether the version the server asks to have installed now is the one
    /// this app may install.
    public func mayInstall(_ version: String) -> Bool {
        server == .running && fetched == version
    }
}

/// What the menu says and offers.
public struct Face: Equatable, Sendable {
    public enum Does: Equatable, Sendable {
        case openPage, openVersion, install, start, stop, atSignIn, showWritten, quit
    }

    public struct Item: Equatable, Sendable {
        public let title: String
        /// Nothing: a line that says something and does nothing.
        public let does: Does?
        public var checked = false
    }

    /// The items in their order; nothing is a line between two groups.
    public let items: [Item?]

    public init(_ standing: Standing) {
        var items: [Item?] = []
        switch standing.server {
        case .starting: items.append(Item(title: "The server is starting", does: nil))
        case .running: items.append(Item(title: "The server is running", does: nil))
        case .stopped: items.append(Item(title: "The server is stopped", does: nil))
        case .ended(let why):
            items.append(Item(title: "The server is not running", does: nil))
            if let why { items.append(Item(title: Self.short(why), does: nil)) }
        }
        if let newer = standing.newer {
            let title = standing.mends ? "Version \(newer) is out, a security fix" : "Version \(newer) is out"
            items.append(Item(title: title, does: standing.server == .running ? .openVersion : nil))
        }
        if let fetched = standing.fetched, standing.server == .running {
            items.append(Item(title: "Install version \(fetched) and restart", does: .install))
        }
        if let why = standing.notInstalled {
            items.append(Item(title: Self.short("Not installed: \(why)"), does: nil))
        }
        items.append(nil)
        if standing.server == .running {
            items.append(Item(title: "Open the server's page", does: .openPage))
        }
        switch standing.server {
        case .starting, .running: items.append(Item(title: "Stop the server", does: .stop))
        case .stopped, .ended: items.append(Item(title: "Start the server", does: .start))
        }
        items.append(nil)
        items.append(Item(title: "Open at sign-in", does: .atSignIn, checked: standing.atSignIn))
        items.append(Item(title: "Show what the server wrote", does: .showWritten))
        items.append(nil)
        items.append(Item(title: "Quit Ecran Server", does: .quit))
        self.items = items
    }

    /// A menu's line is short: a long reason is cut, and the file has it whole.
    static func short(_ text: String) -> String {
        text.count <= 80 ? text : String(text.prefix(79)) + "\u{2026}"
    }
}
