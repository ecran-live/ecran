import Domain
import Foundation

/// The event log on stderr, where `devicectl … launch --console` and the
/// simulator's `--console-pty` show it.
///
/// Whoever reads stderr may go away while the app runs (the Mac's
/// connection to the Apple TV drops in the middle of a play). A line
/// that cannot be written is lost and nothing else happens:
/// `FileHandle.write` raises an exception there, which ended the app
/// on an Apple TV, so the line is written with `write(2)` and its
/// result is not looked at, and a closed pipe is not a signal.
struct StderrLog: EventLog {
    init() {
        signal(SIGPIPE, SIG_IGN)
    }

    func note(_ text: String) {
        let line = Array("shell: \(text)\n".utf8)
        _ = line.withUnsafeBytes { write(STDERR_FILENO, $0.baseAddress, $0.count) }
    }
}
