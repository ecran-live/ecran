import Foundation
import XCTest

/// A real server for a spec to drive the app against: the repository's
/// own `ecran-stage`, which starts the server and the stand-in plugin on
/// the Mac alone, makes the owner, and types a pairing's code as the
/// owner would.
///
/// **`UITests/run.sh` starts it on the Mac, and then the spec in a
/// simulator**, which reaches the Mac's own `127.0.0.1`. The script says
/// where the stage is in two variables of the environment, which reach
/// the spec without their `TEST_RUNNER_`. A spec run without them (from
/// Xcode itself) is skipped, with a word on how it is run.
struct Stage {
    /// Where the server listens, as an app is pointed at it: `127.0.0.1:50123`.
    let server: String
    /// The owner's password, which the stage made up for this start: what
    /// is typed at the server's own sign-in. Empty where the spec was
    /// told none.
    let password: String
    private let control: String

    init() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let server = environment["ECRAN_STAGE_SERVER"], let control = environment["ECRAN_STAGE_CONTROL"],
              !server.isEmpty, !control.isEmpty else {
            throw XCTSkip("no stage: this spec is run by `pnpm --filter @ecran/ios e2e` (UITests/run.sh), which starts one")
        }
        self.server = server
        self.control = control
        password = environment["ECRAN_STAGE_PASSWORD"] ?? ""
    }

    /// The owner types the code a device shows, at the server's own page:
    /// the server's status, 303 where it took the code.
    func type(code: String) throws -> Int {
        let digits = code.filter(\.isNumber)
        return Int(try get("/pair?code=\(digits)").trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    /// What the stage answers a GET of one of its controls. Asked over a
    /// plain socket: the program Xcode runs a spec in is not the spec's
    /// to say of that it may ask over plain HTTP, and iOS lets no app
    /// load an `http://` address that has not said so.
    private func get(_ path: String) throws -> String {
        let parts = control.split(separator: ":")
        guard parts.count == 2, let port = UInt16(parts[1]) else { throw Asked.notAnAddress(control) }
        let socket = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        guard socket >= 0 else { throw Asked.notReached(control) }
        defer { close(socket) }
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        guard inet_pton(AF_INET, String(parts[0]), &address.sin_addr) == 1 else { throw Asked.notAnAddress(control) }
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(socket, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        guard connected == 0 else { throw Asked.notReached(control) }
        // HTTP/1.0: the answer ends where the stage closes the connection.
        let asked = Array("GET \(path) HTTP/1.0\r\nHost: \(control)\r\n\r\n".utf8)
        guard asked.withUnsafeBytes({ write(socket, $0.baseAddress, $0.count) }) == asked.count else { throw Asked.notReached(control) }
        var answer = [UInt8]()
        var piece = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = piece.withUnsafeMutableBytes { read(socket, $0.baseAddress, $0.count) }
            if count <= 0 { break }
            answer.append(contentsOf: piece[..<count])
        }
        let text = String(decoding: answer, as: UTF8.self)
        guard let head = text.range(of: "\r\n\r\n") else { throw Asked.notRead(text) }
        return String(text[head.upperBound...])
    }

    private enum Asked: Error {
        case notAnAddress(String)
        case notReached(String)
        case notRead(String)
    }
}

/// A second server, left at its first start: it has no owner, and the
/// word it said as it started is handed to the spec by the script that
/// started it, and said nowhere. A server has one first start: this
/// stage is for the one test that makes it somebody's.
struct StageWithNoOwner {
    /// Where the server listens, as it is typed into the app.
    let server: String
    /// The server's word, as it wrote it.
    let word: String

    init() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let server = environment["ECRAN_STAGE_NO_OWNER_SERVER"], let word = environment["ECRAN_STAGE_WORD"],
              !server.isEmpty, !word.isEmpty else {
            throw XCTSkip("no stage left at its first start: this spec is run by `pnpm --filter @ecran/ios e2e` (UITests/run.sh), which starts one")
        }
        self.server = server
        self.word = word
    }
}
