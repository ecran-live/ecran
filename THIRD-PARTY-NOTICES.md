# Third-party notices

Ecran's own code and drawings are under the Apache License 2.0
([LICENSE](LICENSE)). This file names what Ecran uses that others
wrote, and the licence each is under. Ecran claims none of it.

Only the first section is about software kept in this repository. The
rest is fetched by a build. A built app that is handed to somebody else
hands those pieces on too, and owes what their licences ask; the last
section says what that is, and how the image a release has of the Mac's
app meets it.

## Kept in this repository

| What | Where | Licence |
|---|---|---|
| Comfortaa, a variable font | `packages/brand/fonts` | SIL Open Font License 1.1, its text beside the font (`OFL.txt`). Copyright The Comfortaa Project Authors; Reserved Font Name "Comfortaa". |
| QuickJS-NG 0.18.0, a JavaScript interpreter: the build for WebAssembly that its project published with that release, unchanged, and the same turned into Go source | `apps/server/core/internal/adapters/box/qjs` (`qjs-wasi-reactor.wasm`, `qjs.go`) | MIT, its text beside them (`LICENSE-QuickJS-NG`). Copyright Fabrice Bellard, Charlie Gordon, Ben Noordhuis, Saúl Ibarra Corretgé. |
| wasi-libc, the C library that build was made with, inside it as inside every program built so | the same two files | Apache License 2.0 with LLVM Exceptions, Apache License 2.0 or MIT, at the taker's choice; it holds parts of musl (MIT), of cloudlibc (BSD-2-Clause) and of musl-fts (BSD-3-Clause), and an allocator under CC0 |
| What wasm2go 0.5.0, the tool that made the Go source, writes into every file it makes | `qjs.go` | MIT, its text beside it (`LICENSE-wasm2go`). Copyright Nuno Cruces. |
| TMDB's logo ("Primary short (blue)"), as TMDB publishes it, unchanged | `packages/brand/others/tmdb.svg`, and a copy in each app's images (`TMDB.imageset`) | No licence of this repository's: a mark of TMDB's, shown as [TMDB's terms](https://www.themoviedb.org/api-terms-of-use) ask of an app that shows its data, beside the sentence they ask for. The Apache License 2.0 grants nothing of it. |

## The Apple TV app, the Mac app and the app for iPhone and iPad

All three link one package of others',
[MPVKit](https://github.com/mpvkit/MPVKit), through the repository's own
player package, at the version `packages/apple-player/Package.swift`
pins. Of its two products it links `MPVKit`:
the build whose FFmpeg is configured without `--enable-gpl` and whose
mpv is built with `-Dgpl=false`. The other, `MPVKit-GPL`, adds Samba's
client, which is under the GPL; Ecran does not link it. The libraries
come as static archives and the linker puts them into the app itself.

| Library | What it does here | Licence |
|---|---|---|
| mpv (libmpv) | the player | LGPL-2.1-or-later |
| FFmpeg (libavcodec, libavformat, libavfilter, libavutil, libavdevice, libswresample, libswscale) | reads and decodes | LGPL-3.0-or-later as built here: `--enable-version3`, which GMP asks for |
| libplacebo | draws the picture | LGPL-2.1-or-later |
| libass | subtitles | ISC |
| FreeType | the subtitles' glyphs | FreeType License |
| HarfBuzz | shapes text | MIT (the "Old MIT" text) |
| FriBidi | right-to-left text | LGPL-2.1 |
| libunibreak | breaks lines | Zlib |
| GnuTLS | TLS | LGPL-2.1-or-later |
| Nettle and Hogweed, GMP | GnuTLS's cryptography and arithmetic | LGPL-3.0-or-later or GPL-2.0-or-later; taken here under the first |
| dav1d | AV1 | BSD-2-Clause |
| uavs3d | AVS3 | BSD-3-Clause |
| libdovi | Dolby Vision metadata | MIT |
| libbluray | a disc's structure | LGPL-2.1 |
| uchardet | guesses a subtitle file's encoding | MPL-1.1, GPL-2.0-or-later or LGPL-2.1-or-later |
| Little CMS | colour | MIT |
| MoltenVK, with SPIRV-Cross inside it | Vulkan over Metal | Apache-2.0 |
| Shaderc, with glslang and SPIRV-Tools | compiles shaders | Apache-2.0; glslang BSD-3-Clause and others |
| OpenSSL | fetched with the package; FFmpeg here uses GnuTLS | Apache-2.0 |
| LuaJIT | what mpv runs its own scripts in. The player turns every one of them off, so it is linked and nothing runs in it. **On a Mac alone**: MPVKit links it for no other device, so neither the Apple TV's app nor the one for iPhone and iPad holds it | MIT |

MPVKit's own build scripts and its patches to mpv are under the
LGPL-3.0. The version of each library is the one MPVKit's build script
names at the pinned tag:
[`packages/apple-player/Licences/libraries.json`](packages/apple-player/Licences/libraries.json)
has each, and beside it the texts of their licences, as each library's
own source has them at that version (`texts/`, fetched by
`packages/apple-player/licences.sh` and never edited). A pin that
changes changes all three.

One more piece is in the app's own package, as source:

| What | What it does here | Licence |
|---|---|---|
| Go's arithmetic modulo 2^255 − 19 (its `crypto/internal/fips140/edwards25519/field`), **ported** to Swift in `packages/apple-kit/Sources/Pairing/Field` | under the one function of a pairing's proof that CryptoKit does not offer; linked into the app | BSD-3-Clause. Copyright The Go Authors; the licence's text is beside the port. |

## The app in Flutter

Its Dart names one package, which its tools fetch from pub.dev at the
version `pubspec.lock` pins:

| Package | What it does here | Licence |
|---|---|---|
| crypto, the Dart team's | SHA-512 and HMAC, for a pairing's proof | BSD-3-Clause |

Its tests are run by Flutter's own runner (`flutter_test`, part of
Flutter's SDK, BSD-3-Clause), which brings the packages the same file
names as transitive; they are part of nothing that is built to be
handed on.

The app names no library for Android. What a build for Android links
comes with Flutter itself, at the versions the Flutter that builds it
names:

| What | What it does here | Licence |
|---|---|---|
| Flutter's engine and its part for Android, the Flutter authors' | draws the pages, runs the Dart | BSD-3-Clause; the engine carries others' work under their own licences, which a built app holds as its `NOTICES` |
| AndroidX (`core`, `activity`, `fragment`, `lifecycle`, `window`, `tracing` and what they name), the Android Open Source Project's | asked for by Flutter's part for Android | Apache-2.0 |
| Kotlin's standard library and `kotlinx.coroutines`, JetBrains' | the app's Kotlin, and Flutter's | Apache-2.0 |
| ReLinker, KeepSafe's; `listenablefuture`, Guava's; JetBrains' annotations; JSpecify | asked for by Flutter's part for Android and by AndroidX | Apache-2.0 |

The build itself is run by Gradle, the Android Gradle plugin and
Kotlin's plugin for it (each Apache-2.0), fetched at the versions
`android/settings.gradle.kts` and the wrapper's properties name; none
is part of what is built.

## The server

`ecran-server` is one file, and these are linked into it. The versions
are the ones `apps/server/core/go.mod` and `go.sum` name.

| What | What it does here | Licence |
|---|---|---|
| Go's standard library and runtime | everything but what is below | BSD-3-Clause, with Go's patent grant. Copyright The Go Authors. |
| `golang.org/x/crypto` | Argon2id, for the owner's password; ChaCha20-Poly1305, for what a pairing seals | BSD-3-Clause, the same |
| `golang.org/x/sys` | asked by `x/crypto` which processor it runs on | BSD-3-Clause, the same |
| `golang.org/x/crypto/x509roots/fallback`, a module of its own in `x/crypto`'s repository: the certificate authorities Mozilla trusts, as Go data | held to a host's certificate where the system the server runs on has no list of its own | BSD-3-Clause, the same, for the Go around them; the list is made from Mozilla's, which is under the Mozilla Public License 2.0 |
| Go's arithmetic modulo 2^255 − 19 (its `crypto/internal/fips140/edwards25519/field`), **copied** into `apps/server/core/internal/cpace/field`, since Go keeps the package to itself | under the one function of a pairing's proof that Go does not offer | BSD-3-Clause, the same. Copyright The Go Authors; the licence's text is beside the copy. |
| QuickJS-NG, with the C library it was built with, **as Go source kept in the repository** (`apps/server/core/internal/adapters/box/qjs`; the first section has its rows) | runs a file plugin's text, in a process of its own | MIT, and what the first section says of the C library |

## The tests

Fetched to run the tests and the lint, and part of nothing that is
built to be handed on: Vitest, TypeScript, Biome and Turborepo (MIT),
fast-xml-parser (MIT, the brand's tests), Ajv (MIT, the contract's
tests). `pnpm-lock.yaml` names each and what it brings.

## If you hand a build on

This is a summary; the licences' own texts decide.

**The server.** Give, with the program, Go's licence text and its
copyright notice ("Copyright 2009 The Go Authors"): the BSD licence
asks for both wherever the program goes, and the first four rows above
are under the same text. Give QuickJS-NG's licence text and wasm2go's
too, each with its copyright notice (both are beside the source), and
the notices of the C library inside the interpreter: the MIT licence
and the BSD licences ask that theirs go with a copy.

**The app.** Say, in the app and beside the download, that it contains
the libraries above and that they are under the LGPL. Give the texts of
the LGPL-3.0, of the GPL-3.0 that it builds on, and of the LGPL-2.1,
and the copyright notices of the other libraries; where the build links
the package's `Pairing`, Go's licence text and its notice too, as for
the server. Say that the software is based in part on the work of the
FreeType Team and of the Independent JPEG Group. Offer the source of the libraries exactly as
built: MPVKit at the pinned tag, with its scripts and patches, and each
library at the version it names; keep that offer good. Name the
revision of this repository the app was built from: the libraries are
linked statically, and it is by rebuilding the app from that source
that a person puts a changed library in.

**The image a release has of the Mac's app does this by itself**
(`tools/release.sh mac-app`). The app carries a folder,
`Acknowledgements`, in its resources: what it says of all of it, the
list above with each library's version and where its source is, every
text named here, Ecran's own licence and notice, and the commit the app
was built from; its own menu shows them ("Acknowledgements"), and the
image has the same folder beside the app, for whoever reads before
opening anything. The script refuses to sign an app that does not carry
it. For the libraries' source the folder names MPVKit's own repository
and each library's: whoever makes a release sees that the source stays
there, or keeps a copy that can be handed over.
