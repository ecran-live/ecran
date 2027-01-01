// swift-tools-version: 6.0
import PackageDescription

// The server on a Mac: an app with a mark in the menu bar and no window,
// which starts the server, hands a first start's word to the browser and
// opens at sign-in (see README.md). The targets are the boundary, and the
// compiler holds it:
//
//   Piece       everything that is not the menu: what the server wrote,
//               read a line at a time; the server's life as the app's
//               child; a server left behind; where the records are; what
//               the menu says; a newer version, installed. Foundation
//               and the system's own Security framework, and tested.
//   ServerApp   the menu and the wiring. AppKit, and the one place that
//               registers the app to open at sign-in.
//
// No dependency: nothing is fetched to build it.
let package = Package(
    name: "EcranServerMac",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "EcranServerApp", targets: ["ServerApp"]),
    ],
    targets: [
        .target(name: "Piece"),
        .executableTarget(name: "ServerApp", dependencies: ["Piece"]),
        .testTarget(name: "PieceTests", dependencies: ["Piece"]),
    ]
)
