import Domain
import Foundation

/// The event log on stderr, for whoever started the app from a terminal
/// or from Xcode.
///
/// Whoever reads stderr may go away while the app runs. A line that
/// cannot be written is lost and nothing else happens: the line is
/// written with `write(2)` and its result is not looked at, and a closed
/// pipe is not a signal.
struct StderrLog: EventLog {
    init() {
        signal(SIGPIPE, SIG_IGN)
    }

    func note(_ text: String) {
        let line = Array("shell: \(text)\n".utf8)
        _ = line.withUnsafeBytes { write(STDERR_FILENO, $0.baseAddress, $0.count) }
    }
}
