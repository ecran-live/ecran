// swift-tools-version: 6.0
import PackageDescription

// Everything of the Apple TV app that is not a view. The targets are the
// boundaries, and the compiler holds them:
//
//   Domain        the app's own words (titles, episodes, rows, playback)
//                 and the ports the rest is reached through. Depends on
//                 nothing.
//   Networking    one HTTP GET with a deadline, and one whose body is
//                 handed on as it comes, within a most. Knows no service.
//   Trakt         adapter: the watch history shared with Trakt, straight
//                 from the app (sign-in by a code, plays told, plays
//                 read back). The one target that knows Trakt.
//   Storage       adapters: a Keychain item (`KeychainItem`, which the
//                 ways to a server keep what opens it in); who watches, and per profile the watch history, the list,
//                 the track choices and the subtitles' look, in the
//                 preferences; the home screen's row, in the preferences
//                 shared with the Top Shelf extension.
//   Pairing       the arithmetic by which the app and a server show each
//                 other that they hold the same code, and what they then
//                 seal for each other: the device's side. CryptoKit, and
//                 under one function that it lacks, Go's arithmetic in
//                 Swift. Knows no address and keeps nothing. Held to
//                 the contract's vectors (`packages/contract/vectors`).
//   EcranServer   adapter: the ways to an Ecran server over the contract
//                 (`packages/contract`), finding one on the home's
//                 network, pairing with it, and what is kept of it. The
//                 one target that knows the contract's shapes.
//   Playback      the bytes of a play: the file on
//                 disk that is the buffer, and the one-connection
//                 downloader that fills it. Foundation only; no player.
//                 A tool that measures a play links this same target.
//   Phrasebook    everything the app says, once per language: a page per
//                 screen, a file per page and language. No logic of a
//                 screen, and nothing but `Domain` to name its values,
//                 and `Releases` for a version and why one was not had.
//   Releases      a release's list, read and held to its signature by the
//                 project's keys; what is made of the newest list of each
//                 kind; and the rules by which a newer Ecran is installed
//                 on a Mac; when the update feed is asked, and the ports
//                 an app that asks for its own updates reaches everything
//                 through. CryptoKit, and nothing of the package. The
//                 server's own rules in Swift, held to the same vectors
//                 (`packages/contract/vectors/release.json`).
//   Updating      adapters: the update feed asked over HTTPS, a newer
//                 version's image kept in a folder, and what was chosen
//                 and held kept in the preferences. The one target that
//                 asks the update feed.
//   Installer     adapter: what the Mac's installer does to the machine
//                 it is on: asks the system who signed an app, opens an
//                 image, puts one app in another's place. The one target
//                 that starts a program; a Mac's alone.
//   Presentation  what each screen knows and does, against the ports
//                 only: no view, no adapter, no URL. What it says, it
//                 takes from the phrasebook.
//
// `swift test` in this directory runs every test on the Mac, but those
// of `StageTests`: they hold the ways to a server against a real one,
// and are not run unless they are told where one is (an app's script
// starts it: `pnpm --filter @ecran/mac e2e:kit`).
// `swift run -c release dltest URL` is the downloader alone, on the Mac.

// `Playback` was measured as it is, in a rig that played one file: its
// state lives on serial queues and behind locks, which Swift 6's checker
// cannot see. It stays in Swift 5 mode rather than be rewritten.
let queueBased: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
    name: "EcranKit",
    platforms: [.tvOS(.v18), .iOS(.v18), .macOS(.v14)],
    products: [
        .library(name: "EcranKit",
                 targets: ["Domain", "Networking", "Trakt", "Storage", "EcranServer", "Playback", "Phrasebook", "Presentation",
                           "Releases", "Updating"]),
        // For a tool that measures a play: the downloader and nothing else.
        .library(name: "Playback", targets: ["Playback"]),
        // For the Top Shelf extension, which runs apart from the app on
        // the Apple TV's home screen: the row's words and where it is
        // kept, and no network, no player, no screen model.
        .library(name: "TopShelfKit", targets: ["Domain", "Storage"]),
        // For the tests of an adapter that is kept in another package:
        // the stand-ins for HTTP and the fakes of the ports.
        .library(name: "EcranKitTesting", targets: ["TestSupport"]),
        // For the installer inside Ecran for a Mac, which runs outside
        // the sandbox: the rules of an install and what carries them out,
        // and no network, no storage, no screen model.
        .library(name: "InstallerKit", targets: ["Releases", "Installer"]),
    ],
    targets: [
        .target(name: "Domain"),
        .target(name: "Networking"),
        .target(name: "Trakt", dependencies: ["Domain", "Networking"]),
        .target(name: "Storage", dependencies: ["Domain"]),
        .target(name: "Pairing", exclude: ["Field/LICENSE", "Field/README.md"]),
        .target(name: "EcranServer", dependencies: ["Domain", "Networking", "Pairing", "Storage"]),
        .target(name: "Playback", swiftSettings: queueBased),
        .target(name: "Releases"),
        .target(name: "Installer", dependencies: ["Releases"]),
        .target(name: "Updating", dependencies: ["Releases", "Networking"]),
        .target(name: "Phrasebook", dependencies: ["Domain", "Releases"]),
        .target(name: "Presentation", dependencies: ["Domain", "Phrasebook", "Releases"]),

        .executableTarget(name: "dltest", dependencies: ["Playback"], swiftSettings: queueBased),

        .target(name: "TestSupport", dependencies: ["Domain", "Networking", "Releases"], path: "Tests/TestSupport"),
        .testTarget(name: "DomainTests", dependencies: ["Domain"]),
        .testTarget(name: "NetworkingTests", dependencies: ["Networking", "TestSupport"]),
        .testTarget(name: "TraktTests", dependencies: ["Trakt", "TestSupport"]),
        .testTarget(name: "StorageTests", dependencies: ["Storage"]),
        .testTarget(name: "PairingTests", dependencies: ["Pairing"]),
        .testTarget(name: "EcranServerTests", dependencies: ["EcranServer", "Pairing", "TestSupport"]),
        .testTarget(name: "PlaybackTests", dependencies: ["Playback", "Networking", "TestSupport"], swiftSettings: queueBased),
        .testTarget(name: "StageTests", dependencies: ["Domain", "EcranServer", "Networking", "Playback", "TestSupport"],
                    swiftSettings: queueBased),
        .testTarget(name: "ReleasesTests", dependencies: ["Releases", "TestSupport"]),
        .testTarget(name: "InstallerTests", dependencies: ["Installer", "Releases"]),
        .testTarget(name: "UpdatingTests", dependencies: ["Updating", "Releases", "Networking", "TestSupport"]),
        .testTarget(name: "PhrasebookTests", dependencies: ["Phrasebook", "Releases"]),
        .testTarget(name: "PresentationTests", dependencies: ["Presentation", "Phrasebook", "Releases", "TestSupport"]),
    ]
)
