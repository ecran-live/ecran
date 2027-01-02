import Foundation
import Testing
@testable import Releases

/// A list of a version with the image of Ecran for a Mac in it, and other
/// files about it.
func aList(_ version: String, image: String? = nil, size: Int64 = 1234) -> Data {
    let hash = String(repeating: "ab", count: 32)
    let names = [image ?? "ecran-\(version)-macos.dmg", "ecran-server-\(version)-macos.dmg", "ecran-server-\(version)-linux-amd64"].sorted { Array($0.utf8).lexicographicallyPrecedes(Array($1.utf8)) }
    return Data(("ecran-release 1\nversion \(version)\nday 2026-01-31\nsafe 0.0.1\n" + names.map { "\(hash)  \(size)  \($0)\n" }.joined()).utf8)
}

@Test func theLineThatIsInstalledIsASignedListsOwnOfANewerVersionsImage() throws {
    let key = TestKey()
    let installed = try #require(ReleaseVersion("0.1.0-beta.3"))
    let list = aList("0.1.0-beta.4")
    let line = try Install.line(of: list, signature: try key.sign(list), by: key.keys, over: installed)
    #expect(line.version.description == "0.1.0-beta.4")
    #expect(line.file == ReleaseFile(name: "ecran-0.1.0-beta.4-macos.dmg", size: 1234, sha256: String(repeating: "ab", count: 32)))

    // Signed by nobody the build trusts, or for another use, or changed
    // after: nothing of it is read as a list.
    #expect(throws: NotInstalled.notTheProjects) { try Install.line(of: list, signature: try TestKey().sign(list), by: key.keys, over: installed) }
    #expect(throws: NotInstalled.notTheProjects) { try Install.line(of: list, signature: try key.sign(list, for: "ecran-dry-run"), by: key.keys, over: installed) }
    #expect(throws: NotInstalled.notTheProjects) { try Install.line(of: aList("0.1.0-beta.5"), signature: try key.sign(list), by: key.keys, over: installed) }
    #expect(throws: NotInstalled.notTheProjects) { try Install.line(of: list, signature: Data(), by: key.keys, over: installed) }
    // The project's own keys signed nothing a test made.
    #expect(throws: NotInstalled.notTheProjects) { try Install.line(of: list, signature: try key.sign(list), over: installed) }
    // Signed, and no list.
    let words = Data("not a list\n".utf8)
    #expect(throws: NotInstalled.notTheProjects) { try Install.line(of: words, signature: try key.sign(words), by: key.keys, over: installed) }

    // A list that is the project's, of the version installed or an older
    // one: a signed list of long ago installs nothing.
    for old in ["0.1.0-beta.3", "0.1.0-beta.2", "0.0.9"] {
        let list = aList(old)
        #expect(throws: NotInstalled.notNewer) { try Install.line(of: list, signature: try key.sign(list), by: key.keys, over: installed) }
    }
    // A stable release is after its betas.
    let stable = aList("0.1.0")
    #expect(try Install.line(of: stable, signature: try key.sign(stable), by: key.keys, over: installed).file.name == "ecran-0.1.0-macos.dmg")

    // A list that names no image of its own version: the server's image,
    // or another version's, is not taken in its place.
    let without = aList("0.2.0", image: "ecran-0.1.9-macos.dmg")
    #expect(throws: NotInstalled.noImage) { try Install.line(of: without, signature: try key.sign(without), by: key.keys, over: installed) }

    // An app that is no release installs nothing.
    #expect(throws: NotInstalled.noRelease) { try Install.line(of: list, signature: try key.sign(list), by: key.keys, over: .none) }
}

@Test func theAppIsReplacedOnlyWhereItsPersonCanChangeIt() throws {
    func spot(_ app: String, changed: Bool = true, onlyRead: Bool = false) -> Install.Spot {
        Install.Spot(app: app, canBeChanged: changed, onADiskThatIsOnlyRead: onlyRead)
    }
    #expect(Install.canReplaceItself(spot("/Applications/Ecran.app")))
    #expect(Install.canReplaceItself(spot("/Users/somebody/Applications/Ecran.app")))
    // A folder its person cannot change.
    #expect(!Install.canReplaceItself(spot("/Applications/Ecran.app", changed: false)))
    // Opened from its image.
    #expect(!Install.canReplaceItself(spot("/Volumes/Ecran/Ecran.app", onlyRead: true)))
    // The copy the system runs of an app that was never moved by hand.
    #expect(!Install.canReplaceItself(spot("/private/var/folders/ab/T/AppTranslocation/1234/d/Ecran.app")))
    // No app by its name: one built by Xcode, or the server's.
    #expect(!Install.canReplaceItself(spot("/Users/somebody/build/Debug")))
    #expect(!Install.canReplaceItself(spot("/Applications/Ecran Server.app")))
    #expect(!Install.canReplaceItself(spot("Ecran.app")))

    let can = spot("/Applications/Ecran.app"), cannot = spot("/Volumes/Ecran/Ecran.app", changed: false, onlyRead: true)
    let release = try #require(ReleaseVersion("0.1.0-beta.4"))
    #expect(Install.here(own: release, signed: true, spot: can) == .installs)
    #expect(Install.here(own: release, signed: true, spot: cannot) == .tells)
    // No release, or signed by nobody: nothing is asked.
    #expect(Install.here(own: .none, signed: true, spot: can) == .nothing)
    #expect(Install.here(own: release, signed: false, spot: can) == .nothing)
}

