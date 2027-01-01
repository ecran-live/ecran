import AppKit
import Piece

// Started with its word by an app that hands its place to it, the program
// is no app: it waits for that one to end, takes its place and opens what
// then stands there. Anything else that begins with the word does nothing.
let words = Array(CommandLine.arguments.dropFirst())
if words.first == Install.word {
    let mine = Bundle.main.bundleURL
    guard let asked = Install.Asked(arguments: words, runsFrom: mine) else { exit(64) }
    if let stands = Swap.take(asked, from: mine) {
        let open = Process()
        open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        open.arguments = [stands.path]
        try? open.run()
        open.waitUntilExit()
    }
    exit(0)
}

// The app has no window and no place in the Dock: a mark in the menu bar.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
