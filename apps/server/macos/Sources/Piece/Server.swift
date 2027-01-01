import Foundation

/// The server as the app's child: started by the app, its lines read from a
/// pipe as they come, ended when the app says so or ends.
///
/// The server is the app's child, and not a job of the system's own, for
/// what the system then does: its questions (the home's network, a folder)
/// carry the app's name, a first start's word is read from a pipe and is in
/// no file, and the records' folder is named by the app.
@MainActor
public final class Server {
    /// How long the server is given to end before it is ended.
    public nonisolated static let patience: TimeInterval = 10

    private let program: URL
    private let environment: [String: String]
    private let patience: TimeInterval
    private var child: Process?
    private var run = 0
    private var reading = Reading()
    private var stopping = false
    private var ended = false
    private var readToEnd = false

    /// Each line the server wrote, in its order.
    public var heard: (Line) -> Void = { _ in }
    /// The server's program is over and everything it wrote was heard:
    /// stopped by the app, or by itself.
    public var over: (_ stopped: Bool) -> Void = { _ in }

    public init(program: URL, records: URL, home: String, installedBy: String? = nil, patience: TimeInterval = Server.patience) {
        self.program = program
        self.patience = patience
        environment = Self.environment(records: records, home: home, installedBy: installedBy)
    }

    /// Everything the server is told as it starts: where its records are,
    /// the home its owner's list of folders begins at, and what installs a
    /// newer version here, where the app has a word for it
    /// (`Install.told`). Nothing of what the app itself was started with is
    /// handed on: on a Mac the server is told everything else at its page.
    public nonisolated static func environment(records: URL, home: String, installedBy: String? = nil) -> [String: String] {
        var told = ["ECRAN_DATA_DIR": records.path, "HOME": home]
        if let installedBy { told["ECRAN_INSTALLED_BY"] = installedBy }
        return told
    }

    public var runs: Bool { child != nil }

    public func start() throws {
        guard child == nil else { return }
        run += 1
        let run = run
        reading = Reading()
        stopping = false
        ended = false
        readToEnd = false

        let process = Process()
        process.executableURL = program
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let bytes = handle.availableData
            if bytes.isEmpty { handle.readabilityHandler = nil }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.took(bytes, run: run) } }
        }
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.exited(run: run) } }
        }
        do {
            try process.run()
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            throw error
        }
        // The pipe's end is the server's alone now: when the server is
        // over, the reading ends.
        try? pipe.fileHandleForWriting.close()
        child = process
    }

    /// Ends the server and waits until it is over: asked first, and ended
    /// where it is still there when the patience is over.
    public func stop() {
        guard let child, child.isRunning else { return }
        stopping = true
        child.terminate()
        let end = Date().addingTimeInterval(patience)
        while child.isRunning, Date() < end { usleep(20_000) }
        if child.isRunning { kill(child.processIdentifier, SIGKILL) }
    }

    private func took(_ bytes: Data, run: Int) {
        guard run == self.run else { return }
        if bytes.isEmpty {
            readToEnd = true
            finish()
            return
        }
        for line in reading.take(bytes) { heard(line) }
    }

    private func exited(run: Int) {
        guard run == self.run else { return }
        ended = true
        finish()
    }

    /// Over is said once, after the last line: why a server did not start
    /// is its last line.
    private func finish() {
        guard ended, readToEnd, child != nil else { return }
        child = nil
        over(stopping)
    }
}
