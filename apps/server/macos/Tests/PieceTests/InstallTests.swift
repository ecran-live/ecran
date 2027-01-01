import Foundation
import Testing
@testable import Piece

// MARK: - What the server says

@Test func aFetchedVersionAndTheWordToInstallAreReadAsTheServerWritesThem() throws {
    #expect(read(try said("fetched.txt")).map(\.said) == [.fetched("0.2.0")])
    #expect(read(try said("install.txt")).map(\.said) == [.install("0.2.0")])
    // A line that is nearly one is a line.
    for nearly in [
        "2026/01/31 12:00:00 version 0.2.0 of the server is fetched, and can be installed\n",
        "2026/01/31 12:00:00 version ../0.2.0 of the server is fetched, and can be installed; this one is 0.1.0\n",
        "version 0.2.0 of the server is to be installed now; this one is 0.1.0\n",
        "2026/01/31 12:00:00 version 0.2.0 of the server is to be installed soon; this one is 0.1.0\n",
    ] {
        #expect(read(Data(nearly.utf8)).map(\.said) == [.line])
    }
}

// MARK: - A version

@Test func versionsAreOrderedAsTheProjectOrdersThem() {
    let order = ["0.1.0-beta.1", "0.1.0-beta.2", "0.1.0-beta.10", "0.1.0", "0.1.1-beta.1", "0.2.0", "0.10.0", "1.0.0-beta.1"]
    for (i, one) in order.enumerated() {
        for (j, other) in order.enumerated() {
            #expect(Install.Version(one)!.isAfter(Install.Version(other)!) == (i > j), "\(one) after \(other)")
        }
    }
    for none in ["", "0.1", "0.1.0-rc.1", "0.1.0-beta.0", "0.1.0-beta.", "v0.1.0", "0.1.0 "] {
        #expect(Install.Version(none) == nil, "\(none)")
    }
    #expect(Install.Version("0.0.0")!.isNone)
}

// MARK: - Where the app is

@Test func theAppReplacesItselfOnlyWhereItsPersonCanChangeIt() {
    func spot(_ app: String, changed: Bool = true, onlyRead: Bool = false) -> Install.Spot {
        Install.Spot(app: app, canBeChanged: changed, onADiskThatIsOnlyRead: onlyRead)
    }
    #expect(Install.canReplaceItself(spot("/Applications/Ecran Server.app")))
    #expect(Install.canReplaceItself(spot("/Users/somebody/Applications/Ecran Server.app")))
    // A folder its person cannot change.
    #expect(!Install.canReplaceItself(spot("/Applications/Ecran Server.app", changed: false)))
    // Opened from its image.
    #expect(!Install.canReplaceItself(spot("/Volumes/Ecran Server/Ecran Server.app", onlyRead: true)))
    // The copy the system runs of an app that was never moved by hand.
    #expect(!Install.canReplaceItself(spot("/private/var/folders/ab/T/AppTranslocation/1234/d/Ecran Server.app")))
    // No app by its name: a program built from the source.
    #expect(!Install.canReplaceItself(spot("/Users/somebody/ecran/.build/debug")))
    #expect(!Install.canReplaceItself(spot("/Applications/Another.app")))
    #expect(!Install.canReplaceItself(spot("Ecran Server.app")))
}

@Test func theServerIsToldWhatInstallsOnlyByAReleaseThatSomebodySigned() {
    let can = Install.Spot(app: "/Applications/Ecran Server.app", canBeChanged: true, onADiskThatIsOnlyRead: false)
    let cannot = Install.Spot(app: "/Volumes/Ecran Server/Ecran Server.app", canBeChanged: false, onADiskThatIsOnlyRead: true)
    #expect(Install.told(own: "0.1.0-beta.3", signed: true, spot: can) == "image")
    #expect(Install.told(own: "0.1.0", signed: true, spot: cannot) == "hand")
    // No release, or signed by nobody: the server is told nothing, and
    // fetches nothing.
    #expect(Install.told(own: "0.0.0", signed: true, spot: can) == nil)
    #expect(Install.told(own: "not a version", signed: true, spot: can) == nil)
    #expect(Install.told(own: "0.1.0", signed: false, spot: can) == nil)

    let told = Server.environment(records: URL(fileURLWithPath: "/records"), home: "/Users/somebody", installedBy: "image")
    #expect(told == ["ECRAN_DATA_DIR": "/records", "HOME": "/Users/somebody", "ECRAN_INSTALLED_BY": "image"])
    #expect(Server.environment(records: URL(fileURLWithPath: "/records"), home: "/Users/somebody") == ["ECRAN_DATA_DIR": "/records", "HOME": "/Users/somebody"])
}

