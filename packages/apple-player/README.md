# The player's package

`EcranPlayer`: the playback engine of Ecran's apps for Apple's devices.
It is the port `PlaybackEngine` of
[packages/apple-kit](../apple-kit) over libmpv and the kit's
downloader, and what mpv draws into on each device. The Apple TV's app
and the Mac's are both built over it. It is built for an iPhone and an
iPad too, where no app is built over it yet ("On an iPhone and an
iPad", below).

What the engine does, and why each number of it is what it is, is in
[the Apple TV app's README](../../apps/client/apple-tv/README.md) ("The
player" and after): it was written and measured there, and moved here
as it was when a second app needed it.

## What is in it

| file | what it is |
|---|---|
| `MPVEngine` | the port: a play from its request to its end. The kit's downloader fetches the file into a store on disk, and mpv reads it from there through the bridge, loaded paused; mpv itself is never on the network |
| `MPVCore`, with `MPVTracks`, `MPVChapters`, `MPVSubtitles`, `MPVVideo`, `MPVSound` | mpv's handle, and what is asked of it |
| `MPVPreset`, `MPVLimits` | how mpv is set up, and what it may use |
| `MPVBridge` | how mpv reads the bytes the downloader keeps |
| `FileScenes`, `SceneReader`, `SceneInput` | the scene under the line's knob, read from the file on disk with FFmpeg's own libraries |
| `MPVSurface` | what mpv draws into: a view controller with a bare Metal layer. A file a system: UIKit's for the Apple TV, UIKit's again for an iPhone and an iPad ("On an iPhone and an iPad", below), AppKit's for a Mac ("On a Mac", below) |

An app makes an `MPVEngine`, hands it to the kit's `PlayerModel`, and
shows `engine.surface`. It never imports mpv itself.

## The one dependency

[MPVKit](https://github.com/mpvkit/MPVKit): libmpv with FFmpeg, built
for Apple's devices, **pinned to the build the player was measured
with** (`Package.swift`). The package links its LGPL product; the GPL
one only adds SMB, which no app needs. Its licences are in
[THIRD-PARTY-NOTICES.md](../../THIRD-PARTY-NOTICES.md), which changes
when the pin does.

**What a built app carries of them is here**, in `Licences`:
`libraries.json` (each library the package links, what it does, its
version, its licence and where its source is) and `texts/` (the
licences' own texts). An app that is handed to somebody else takes the
folder into its resources whole and shows it (the Mac's does:
"Acknowledgements", in its own menu). **The texts are fetched, never
written**: `licences.sh`, beside the folder, takes each from the
library's own source at the version MPVKit's build names for the pinned
tag, and `licences.sh held` holds the list and the texts to each other
without asking anybody. A pin that changes changes the script's
versions, then the list, then the notices.

mpv draws with Vulkan through MoltenVK onto the Metal layer it is
handed (`vo=gpu-next`), and decodes with the system's own decoders
(`hwdec=videotoolbox`), on every device.

## On a Mac

An Apple TV's screen is one size for as long as a film plays. A Mac's
window is any size, and changes it under a hand and into full screen
and out. **The output mpv draws a Metal layer by is never told**: it
reads the size it draws at once, when a file's picture is set up, and
has no word for a size that changed. A layer sized with its view then
shows the film at the size the window had when the file began: small
in a corner of a larger window, cut off in a smaller one.

So on a Mac **mpv draws at one size for the whole play, the screen's,
and the surface scales and places what it drew** (`MPVSurface`, by the
kit's `PictureFit`): as large as lets the film itself fit the view, in
its middle. In a window of the film's own shape the film has the
window whole, and the bars mpv drew beside it fall outside; in a view
of another shape, as in full screen, the bars show. The engine tells
the surface the film's shape with its first picture.

- **The layer keeps its bounds, and is scaled by a transform.** What is
  drawn into is as large as the layer's bounds say, whatever its
  drawable's size was set to: a layer given the view's size would be
  drawn into at that size, by an mpv that still draws at the first.
- **A text subtitle is set by the film's picture, not by what mpv
  draws** (`MPVPreset.subtitlesInThePicture`). Left to itself mpv puts
  one into the bar under the film and counts its size from the whole
  screen; with the bars outside the view it would be cut off at the
  window's foot, and too large. On an Apple TV, where the bars are on
  the screen, mpv's own way stands.
- **What it costs**: in a small window mpv draws more than the window
  shows. And the size is that of the screen the app is on as a play
  begins: moved to a larger screen, the picture is scaled up until the
  next play.

**And on a Mac mpv has Lua, and runs none of it.** MPVKit builds
LuaJIT into mpv for a Mac and for no other device, and mpv then starts
eight scripts of its own with every player: an overlay of statistics,
a console, a hook for addresses of the web, and others. The app uses
none of them. The player turns each off (`MPVPreset.noScripts`), for
two reasons. They are a thing the app has no use for, running beside a
play. **And an app that is handed on cannot run them**: LuaJIT makes
machine code as it runs, and the hardened runtime such an app is signed
for ends a program that runs code nobody signed. With them on, the
first play ended the app there, and nowhere else: a build for the Mac
it is made on is not in that runtime. An mpv without Lua does not know
the options, so they are set on a Mac alone.

## On an iPhone and an iPad

Both packages name iOS 18, and the engine is an iPhone's as it is: no
line of it knows the device but what it draws into. **An iPhone is
turned while a film plays, and an iPad's window is any size**, so the
surface there is the Mac's and not the Apple TV's: mpv draws at one
size for the whole play, **the screen's on its side**, and the surface
scales and places what it drew (`MPVSurfaceOnAnIPhone`, by the kit's
`PictureFit`). A layer sized with its view showed the picture, after a
turn, where it was and as large as it was before it. On its side the
film has the screen's height, or its width where the film is the
wider; held upright it is as wide as the view, shown smaller than it
was drawn. **An app may have the film fill the view instead**
(`MPVSurface.fills`): what was drawn is placed larger, the film's own
edges fall outside the view, and mpv is told nothing, as for a size
that changed.

**What was run, and what was not.** A film was played through the
engine by a bare app, in the simulator alone: an iPhone on iOS 18 and
on iOS 26, an iPad on iPadOS 18, upright and turned on its side while
it played. The picture is drawn there, Vulkan over Metal as on the
other devices, and moves with the play. **In the simulator the
system's decoder refuses a film and mpv decodes it by itself**
("picture: decoded by software"): what an iPhone's own decoder does
with a film was seen by nobody. Nothing of it was run on an iPhone or
an iPad, and nothing here leaves the app's front, takes a call or
plays a film of a wide range: each is the work of the app that is
built over it.

## Two files stand alone

`MPVBridge.swift` and `MPVLimits.swift` depend on nothing else here, so
that a tool that measures a play can compile them as they are, beside
the kit's `Playback`.

## Tests

The package has none of its own: an engine is held by playing. The
Mac app's end-to-end spec plays a film through it, in a window and in
full screen, and keeps pictures of both
([apps/client/mac](../../apps/client/mac/README.md), "The end-to-end spec"). Where a
picture drawn once is put in a view is the kit's rule, and has its
tests there (`PictureFit`).
