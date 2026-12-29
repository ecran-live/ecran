import Foundation
import Testing
@testable import Piece

/// A folder of the test's own, gone when the test is.
final class Scratch {
    let folder: URL

    init() throws {
        let made = FileManager.default.temporaryDirectory.appendingPathComponent("ecran-piece-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: made, withIntermediateDirectories: true)
        folder = made
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    /// A stand-in for the server: a script of the shell's.
    func program(_ script: String, name: String = "stand-in") throws -> URL {
        let file = folder.appendingPathComponent(name)
        try Data("#!/bin/sh\n\(script)\n".utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        return file
    }
}

/// Waits until `done` says so, for some seconds at the most.
@MainActor
func until(_ seconds: Double = 10, _ done: () -> Bool) async -> Bool {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end {
        if done() { return true }
        try? await Task.sleep(nanoseconds: 10_000_000)
    }
    return done()
}

@MainActor
final class Heard {
    var lines: [Line] = []
    var over: [Bool] = []

    func of(_ server: Server) {
        server.heard = { [self] in lines.append($0) }
        server.over = { [self] in over.append($0) }
    }
}

/// The tests that start a program wait on the main actor, and stopping a
/// program holds it until the program is over: one at a time.
@MainActor @Suite(.serialized) struct TheServersLife {
    @Test func theServerIsToldItsRecordsAndItsHomeAndNothingElse() async throws {
        #expect(Server.environment(records: URL(fileURLWithPath: "/r"), home: "/h") == ["ECRAN_DATA_DIR": "/r", "HOME": "/h"])
        // And a variable the app itself was started with does not reach it.
        setenv("ECRAN_NAME", "from the app's own start", 1)
        defer { unsetenv("ECRAN_NAME") }
        let scratch = try Scratch()
        let server = Server(program: try scratch.program("env | sort"), records: scratch.folder, home: "/a/home")
        let heard = Heard()
        heard.of(server)
        try server.start()
        #expect(await until { heard.over == [false] })
        let told = heard.lines.map(\.written).filter { !$0.hasPrefix("PWD=") && !$0.hasPrefix("SHLVL=") && !$0.hasPrefix("_=") && !$0.hasPrefix("OLDPWD=") }
        #expect(told == ["ECRAN_DATA_DIR=\(scratch.folder.path)", "HOME=/a/home"])
    }

    @Test func whatTheServerWritesIsHeardInItsOrderFromBothItsOutputs() async throws {
        let scratch = try Scratch()
        let server = Server(program: try scratch.program("echo one; echo two >&2; echo three; exit 3"), records: scratch.folder, home: "/h")
        let heard = Heard()
        heard.of(server)
        try server.start()
        #expect(server.runs)
        #expect(await until { !heard.over.isEmpty })
        #expect(heard.lines.map(\.written) == ["one", "two", "three"])
        #expect(heard.over == [false])
        #expect(!server.runs)
    }

    @Test func whyItDidNotStartIsHeardBeforeItIsOver() async throws {
        let scratch = try Scratch()
        let refused = String(decoding: try said("refused.txt"), as: UTF8.self).trimmingCharacters(in: .newlines)
        let server = Server(program: try scratch.program("echo \"\(refused)\" >&2; exit 1"), records: scratch.folder, home: "/h")
        var standing = Standing()
        var order: [String] = []
        server.heard = { line in standing.heard(line.said); order.append("heard") }
        server.over = { stopped in standing.over(stopped: stopped); order.append("over") }
        standing.started()
        try server.start()
        #expect(await until { order.last == "over" })
        #expect(order == ["heard", "over"])
        #expect(standing.server == .ended("another server is using the records' folder"))
    }

    @Test func aServerThatIsStoppedIsOverAndSaidToBeStopped() async throws {
        let scratch = try Scratch()
        let server = Server(program: try scratch.program("echo up; exec sleep 600"), records: scratch.folder, home: "/h")
        let heard = Heard()
        heard.of(server)
        try server.start()
        #expect(await until { heard.lines.count == 1 })
        let began = Date()
        server.stop()
        #expect(Date().timeIntervalSince(began) < 5)
        #expect(await until { heard.over == [true] })
        // And it starts again, heard anew.
        try server.start()
        #expect(await until { heard.lines.count == 2 })
        server.stop()
        #expect(await until { heard.over == [true, true] })
    }

    @Test func aServerThatDoesNotEndWhenAskedIsEnded() async throws {
        let scratch = try Scratch()
        let server = Server(program: try scratch.program("trap '' TERM; echo up; while :; do sleep 1; done"), records: scratch.folder, home: "/h", patience: 0.5)
        let heard = Heard()
        heard.of(server)
        try server.start()
        #expect(await until { heard.lines.count == 1 })
        server.stop()
        #expect(await until { heard.over == [true] })
    }

    @Test func aProgramThatIsNotThereIsSaidAtOnce() throws {
        let scratch = try Scratch()
        let server = Server(program: scratch.folder.appendingPathComponent("nothing"), records: scratch.folder, home: "/h")
        #expect(throws: (any Error).self) { try server.start() }
        #expect(!server.runs)
    }
}

/// A program of the test's own that stays: a copy of the system's `sleep`,
/// so that it runs from a file nobody else runs from.
func stays(_ scratch: Scratch, _ name: String) throws -> (URL, Process) {
    let file = scratch.folder.appendingPathComponent(name)
    try FileManager.default.copyItem(at: URL(fileURLWithPath: "/bin/sleep"), to: file)
    let process = Process()
    process.executableURL = file
    process.arguments = ["600"]
    try process.run()
    return (file, process)
}

@Test func aServerLeftBehindIsEndedAndNothingElseIs() async throws {
    let scratch = try Scratch()
    let (mine, left) = try stays(scratch, "ecran-server-test")
    let (other, bystander) = try stays(scratch, "somebody-elses")
    defer { bystander.terminate() }
    #expect(Left.running(mine) == [left.processIdentifier])
    #expect(Left.running(other) == [bystander.processIdentifier])

    #expect(Left.end(mine) == 1)
    left.waitUntilExit()
    #expect(Left.running(mine).isEmpty)
    #expect(bystander.isRunning)
    // Nothing left behind: nothing is done.
    #expect(Left.end(mine) == 0)
    #expect(Left.end(scratch.folder.appendingPathComponent("was-never-there")) == 0)
    #expect(bystander.isRunning)
}

@Test func theRecordsAndTheLinesAreUnderTheHomeForItsOwnerAlone() throws {
    let scratch = try Scratch()
    let places = Places(home: scratch.folder)
    #expect(places.records.path == scratch.folder.path + "/Library/Application Support/Ecran Server/records")
    #expect(places.log.path == scratch.folder.path + "/Library/Logs/Ecran Server/server.log")
    try places.make()
    try places.make()
    for folder in [places.records, places.log.deletingLastPathComponent()] {
        let mode = try FileManager.default.attributesOfItem(atPath: folder.path)[.posixPermissions] as? Int
        #expect(mode == 0o700)
    }
}

@Test func whatIsKeptHasNoWordAndAnEnd() throws {
    let scratch = try Scratch()
    let file = scratch.folder.appendingPathComponent("server.log")
    let written = Written(at: file)
    written.begin()
    var reading = Reading()
    for line in reading.take(try said("first-start.txt") + (try said("listens.txt"))) { written.keep(line) }
    let kept = String(decoding: try Data(contentsOf: file), as: UTF8.self)
    #expect(kept.contains("This server has no owner yet"))
    #expect(kept.contains("listens on"))
    #expect(kept.contains(Reading.wordWritten))
    #expect(!kept.contains("ABCD") && !kept.contains("6723"))
    #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)

    // It does not grow without end, and says once that there was more.
    let line = String(repeating: "x", count: 1023)
    for _ in 0..<2000 { written.keep(line) }
    let size = try Data(contentsOf: file).count
    #expect(size <= Written.most + Written.full.utf8.count)
    #expect(String(decoding: try Data(contentsOf: file), as: UTF8.self).components(separatedBy: Written.full).count == 2)

    // A start begins the file anew.
    written.begin()
    written.keep("after")
    #expect(String(decoding: try Data(contentsOf: file), as: UTF8.self) == "after\n")
}