// MARK: - The image

@Test func theImageIsTheFileTheAppNamesItselfAndOnlyOfANewerVersion() {
    let places = Places(home: URL(fileURLWithPath: "/Users/somebody"))
    let image = Install.image(in: places, newer: "0.2.0-beta.3", own: "0.1.0")
    #expect(image?.path == "/Users/somebody/Library/Application Support/Ecran Server/records/updates/ecran-server-0.2.0-beta.3-macos.dmg")
    #expect(Install.image(in: places, newer: "0.1.0", own: "0.1.0") == nil)
    #expect(Install.image(in: places, newer: "0.1.0-beta.9", own: "0.1.0") == nil)
    #expect(Install.image(in: places, newer: "0.2.0", own: "0.0.0") == nil)
    #expect(Install.image(in: places, newer: "../../0.2.0", own: "0.1.0") == nil)
    #expect(Install.image(in: places, newer: "0.2.0", own: "somebody's own") == nil)
}

@Test func onlyAVersionAfterTheAppsOwnIsOfferedAndOnlyWhereTheAppInstalls() {
    var standing = Standing()
    standing.own = "0.1.0"
    standing.started()
    standing.heard(.listens)
    // The app does not install where it is: the server's line offers nothing.
    standing.heard(.fetched("0.2.0"))
    #expect(standing.fetched == nil)
    #expect(!does(standing).contains(.install))

    standing.installsHere = true
    standing.heard(.fetched("0.1.0"))
    standing.heard(.fetched("0.0.9"))
    #expect(standing.fetched == nil)
    standing.heard(.fetched("0.2.0"))
    #expect(standing.fetched == "0.2.0")
    #expect(titles(standing).contains("Install version 0.2.0 and restart"))
    #expect(does(standing).contains(.install))
    #expect(standing.mayInstall("0.2.0"))
    #expect(!standing.mayInstall("0.3.0"))

    // A server that is not running installs nothing; started again, it
    // says anew what it fetched.
    standing.over(stopped: true)
    #expect(!does(standing).contains(.install))
    #expect(!standing.mayInstall("0.2.0"))
    standing.started()
    #expect(standing.fetched == nil)

    // A try that came to nothing is said, in a line that does nothing.
    standing.notInstalled = NotInstalled.notTheProjects.said
    #expect(titles(standing).contains { $0.hasPrefix("Not installed: the system does not say") })
}

// MARK: - Who signed it

@Test func theRequirementNamesTheTeamAndTheIdentifierAndNothingElseOfTheirs() {
    let wanted = Install.requirement(team: "ABCDE12345", identifier: "live.example.server")
    #expect(wanted == "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"ABCDE12345\" and identifier \"live.example.server\"")
    // A team or an identifier that could write words of its own into it.
    for (team, identifier) in [
        ("ABCDE1234", "live.example.server"), ("ABCDE123456", "live.example.server"), ("abcde12345", "live.example.server"),
        ("ABCDE\"2345", "live.example.server"), ("ABCDE12345", ""), ("ABCDE12345", "live.example\" or anchor apple"),
        ("ABCDE12345", "live example"),
    ] {
        #expect(Install.requirement(team: team, identifier: identifier) == nil, "\(team) \(identifier)")
    }
}

/// A release's app is held, as it is signed, to the very words the app
/// holds a newer one to: the script writes them a shell's way.
@Test func theReleasesScriptHoldsAnAppToTheSameRequirement() throws {
    let script = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("tools/release.sh")
    let text = String(decoding: try Data(contentsOf: script), as: UTF8.self)
    let wanted = Install.requirementText(team: "$team", identifier: "$prefix.server").replacingOccurrences(of: "\"", with: "\\\"")
    #expect(text.contains("-R=\"\(wanted)\""))
}

