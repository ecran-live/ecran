import Foundation
import XCTest

/// A real server for a spec to drive the app against: the repository's
/// own `ecran-stage`, which starts the server and the stand-in plugin on
/// this Mac alone, makes the owner, and types a pairing's code as the
/// owner would.
///
/// **`UITests/run.sh` starts it, and then the spec**: what Xcode runs a
/// Mac's UI tests in is sandboxed, and nothing started from inside it
/// may listen. The script says where the stage is in two variables of
/// the environment, which reach the spec without their `TEST_RUNNER_`.
/// A spec run without them (from Xcode itself) is skipped, with a word
/// on how it is run.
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
            throw XCTSkip("no stage: this spec is run by `pnpm --filter @ecran/mac e2e` (UITests/run.sh), which starts one")
        }
        self.server = server
        self.control = control
        password = environment["ECRAN_STAGE_PASSWORD"] ?? ""
    }

    /// The owner types the code a device shows, at the server's own page:
    /// the server's status, 303 where it took the code.
    func type(code: String) throws -> Int {
        let digits = code.filter(\.isNumber)
        let answer = try String(contentsOf: URL(string: "http://\(control)/pair?code=\(digits)")!, encoding: .utf8)
        return Int(answer.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    /// The owner opens the page that names who is kept: the page, as the
    /// server drew it.
    func people() throws -> String {
        try String(contentsOf: URL(string: "http://\(control)/people")!, encoding: .utf8)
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
            throw XCTSkip("no stage left at its first start: this spec is run by `pnpm --filter @ecran/mac e2e` (UITests/run.sh), which starts one")
        }
        self.server = server
        self.word = word
    }
}
