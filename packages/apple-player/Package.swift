// swift-tools-version: 6.0
import PackageDescription

// The playback engine of the apps for Apple's devices: the port
// `PlaybackEngine` (of `packages/apple-kit`) over libmpv and the kit's
// downloader, and what mpv draws into on each device.
//
//   EcranPlayer   `MPVEngine` and what it is made of: mpv's handle and
//                 what is asked of it (`MPVCore`, with its tracks,
//                 chapters, subtitles and picture), how it is set up
//                 (`MPVPreset`, `MPVLimits`), how it reads the bytes the
//                 kit's downloader keeps (`MPVBridge`), the scene under
//                 the line's knob (`FileScenes`, `SceneReader`,
//                 `SceneInput`, over FFmpeg's own libraries), and the
//                 surface it draws into (`MPVSurface`: a view
//                 controller of UIKit's, or of AppKit's on a Mac; a
//                 file a system).
//
// The one package that names MPVKit (libmpv with FFmpeg, built for
// Apple's devices), pinned to the build the player was measured with.
// An app links this package and never imports mpv itself.
//
// `MPVBridge.swift` and `MPVLimits.swift` depend on nothing else here,
// so that a tool that measures a play can compile them as they are.
let package = Package(
    name: "EcranPlayer",
    platforms: [.tvOS(.v18), .iOS(.v18), .macOS(.v14)],
    products: [
        .library(name: "EcranPlayer", targets: ["EcranPlayer"]),
    ],
    dependencies: [
        // Its identity is its folder's name, `apple-kit`.
        .package(path: "../apple-kit"),
        // The LGPL product; the GPL one only adds SMB, which no app needs.
        .package(url: "https://github.com/mpvkit/MPVKit", exact: "1.1.0-n9.0.2"),
    ],
    targets: [
        .target(name: "EcranPlayer", dependencies: [
            .product(name: "EcranKit", package: "apple-kit"),
            .product(name: "MPVKit", package: "MPVKit"),
        ]),
    ]
)