/// An app put together for the test, with one program in it; signed by
/// nobody unless `sign` says as what.
func anApp(in folder: URL, named name: String = Install.app, identifier: String = "live.example.server") throws -> URL {
    let app = folder.appendingPathComponent(name, isDirectory: true)
    let programs = app.appendingPathComponent("Contents/MacOS", isDirectory: true)
    try FileManager.default.createDirectory(at: programs, withIntermediateDirectories: true)
    try FileManager.default.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: programs.appendingPathComponent(Places.name))
    let plist = """
    <?xml version="1.0" encoding="UTF-8"?>
    <plist version="1.0"><dict>
    <key>CFBundleExecutable</key><string>\(Places.name)</string>
    <key>CFBundleIdentifier</key><string>\(identifier)</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    </dict></plist>
    """
    try Data(plist.utf8).write(to: app.appendingPathComponent("Contents/Info.plist"))
    return app
}

func aFolder() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ecran-piece-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
}

@Test func anAppIsHeldOnlyWhereTheSystemSaysItsSignatureMeetsTheRequirement() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let app = try anApp(in: folder)
    let developerID = Install.requirement(team: "ABCDE12345", identifier: "live.example.server")!
    // Signed by nobody: held to nothing.
    #expect(!Signed.holds(app, to: "identifier \"live.example.server\""))
    #expect(!Signed.holds(app, to: developerID))

    // Signed with no identity, as a build is that nobody signed: the
    // system reads it, and it is no Developer ID's of any team.
    #expect(Installing.run(URL(fileURLWithPath: "/usr/bin/codesign"), ["--force", "--sign", "-", app.path]))
    #expect(Signed.holds(app, to: "identifier \"live.example.server\""))
    #expect(!Signed.holds(app, to: "identifier \"live.example.other\""))
    #expect(!Signed.holds(app, to: developerID))
    // Words that are no requirement hold nothing.
    #expect(!Signed.holds(app, to: "whatever stands here"))

    // A program changed after it was signed is held to nothing.
    let program = app.appendingPathComponent("Contents/MacOS/\(Places.name)")
    var bytes = try Data(contentsOf: program)
    bytes[bytes.count / 2] ^= 0xFF
    try bytes.write(to: program)
    #expect(!Signed.holds(app, to: "identifier \"live.example.server\""))
    // And a folder that is no app.
    #expect(!Signed.holds(folder, to: "identifier \"live.example.server\""))
}

// MARK: - The word `install`

@Test func theWordTakesThePlaceOfAnAppBesideItAndOfNothingElse() {
    let plan = Install.Plan(installed: URL(fileURLWithPath: "/Applications/Ecran Server.app", isDirectory: true), runs: 4321)
    #expect(plan.coming.path == "/Applications/.Ecran Server (coming).app")
    #expect(plan.program.path == "/Applications/.Ecran Server (coming).app/Contents/MacOS/Ecran Server")
    #expect(plan.arguments == ["install", "/Applications/Ecran Server.app", "4321"])

    let asked = Install.Asked(arguments: plan.arguments, runsFrom: plan.coming)
    #expect(asked?.installed.path == "/Applications/Ecran Server.app")
    #expect(asked?.ends == 4321)

    let mine = plan.coming
    for (what, words, from) in [
        ("an app that is opened", [String](), mine),
        ("another word", ["uninstall", "/Applications/Ecran Server.app", "4321"], mine),
        ("no program to wait for", ["install", "/Applications/Ecran Server.app"], mine),
        ("a program that is none", ["install", "/Applications/Ecran Server.app", "0"], mine),
        ("the first program of all", ["install", "/Applications/Ecran Server.app", "1"], mine),
        ("a number that is none", ["install", "/Applications/Ecran Server.app", "4321x"], mine),
        ("an app of another name", ["install", "/Applications/Safari.app", "4321"], mine),
        ("an app in another folder", ["install", "/Users/somebody/Applications/Ecran Server.app", "4321"], mine),
        ("a path that is not whole", ["install", "Ecran Server.app", "4321"], mine),
        ("a word more", ["install", "/Applications/Ecran Server.app", "4321", "more"], mine),
        ("started from the installed app itself", plan.arguments, URL(fileURLWithPath: "/Applications/Ecran Server.app", isDirectory: true)),
        ("started from the image", plan.arguments, URL(fileURLWithPath: "/Volumes/Ecran Server/Ecran Server.app", isDirectory: true)),
    ] {
        #expect(Install.Asked(arguments: words, runsFrom: from) == nil, "\(what)")
    }
}

