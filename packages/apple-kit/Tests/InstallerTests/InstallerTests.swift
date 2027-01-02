#if os(macOS)
import CryptoKit
import Foundation
import Testing
@testable import Installer
@testable import Releases

/// An app put together for the test, with one program in it and an
/// installer in its place; signed by nobody unless a test signs it.
/// **Nothing in it is ever run**: the system's gate judges what is started
/// from inside an app, and says on the screen of whoever uses the Mac that
/// an app put together like this is damaged.
func anApp(in folder: URL, named name: String = Install.app, identifier: String = "live.example.app", version: String? = nil) throws -> URL {
    let app = folder.appendingPathComponent(name, isDirectory: true)
    func bundle(_ at: URL, program: String, identifier: String, kind: String) throws {
        let programs = at.appendingPathComponent("Contents/MacOS", isDirectory: true)
        try FileManager.default.createDirectory(at: programs, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: programs.appendingPathComponent(program))
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict>
        <key>CFBundleExecutable</key><string>\(program)</string>
        <key>CFBundleIdentifier</key><string>\(identifier)</string>
        <key>CFBundlePackageType</key><string>\(kind)</string>
        \(version.map { "<key>EcranVersion</key><string>\($0)</string>" } ?? "")
        </dict></plist>
        """
        try Data(plist.utf8).write(to: at.appendingPathComponent("Contents/Info.plist"))
    }
    try bundle(app, program: "Ecran", identifier: identifier, kind: "APPL")
    try bundle(app.appendingPathComponent(Install.service, isDirectory: true), program: Install.program, identifier: identifier + Install.ending, kind: "XPC!")
    return app
}

/// Signed with no identity, from the inside out, as a build is that
/// nobody signed.
func signedByNobody(_ app: URL) {
    let codesign = URL(fileURLWithPath: "/usr/bin/codesign")
    #expect(Bringing.run(codesign, ["--force", "--sign", "-", app.appendingPathComponent(Install.service).path]))
    #expect(Bringing.run(codesign, ["--force", "--sign", "-", app.path]))
}

func aFolder() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ecran-installer-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
}

func identifier(of app: URL) -> String? {
    guard let data = try? Data(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
          let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { return nil }
    return plist["CFBundleIdentifier"] as? String
}

func line(of file: URL, named name: String = "ecran-0.2.0-macos.dmg") throws -> ReleaseFile {
    let bytes = try Data(contentsOf: file)
    return ReleaseFile(name: name, size: Int64(bytes.count), sha256: SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined())
}

// MARK: - What the installer finds of its app

@Test func theInstallerFindsItsAppAndItsVersionItself() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let app = try anApp(in: folder, version: "0.1.0-beta.4")
    #expect(Installed.app(ofInstaller: app.appendingPathComponent(Install.service, isDirectory: true)).path == app.standardizedFileURL.path)
    #expect(Installed.version(of: app).description == "0.1.0-beta.4")
    // An app that says no version, or words that are none, is no release.
    #expect(Installed.version(of: try anApp(in: try aFolder())).isNone)
    #expect(Installed.version(of: try anApp(in: try aFolder(), version: "0.1")).isNone)
    #expect(Installed.version(of: folder).isNone)

    let spot = Install.Spot.read(app: app)
    #expect(spot.canBeChanged && !spot.onADiskThatIsOnlyRead)
    #expect(Install.canReplaceItself(spot))
    // A folder that takes no writing.
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
    #expect(!Install.canReplaceItself(.read(app: app)))
}

// MARK: - Who signed it

@Test func anAppIsHeldOnlyWhereTheSystemSaysItsSignatureMeetsTheRequirement() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let app = try anApp(in: folder)
    let installer = app.appendingPathComponent(Install.service, isDirectory: true)
    let developerID = try #require(Install.requirement(team: "ABCDE12345", identifier: "live.example.app"))
    // Signed by nobody: held to nothing.
    #expect(!AppSignature.holds(app, to: "identifier \"live.example.app\""))
    #expect(!AppSignature.holds(app, to: developerID))

    // Signed with no identity: the system reads it, and it is no Developer
    // ID's of any team.
    signedByNobody(app)
    #expect(AppSignature.holds(app, to: "identifier \"live.example.app\""))
    #expect(AppSignature.holds(installer, to: "identifier \"live.example.app.installer\""))
    #expect(!AppSignature.holds(app, to: "identifier \"live.example.other\""))
    #expect(!AppSignature.holds(installer, to: "identifier \"live.example.app\""))
    #expect(!AppSignature.holds(app, to: developerID))
    // Words that are no requirement hold nothing.
    #expect(!AppSignature.holds(app, to: "whatever stands here"))

    // The installer in it changed after the app was signed: the app is
    // held to nothing, since what it holds is part of what was signed.
    let program = installer.appendingPathComponent("Contents/MacOS/\(Install.program)")
    var bytes = try Data(contentsOf: program)
    bytes[bytes.count / 2] ^= 0xFF
    try bytes.write(to: program)
    #expect(!AppSignature.holds(app, to: "identifier \"live.example.app\""))
    #expect(!AppSignature.holds(installer, to: "identifier \"live.example.app.installer\""))
    // And a folder that is no app.
    #expect(!AppSignature.holds(folder, to: "identifier \"live.example.app\""))
}

// MARK: - The image's bytes

@Test func theBytesHandedOverAreCopiedOnlyWhereTheyAreTheListsLine() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = folder.appendingPathComponent("image.dmg")
    // More than one read's worth, so that a copy is made in parts.
    let bytes = Data((0..<(3 << 20) + 17).map { UInt8(truncatingIfNeeded: $0 &* 31) })
    try bytes.write(to: file)
    let good = try line(of: file)
    var copies = 0
    func take(_ line: ReleaseFile, from: URL = file) throws(NotInstalled) -> Data? {
        copies += 1
        let copy = folder.appendingPathComponent("copy-\(copies)")
        guard let handle = FileHandle(forReadingAtPath: from.path) else { return nil }
        defer { try? handle.close() }
        // Whoever handed the file over has read from it: the copy begins
        // at the file's beginning all the same.
        _ = try? handle.read(upToCount: 100)
        try Bringing.take(handle, of: line, into: copy)
        return try? Data(contentsOf: copy)
    }
    #expect(try take(good) == bytes)

    // Another hash, a size that is not the file's: one byte more, one less.
    #expect(throws: NotInstalled.notTheImage) { try take(ReleaseFile(name: good.name, size: good.size, sha256: String(repeating: "0", count: 64))) }
    #expect(throws: NotInstalled.notTheImage) { try take(ReleaseFile(name: good.name, size: good.size - 1, sha256: good.sha256)) }
    #expect(throws: NotInstalled.notTheImage) { try take(ReleaseFile(name: good.name, size: good.size + 1, sha256: good.sha256)) }
    // One byte changed.
    var changed = bytes
    changed[changed.count - 1] ^= 1
    let other = folder.appendingPathComponent("changed.dmg")
    try changed.write(to: other)
    #expect(throws: NotInstalled.notTheImage) { try take(good, from: other) }
    // No file at all: a pipe has no size, and is not read until it ends.
    let pipe = Pipe()
    #expect(throws: NotInstalled.notTheImage) { try Bringing.take(pipe.fileHandleForReading, of: good, into: folder.appendingPathComponent("from-a-pipe")) }
    // A folder.
    let opened = FileHandle(fileDescriptor: open(folder.path, O_RDONLY), closeOnDealloc: true)
    #expect(throws: NotInstalled.notTheImage) { try Bringing.take(opened, of: good, into: folder.appendingPathComponent("from-a-folder")) }
    // The copy takes no file's place.
    let there = folder.appendingPathComponent("there")
    try Data("kept".utf8).write(to: there)
    let handle = try #require(FileHandle(forReadingAtPath: file.path))
    #expect(throws: NotInstalled.notOpened) { try Bringing.take(handle, of: good, into: there) }
    #expect(try Data(contentsOf: there) == Data("kept".utf8))
}

// MARK: - The word `install`

@Test func theNewerAppIsPutInTheOldOnesPlaceAndNothingIsLeftOver() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let installed = try anApp(in: folder, identifier: "the.old")
    let coming = try anApp(in: folder, named: Install.coming, identifier: "the.new")
    #expect(Swap.exchange(installed: installed, coming: coming))
    #expect(identifier(of: installed) == "the.new")
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [Install.app])

    // Nothing comes: the installed app stays as it is.
    #expect(!Swap.exchange(installed: installed, coming: coming))
    #expect(identifier(of: installed) == "the.new")

    // What comes is a link and no app: nothing is moved, whatever it leads to.
    let elsewhere = try anApp(in: try aFolder(), identifier: "somebody.elses")
    defer { try? FileManager.default.removeItem(at: elsewhere.deletingLastPathComponent()) }
    try FileManager.default.createSymbolicLink(at: coming, withDestinationURL: elsewhere)
    #expect(!Swap.exchange(installed: installed, coming: coming))
    #expect(identifier(of: installed) == "the.new")
    #expect(identifier(of: elsewhere) == "somebody.elses")

    // One left over from a try that was cut is taken away by the next.
    try FileManager.default.removeItem(at: coming)
    _ = try anApp(in: folder, named: Install.going, identifier: "left.over")
    let again = try anApp(in: folder, named: Install.coming, identifier: "the.newest")
    #expect(Swap.exchange(installed: installed, coming: again))
    #expect(identifier(of: installed) == "the.newest")
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [Install.app])
}

func ended() throws -> Int32 {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/true")
    try process.run()
    process.waitUntilExit()
    return process.processIdentifier
}

@Test func theNewerAppWaitsForTheProgramThatAskedToEndAndMovesNothingWhileItRuns() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let installed = try anApp(in: folder, identifier: "the.old")
    let coming = try anApp(in: folder, named: Install.coming, identifier: "the.new")

    // The program that runs is this test's own: it does not end, so the
    // old app stays, what came is taken away, and nothing is to be opened.
    let runs = try #require(Install.Asked(arguments: ["install", installed.path, String(getpid()), "open"], runsFrom: coming))
    #expect(Swap.take(runs, from: coming, within: 0.3) == nil)
    #expect(identifier(of: installed) == "the.old")
    #expect(!FileManager.default.fileExists(atPath: coming.path))

    // A program that has ended: the newer app takes the place.
    let again = try anApp(in: folder, named: Install.coming, identifier: "the.new")
    let over = try #require(Install.Asked(arguments: ["install", installed.path, String(try ended()), "open"], runsFrom: again))
    #expect(Swap.take(over, from: again, within: 5)?.path == installed.standardizedFileURL.path)
    #expect(identifier(of: installed) == "the.new")
}

/// Ecran opened twice, or by somebody else who is signed in to the Mac:
/// the one that asked has ended and another still runs from the app.
@Test func anAppIsNotTakenFromUnderAProgramThatStillRunsFromIt() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let installed = try anApp(in: folder, identifier: "the.old")
    let coming = try anApp(in: folder, named: Install.coming, identifier: "the.new")
    let asked = try #require(Install.Asked(arguments: ["install", installed.path, String(try ended()), "open"], runsFrom: coming))
    // What stands there is the old app, which is what is opened again.
    var askedOf: [String] = []
    let stands = Swap.take(asked, from: coming, within: 5, then: 0.3) { app in
        askedOf.append(app.path)
        return [4321]
    }
    #expect(stands?.path == installed.standardizedFileURL.path)
    #expect(Set(askedOf) == [installed.standardizedFileURL.path])
    #expect(identifier(of: installed) == "the.old")
    #expect(!FileManager.default.fileExists(atPath: coming.path))

    // Once it has ended, within the time it is given, the place is taken.
    let again = try anApp(in: folder, named: Install.coming, identifier: "the.new")
    var asks = 0
    let then = Swap.take(asked, from: again, within: 5, then: 10) { _ in
        asks += 1
        return asks < 4 ? [4321] : []
    }
    #expect(then?.path == installed.standardizedFileURL.path)
    #expect(identifier(of: installed) == "the.new")
}

/// The system says where every program runs from: one that runs from
/// inside a folder is found there, and under no other.
@Test func theProgramsThatRunFromInsideAFolderAreFound() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let inside = folder.appendingPathComponent("a folder/of programs", isDirectory: true)
    try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
    let program = inside.appendingPathComponent("waits")
    try FileManager.default.copyItem(at: URL(fileURLWithPath: "/bin/sleep"), to: program)
    let other = Process()
    other.executableURL = program
    other.arguments = ["30"]
    try other.run()
    defer { other.terminate() }
    #expect(Swap.running(from: folder.appendingPathComponent("a folder", isDirectory: true)) == [other.processIdentifier])
    #expect(Swap.running(from: inside) == [other.processIdentifier])
    // A folder whose name only begins the same, and one that is not there.
    try FileManager.default.createDirectory(at: folder.appendingPathComponent("a fold", isDirectory: true), withIntermediateDirectories: true)
    #expect(Swap.running(from: folder.appendingPathComponent("a fold", isDirectory: true)).isEmpty)
    #expect(Swap.running(from: folder.appendingPathComponent("not there", isDirectory: true)).isEmpty)
    // This test's own program is left out.
    #expect(!Swap.running(from: URL(fileURLWithPath: "/")).contains(getpid()))
    other.terminate()
    other.waitUntilExit()
    #expect(Swap.running(from: inside).isEmpty)
}

// MARK: - The image, opened

/// The whole of it but the app's end: an image made by the system's own
/// tool is handed over as an open file, copied as it is held to its line,
/// and opened; the app in it is left beside the installed one only where
/// it and the installer in it are held.
@Test func theAppInAnImageIsLeftBesideTheInstalledOneOnlyWhereItIsHeld() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let made = folder.appendingPathComponent("made", isDirectory: true)
    try FileManager.default.createDirectory(at: made, withIntermediateDirectories: true)
    let newer = try anApp(in: made, identifier: "the.new")
    signedByNobody(newer)
    let image = folder.appendingPathComponent("ecran-0.2.0-macos.dmg")
    #expect(Bringing.run(Bringing.hdiutil, ["create", "-quiet", "-volname", "Ecran", "-srcfolder", made.path, "-format", "UDZO", "-fs", "HFS+", image.path]))
    let listed = try line(of: image)

    let home = folder.appendingPathComponent("home", isDirectory: true)
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    let installed = try anApp(in: home, identifier: "the.old")
    let plan = Install.Plan(installed: installed, runs: getpid(), opens: false)
    let mounted = { try FileManager.default.contentsOfDirectory(atPath: FileManager.default.temporaryDirectory.path).filter { $0.hasPrefix("ecran-image-") } }
    func bring(_ line: ReleaseFile = listed, app: String = "identifier \"the.new\"", installer: String = "identifier \"the.new.installer\"") throws(NotInstalled) {
        guard let handle = FileHandle(forReadingAtPath: image.path) else { throw .notOpened }
        defer { try? handle.close() }
        try Bringing.bring(image: handle, of: line, beside: plan, app: app, installer: installer)
    }

    // Bytes that are not the line's are not opened at all.
    #expect(throws: NotInstalled.notTheImage) { try bring(ReleaseFile(name: listed.name, size: listed.size, sha256: String(repeating: "0", count: 64))) }
    // The app is not the one asked for; or the installer in it is not.
    #expect(throws: NotInstalled.notSignedAsThisOne) { try bring(app: "identifier \"another.app\"") }
    #expect(throws: NotInstalled.notSignedAsThisOne) { try bring(installer: "identifier \"another.installer\"") }
    // No Developer ID's, of any team: what a release's older app asks.
    #expect(throws: NotInstalled.notSignedAsThisOne) {
        try bring(app: try #require(Install.requirement(team: "ABCDE12345", identifier: "the.new")))
    }
    #expect(identifier(of: installed) == "the.old")
    #expect(!FileManager.default.fileExists(atPath: plan.coming.path))

    // Held: it stands beside the installed one, which is as it was, and
    // nothing of the image is left open or kept.
    try bring()
    #expect(identifier(of: plan.coming) == "the.new")
    #expect(identifier(of: installed) == "the.old")
    #expect(FileManager.default.isExecutableFile(atPath: plan.program.path))
    #expect(try mounted().isEmpty)

    // A file of the line's own bytes that is no image is not opened.
    let junk = folder.appendingPathComponent("junk.dmg")
    try Data("no image".utf8).write(to: junk)
    let handle = try #require(FileHandle(forReadingAtPath: junk.path))
    #expect(throws: NotInstalled.notOpened) {
        try Bringing.bring(image: handle, of: try line(of: junk), beside: plan, app: "identifier \"the.new\"", installer: "identifier \"the.new.installer\"")
    }

    // An image with no app of the app's name in it.
    let empty = folder.appendingPathComponent("empty", isDirectory: true)
    try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
    try Data("words".utf8).write(to: empty.appendingPathComponent("README.txt"))
    let without = folder.appendingPathComponent("without.dmg")
    #expect(Bringing.run(Bringing.hdiutil, ["create", "-quiet", "-volname", "Ecran", "-srcfolder", empty.path, "-format", "UDZO", "-fs", "HFS+", without.path]))
    let none = try #require(FileHandle(forReadingAtPath: without.path))
    #expect(throws: NotInstalled.noAppInIt) {
        try Bringing.bring(image: none, of: try line(of: without), beside: plan, app: "identifier \"the.new\"", installer: "identifier \"the.new.installer\"")
    }
    #expect(try mounted().isEmpty)
}

/// A program is started in a session of its own, with its words and
/// nothing of this program's.
@Test func aProgramIsStartedApartWithItsWordsAndNothingElse() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    // A script that writes what it was started with.
    let said = folder.appendingPathComponent("said.txt")
    let script = folder.appendingPathComponent("says")
    let text = "#!/bin/sh\n{ echo \"$@\"; /usr/bin/env; echo \"session $(/bin/ps -o pgid= -p $$ | /usr/bin/tr -d ' ') of $$\"; } > '\(said.path)'\n"
    try Data(text.utf8).write(to: script)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
    #expect(Bringing.start(script, ["install", "/Applications/Ecran.app", "4321", "leave"]))
    var written = ""
    for _ in 0..<100 where !written.contains("session") {
        usleep(50_000)
        written = (try? String(contentsOf: said, encoding: .utf8)) ?? ""
    }
    let lines = written.split(separator: "\n").map(String.init)
    #expect(lines.first == "install /Applications/Ecran.app 4321 leave")
    // The shell's own, and nothing of whoever started it.
    #expect(lines.count >= 2 && lines.dropFirst().dropLast().allSatisfy { $0.hasPrefix("PWD=") || $0.hasPrefix("SHLVL=") || $0.hasPrefix("_=") || $0.hasPrefix("OLDPWD=") }, "\(lines)")
    // A session of its own: the program leads its own group, which a
    // child of this one would not.
    let last = (lines.last ?? "").split(separator: " ").map(String.init)
    #expect(last.count == 4 && last[1] == last[3] && last[1] != String(getpgrp()), "\(lines.last ?? "")")
}

/// Where the newer app has no installer to start, nothing is started, and
/// what came is taken away.
@Test func aNewerAppWhoseInstallerIsNotThereIsTakenAway() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let installed = try anApp(in: folder, identifier: "the.old")
    let plan = Install.Plan(installed: installed, runs: getpid(), opens: false)
    _ = try anApp(in: folder, named: Install.coming, identifier: "the.new")
    try FileManager.default.removeItem(at: plan.program)
    #expect(throws: NotInstalled.notStarted) { try Bringing.start(plan) }
    #expect(!FileManager.default.fileExists(atPath: plan.coming.path))
    #expect(identifier(of: installed) == "the.old")
}
#endif