@Test func theImageIsNamedByTheInstallerFromTheVersion() throws {
    #expect(Install.image(of: try #require(ReleaseVersion("0.2.0-beta.3"))) == "ecran-0.2.0-beta.3-macos.dmg")
    #expect(Install.image(of: try #require(ReleaseVersion("1.0.0"))) == "ecran-1.0.0-macos.dmg")
}

@Test func theRequirementNamesTheTeamAndTheIdentifierAndNothingElseOfTheirs() {
    let wanted = Install.requirement(team: "ABCDE12345", identifier: "live.example.app")
    #expect(wanted == "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"ABCDE12345\" and identifier \"live.example.app\"")
    // A team or an identifier that could write words of its own into it.
    for (team, identifier) in [
        ("ABCDE1234", "live.example.app"), ("ABCDE123456", "live.example.app"), ("abcde12345", "live.example.app"),
        ("ABCDE\"2345", "live.example.app"), ("ABCDE12345", ""), ("ABCDE12345", "live.example\" or anchor apple"),
        ("ABCDE12345", "live example"),
    ] {
        #expect(Install.requirement(team: team, identifier: identifier) == nil, "\(team) \(identifier)")
    }
    // The app's identifier is the installer's without its ending.
    #expect(Install.app(ofInstaller: "live.example.app.installer") == "live.example.app")
    #expect(Install.app(ofInstaller: "live.example.app") == nil)
    #expect(Install.app(ofInstaller: ".installer") == nil)
}

/// A release's app and the installer in it are held, as they are signed,
/// to the very words an older installer holds a newer app to: the script
/// writes them a shell's way.
@Test func theReleasesScriptHoldsAnAppToTheSameRequirement() throws {
    let text = try String(contentsOf: root().appendingPathComponent("tools/release.sh"), encoding: .utf8)
    let wanted = Install.requirementText(team: "$1", identifier: "$2").replacingOccurrences(of: "\"", with: "\\\"")
    #expect(text.contains("echo \"\(wanted)\""))
    #expect(text.contains("\"$(developer_id_of \"$team\" \"$prefix.app\")\""))
    #expect(text.contains("\"$(developer_id_of \"$team\" \"$prefix.app\(Install.ending)\")\""))
    #expect(text.contains("Contents/XPCServices/\(Install.program).xpc"))
}

@Test func theWordTakesThePlaceOfAnAppBesideItAndOfNothingElse() {
    let plan = Install.Plan(installed: URL(fileURLWithPath: "/Applications/Ecran.app", isDirectory: true), runs: 4321, opens: true)
    #expect(plan.coming.path == "/Applications/.Ecran (coming).app")
    #expect(plan.program.path == "/Applications/.Ecran (coming).app/Contents/XPCServices/EcranInstaller.xpc/Contents/MacOS/EcranInstaller")
    #expect(plan.arguments == ["install", "/Applications/Ecran.app", "4321", "open"])

    let asked = Install.Asked(arguments: plan.arguments, runsFrom: plan.coming)
    #expect(asked?.installed.path == "/Applications/Ecran.app")
    #expect(asked?.ends == 4321)
    #expect(asked?.opens == true)
    let quit = Install.Plan(installed: plan.installed, runs: 4321, opens: false)
    #expect(quit.arguments == ["install", "/Applications/Ecran.app", "4321", "leave"])
    #expect(Install.Asked(arguments: quit.arguments, runsFrom: quit.coming)?.opens == false)

    let mine = plan.coming
    for (what, words, from) in [
        ("the service, started with nothing", [String](), mine),
        ("another word", ["uninstall", "/Applications/Ecran.app", "4321", "open"], mine),
        ("no program to wait for", ["install", "/Applications/Ecran.app"], mine),
        ("no word for what is done after", ["install", "/Applications/Ecran.app", "4321"], mine),
        ("another word for what is done after", ["install", "/Applications/Ecran.app", "4321", "run"], mine),
        ("a program that is none", ["install", "/Applications/Ecran.app", "0", "open"], mine),
        ("the first program of all", ["install", "/Applications/Ecran.app", "1", "open"], mine),
        ("a number that is none", ["install", "/Applications/Ecran.app", "4321x", "open"], mine),
        ("an app of another name", ["install", "/Applications/Safari.app", "4321", "open"], mine),
        ("an app in another folder", ["install", "/Users/somebody/Applications/Ecran.app", "4321", "open"], mine),
        ("a path that is not whole", ["install", "Ecran.app", "4321", "open"], mine),
        ("a word more", ["install", "/Applications/Ecran.app", "4321", "open", "more"], mine),
        ("started from the installed app itself", plan.arguments, URL(fileURLWithPath: "/Applications/Ecran.app", isDirectory: true)),
        ("started from the image", plan.arguments, URL(fileURLWithPath: "/Volumes/Ecran/Ecran.app", isDirectory: true)),
    ] {
        #expect(Install.Asked(arguments: words, runsFrom: from) == nil, "\(what)")
    }
}

@Test func everyReasonHasAWordOfItsOwn() {
    #expect(Set(NotInstalled.allCases.map(\.rawValue)).count == NotInstalled.allCases.count)
    for reason in NotInstalled.allCases {
        #expect(reason.rawValue.utf8.allSatisfy { ($0 >= 0x61 && $0 <= 0x7A) || $0 == 0x2D }, "\(reason)")
        #expect(NotInstalled(rawValue: reason.rawValue) == reason)
    }
}