/// What a folder holds of the test's apps: each by the identifier it was
/// made with.
func identifier(of app: URL) -> String? {
    guard let data = try? Data(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
          let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { return nil }
    return plist["CFBundleIdentifier"] as? String
}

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

@Test func theNewerAppWaitsForTheOldProgramToEndAndMovesNothingWhileItRuns() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let installed = try anApp(in: folder, identifier: "the.old")
    let coming = try anApp(in: folder, named: Install.coming, identifier: "the.new")

    // The program that runs is this test's own: it does not end, so the
    // old app stays and what came is taken away.
    let runs = Install.Asked(arguments: ["install", installed.path, String(getpid())], runsFrom: coming)!
    #expect(Swap.take(runs, from: coming, within: 0.3) == nil)
    #expect(identifier(of: installed) == "the.old")
    #expect(!FileManager.default.fileExists(atPath: coming.path))

    // A program that has ended: the newer app takes the place.
    let ended = Process()
    ended.executableURL = URL(fileURLWithPath: "/usr/bin/true")
    try ended.run()
    ended.waitUntilExit()
    let again = try anApp(in: folder, named: Install.coming, identifier: "the.new")
    let over = Install.Asked(arguments: ["install", installed.path, String(ended.processIdentifier)], runsFrom: again)!
    #expect(Swap.take(over, from: again, within: 5)?.path == installed.standardizedFileURL.path)
    #expect(identifier(of: installed) == "the.new")
}

// MARK: - The image, opened

@Test func anImageThatIsNotThereOrHasNoAppBringsNothing() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let installed = try anApp(in: folder, identifier: "the.old")
    let plan = Install.Plan(installed: installed, runs: getpid())
    #expect(throws: NotInstalled.noImage) {
        try Installing.bring(image: folder.appendingPathComponent("not-there.dmg"), beside: plan, requirement: "identifier \"the.new\"")
    }
    // A file that is no image is not opened.
    let junk = folder.appendingPathComponent("junk.dmg")
    try Data("no image".utf8).write(to: junk)
    #expect(throws: NotInstalled.notOpened) {
        try Installing.bring(image: junk, beside: plan, requirement: "identifier \"the.new\"")
    }
    #expect(identifier(of: installed) == "the.old")
    #expect(!FileManager.default.fileExists(atPath: plan.coming.path))
}

/// The whole of it but the program's end: an image made by the system's own
/// tool, with an app in it that nobody signed for a team, is opened, and
/// the app is not left beside the installed one, since it is not held; one
/// that meets what is asked of it is left there, ready to take the place.
@Test func theAppInAnImageIsLeftBesideTheInstalledOneOnlyWhereItIsHeld() throws {
    let folder = try aFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let made = folder.appendingPathComponent("made", isDirectory: true)
    try FileManager.default.createDirectory(at: made, withIntermediateDirectories: true)
    let newer = try anApp(in: made, identifier: "the.new")
    #expect(Installing.run(URL(fileURLWithPath: "/usr/bin/codesign"), ["--force", "--sign", "-", newer.path]))
    let image = folder.appendingPathComponent("ecran-server-0.2.0-macos.dmg")
    #expect(Installing.run(Installing.hdiutil, ["create", "-quiet", "-volname", "Ecran Server", "-srcfolder", made.path, "-format", "UDZO", "-fs", "HFS+", image.path]))

    let home = folder.appendingPathComponent("home", isDirectory: true)
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    let installed = try anApp(in: home, identifier: "the.old")
    let plan = Install.Plan(installed: installed, runs: getpid())

    // Held to a Developer ID's team, which nobody signed it for.
    #expect(throws: NotInstalled.notTheProjects) {
        try Installing.bring(image: image, beside: plan, requirement: Install.requirement(team: "ABCDE12345", identifier: "the.new")!)
    }
    #expect(!FileManager.default.fileExists(atPath: plan.coming.path))

    // Held to what it is: left beside, whole, and the image closed again.
    try Installing.bring(image: image, beside: plan, requirement: "identifier \"the.new\"")
    #expect(identifier(of: plan.coming) == "the.new")
    #expect(Signed.holds(plan.coming, to: "identifier \"the.new\""))
    #expect(identifier(of: installed) == "the.old")
    #expect(Swap.exchange(installed: installed, coming: plan.coming))
    #expect(identifier(of: installed) == "the.new")
}
