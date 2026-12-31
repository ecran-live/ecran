#!/bin/bash
# A release: the server's programs, a system each, the app for a Mac, and
# the list of them that is signed (docs/spec/releases.md).
#
#   tools/release.sh build <version> <folder>   the six programs, the setups a Windows machine
#                                               installs from, the packages and the images a Linux
#                                               machine installs from, and their list, built from
#                                               this checkout, into a new folder outside it
#   tools/release.sh same <version> <list>      the same built again, from a clean clone of the commit
#                                               that is checked out, and its list held equal to the
#                                               one given, byte for byte
#   tools/release.sh held <list> <signature>    a list held to the project's keys, by OpenSSH's own tool
#   tools/release.sh list <version> <day> <folder> [<floors>]
#                                               the list of the programs in a folder, written out;
#                                               the lowest safe version from the file named, or
#                                               from tools/release-safe.txt
#   tools/release.sh mac <version> <folder> <identity> <profile>
#                                               on a Mac: the app and its disk image, from the two
#                                               macOS programs of the release built into the folder,
#                                               signed with the Developer ID named, notarized with
#                                               the credential the keychain keeps under the profile's
#                                               name, and written into the folder's list
#   tools/release.sh mac-app <version> <folder> <identity> <profile>
#                                               on a Mac: Ecran itself, the app that plays, and its disk
#                                               image, built from a clean clone of the commit that is
#                                               checked out, signed and notarized the same way, and
#                                               written into the folder's list
#
# The CI runs `build` from a tag. Whoever signs runs `same` over the CI's
# list first: a list is signed only when a second machine made the same
# bytes. Anybody else may run `same` too, and `held` over what they
# downloaded. `mac` comes after `same` and before the list is signed: the
# image is made on one machine, so its line is the one line of a list that
# no second machine wrote (docs/spec/on-a-mac.md). `mac-app` is run beside
# it: of its image no second machine wrote any part (apps/client/mac/README.md,
# "A build for other Macs").
#
# A version is stable, as 0.1.0, or a beta's, as 0.1.0-beta.1: the shape is
# the channel it is released on. A list says the lowest safe version of its
# kind, which a person writes into tools/release-safe.txt in a commit before
# the tag: a line for the stable releases and one for the betas.
#
# What makes the bytes the same wherever they are built: no cgo, no path of
# the machine (-trimpath), the Go that go.mod names and no newer one, the
# version put in by the linker, and a checkout without changes, since Go
# writes the commit and whether it was changed into the program. The packages
# and the images for Linux are written by a program of this repository's own
# (apps/server/core/cmd/ecran-linux), with the same Go, every time in them the
# commit's: the same bytes as well (docs/spec/on-linux.md). The setups for
# Windows are Go programs as the server is, of a module beside it
# (apps/server/windows), built the same way with the same Go
# (docs/spec/on-windows.md).
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
keys="$root/apps/server/core/internal/signed/keys"
namespace=ecran-release
signer=releases@ecran.live
systems="darwin/amd64 darwin/arm64 linux/amd64 linux/arm64 windows/amd64 windows/arm64"

die() { echo "release: $*" >&2; exit 1; }

# A version is three numbers, as the server reads one, and of a beta
# "-beta." and its own number from 1 after them. Not 0.0.0, which is what a
# build that is no release says it is and has no beta.
number='(0|[1-9][0-9]{0,4})'
is_version() {
  echo "$1" | grep -Eq "^$number\\.$number\\.$number(-beta\\.[1-9][0-9]{0,4})?\$" || return 1
  case $1 in 0.0.0|0.0.0-*) return 1 ;; esac
}
version_of() {
  is_version "$1" || die "\"$1\" is no version: three numbers, as 0.1.0, or a beta's, as 0.1.0-beta.1, and not 0.0.0"
}

# The kind of release a version is of: a beta's, or a stable one's.
kind_of() { case $1 in *-beta.*) echo beta ;; *) echo stable ;; esac; }

# The three numbers of a version, which is all a Mac's bundle says of one.
numbers_of() { echo "${1%%-beta.*}"; }

# A version as a text that sorts as versions do: every number as wide as the
# widest, and a stable release after every beta of its three numbers.
order_of() {
  beta=100000
  case $1 in *-beta.*) beta=${1##*-beta.} ;; esac
  numbers=$(numbers_of "$1")
  printf '%05d.%05d.%05d.%06d' "${numbers%%.*}" "$(echo "$numbers" | cut -d. -f2)" "${numbers##*.}" "$beta"
}

# The lowest safe version of a kind, from the file a person writes it into
# before a tag: two lines, "stable <version>" and "beta <version>". Every
# version of the kind below it has a fault of security that a newer one
# mends. Refused: a file written another way, a version above the one that
# is built, and of the stable releases a beta, since a stable release is
# held to no beta's number.
safe_of() {
  version=$1; floors=$2
  [ -f "$floors" ] || die "$floors is not there: the lowest safe versions"
  [ "$(awk 'END { print NR }' "$floors")" = 2 ] && [ "$(awk '{ print $1 }' "$floors" | tr '\n' ' ')" = "stable beta " ] ||
    die "$floors is two lines: \"stable <version>\", then \"beta <version>\""
  kind=$(kind_of "$version")
  safe=$(awk -v kind="$kind" '$1 == kind && NF == 2 { print $2 }' "$floors")
  is_version "$safe" || die "$floors names no version as the lowest safe one of the $kind releases"
  [ "$kind" = beta ] || [ "$(kind_of "$safe")" = stable ] || die "the lowest safe version of the stable releases is $safe, a beta"
  [ "$(order_of "$safe")" \< "$(order_of "$version")" ] || [ "$safe" = "$version" ] || die "the lowest safe version of the $kind releases is $safe, above $version"
  echo "$safe"
}

hash_of() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | cut -d' ' -f1; else sha256sum "$1" | cut -d' ' -f1; fi
}

# The list: what it is, the version, the day of the commit, the lowest safe
# version, and a line a file in the order of their names. One way to write
# it, since it is signed as its bytes stand. A release's files are the
# server's, which say so in their names, and an app's, which is the product
# by its bare name and this version: the list itself is neither, nor is
# another version's file, a beta's of the same three numbers least of all.
list() {
  version=$1; day=$2; folder=$3; floors=${4:-$root/tools/release-safe.txt}
  safe=$(safe_of "$version" "$floors") || exit 1
  echo "ecran-release 1"
  echo "version $version"
  echo "day $day"
  echo "safe $safe"
  for name in $(cd "$folder" && LC_ALL=C ls | LC_ALL=C sort); do
    case $version in *-beta.*) ;; *) case $name in ecran-"$version"-beta.*) continue ;; esac ;; esac
    case $name in ecran-server-*|ecran-"$version"-*) ;; *) continue ;; esac
    printf '%s  %s  %s\n' "$(hash_of "$folder/$name")" "$(wc -c < "$folder/$name" | tr -d ' ')" "$name"
  done
}

build() {
  version=$1; out=$2
  version_of "$version"
  [ ! -e "$out" ] || die "$out is there already: a release is built into a new folder"
  mkdir -p "$out"
  out=$(cd "$out" && pwd)
  # Go writes into the program whether the checkout was changed. A file that
  # git does not know counts, the folder built into too, were it in here.
  [ -z "$(git -C "$root" status --porcelain)" ] || die "the checkout has changes, or the folder is inside it: a program built from it would say so in its bytes"
  toolchain=$(awk '$1 == "toolchain" { print $2 }' "$root/apps/server/core/go.mod")
  [ -n "$toolchain" ] || die "apps/server/core/go.mod names no toolchain"
  for system in $systems; do
    os=${system%/*}; arch=${system#*/}
    case $os in darwin) word=macos ;; *) word=$os ;; esac
    case $os in windows) end=.exe ;; *) end= ;; esac
    ( cd "$root/apps/server/core" &&
      GOTOOLCHAIN=$toolchain GOFLAGS=-mod=readonly CGO_ENABLED=0 GOOS=$os GOARCH=$arch \
        go build -trimpath -buildvcs=true -ldflags "-X ecran.live/server/internal/domain.Version=$version" \
        -o "$out/ecran-server-$version-$word-$arch$end" ./cmd/ecran-server )
  done
  # What a Windows machine installs from: the app that starts the server
  # there, which is its own setup, a processor each, with the program built
  # just now inside it. The program is put where the app's code takes it in
  # from for the moment of the build, a place git does not look at, so that
  # the checkout stays one without changes.
  inside="$root/apps/server/windows/internal/inside/server"
  trap 'rm -f "$inside"/ecran-server-*.exe' EXIT
  for arch in amd64 arm64; do
    cp "$out/ecran-server-$version-windows-$arch.exe" "$inside/ecran-server-$arch.exe"
    ( cd "$root/apps/server/windows" &&
      GOTOOLCHAIN=$toolchain GOFLAGS=-mod=readonly CGO_ENABLED=0 GOOS=windows GOARCH=$arch \
        go build -trimpath -buildvcs=true -tags release -ldflags "-H=windowsgui -X ecran.live/server-windows/internal/piece.Version=$version" \
        -o "$out/ecran-server-$version-windows-$arch-setup.exe" ./cmd/ecran-server-windows )
    rm -f "$inside/ecran-server-$arch.exe"
  done
  # What a Linux machine installs from: a package, and the image of a
  # container, a processor each, holding the program built just now.
  when=$(git -C "$root" log -1 --format=%ct)
  for arch in amd64 arm64; do
    for kind in deb image; do
      case $kind in deb) end=.deb ;; *) end=-image.tar ;; esac
      ( cd "$root/apps/server/core" &&
        GOTOOLCHAIN=$toolchain GOFLAGS=-mod=readonly CGO_ENABLED=0 go run -trimpath ./cmd/ecran-linux \
          $kind "$out/ecran-server-$version-linux-$arch" "$arch" "$version" "$when" "$root" "$out/ecran-server-$version-linux-$arch$end" )
    done
  done
  day=$(TZ=UTC0 git -C "$root" log -1 --format=%cd --date=format-local:%Y-%m-%d)
  list "$version" "$day" "$out" > "$out/ecran-$version.txt"
  echo "built from $(git -C "$root" rev-parse HEAD) with $toolchain, into $out:"
  cat "$out/ecran-$version.txt"
}

same() {
  version=$1; theirs=$2
  version_of "$version"
  [ -f "$theirs" ] || die "$theirs is no file"
  scratch=$(mktemp -d)
  trap 'rm -rf "$scratch"' EXIT
  commit=$(git -C "$root" rev-parse HEAD)
  git clone -q "$root" "$scratch/source"
  git -C "$scratch/source" checkout -q --detach "$commit"
  "$scratch/source/tools/release.sh" build "$version" "$scratch/built" > "$scratch/said"
  if cmp -s "$scratch/built/ecran-$version.txt" "$theirs"; then
    echo "the same: this machine built commit $commit into the programs that list names, byte for byte."
    echo "to sign it:  ssh-keygen -Y sign -f <the key> -n $namespace $theirs"
  else
    echo "NOT the same. The list given, and the one built here from $commit:"
    diff "$theirs" "$scratch/built/ecran-$version.txt" || true
    exit 1
  fi
}

held() {
  [ -f "$1" ] && [ -f "$2" ] || die "a list and its signature are two files"
  ssh-keygen -Y verify -f "$keys" -I "$signer" -n "$namespace" -s "$2" < "$1"
}

# Apple's notary, asked with the credential the keychain keeps under the
# profile's name: it answers once it has looked.
notarized() {
  xcrun notarytool submit "$1" --keychain-profile "$profile" --wait >&2 || die "the notary did not take $1"
}

# The Mac's app, and the disk image it is downloaded in. The server inside
# the app is the list's own program, each held to its line before Apple's
# signature is put on it. What signs is named by whoever runs this and is in
# their keychain: a Developer ID, and the profile `xcrun notarytool
# store-credentials` kept a notary's credential under. With the word `none`
# for the profile nothing is sent to Apple: such an image opens on the Mac
# it was made on and is refused on every other, and is written into no list.
mac() {
  version=$1; folder=$2; identity=$3; profile=$4
  version_of "$version"
  [ "$(uname)" = Darwin ] || die "the Mac's app is made on a Mac"
  [ -d "$folder" ] || die "$folder is no folder: the one a release was built into"
  folder=$(cd "$folder" && pwd)
  listed="$folder/ecran-$version.txt"
  image="ecran-server-$version-macos.dmg"
  [ -f "$listed" ] || die "$listed is not there: the list of the release built into the folder"
  [ ! -e "$folder/$image" ] || die "$folder/$image is there already"
  [ -z "$(git -C "$root" status --porcelain)" ] || die "the checkout has changes: the app is built from the commit the release is"
  for arch in arm64 amd64; do
    name="ecran-server-$version-macos-$arch"
    [ -f "$folder/$name" ] || die "$folder/$name is not there"
    line="$(hash_of "$folder/$name")  $(wc -c < "$folder/$name" | tr -d ' ')  $name"
    grep -qxF "$line" "$listed" || die "$name is not the program the list names: the server inside the app is the list's own"
  done
  # The root of the app's identifier: another's build says its own.
  prefix=${BUNDLE_ID_PREFIX:-live.ecran}
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  app="$work/image/Ecran Server.app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"

  # One program for both processors. Where a build puts it is the build's
  # own to say.
  ( cd "$root/apps/server/macos" && swift build -c release --arch arm64 --arch x86_64 --scratch-path "$work/build" ) >&2
  built=$(cd "$root/apps/server/macos" && swift build -c release --arch arm64 --arch x86_64 --scratch-path "$work/build" --show-bin-path)
  cp "$built/EcranServerApp" "$app/Contents/MacOS/Ecran Server"
  for arch in arm64 amd64; do
    cp "$folder/ecran-server-$version-macos-$arch" "$app/Contents/MacOS/ecran-server-$arch"
  done
  swift "$root/apps/server/macos/Config/make-icons.swift" "$work/icons" >&2
  iconutil -c icns -o "$app/Contents/Resources/AppIcon.icns" "$work/icons/AppIcon.iconset"
  cp "$work/icons/mark.png" "$work/icons/mark@2x.png" "$app/Contents/Resources/"
  cp "$root/apps/server/macos/Config/Info.plist" "$app/Contents/Info.plist"
  plutil -replace CFBundleIdentifier -string "$prefix.server" "$app/Contents/Info.plist"
  # A bundle says three numbers and nothing after them: of a beta, its
  # three numbers.
  plutil -replace CFBundleShortVersionString -string "$(numbers_of "$version")" "$app/Contents/Info.plist"
  plutil -replace CFBundleVersion -string "$(numbers_of "$version")" "$app/Contents/Info.plist"

  # Signed from the inside out: the two servers, then the app that holds
  # them. The hardened runtime and a time from Apple's own clock are what a
  # notary asks for.
  for arch in arm64 amd64; do
    codesign --force --sign "$identity" --options runtime --timestamp --identifier "$prefix.server.program" "$app/Contents/MacOS/ecran-server-$arch" >&2
  done
  codesign --force --sign "$identity" --options runtime --timestamp "$app" >&2
  codesign --verify --strict --deep "$app" >&2

  # The app is notarized and carries its ticket itself, and the image that
  # holds it too: either is then opened on a Mac that reaches nobody.
  if [ "$profile" != none ]; then
    ditto -c -k --keepParent "$app" "$work/app.zip"
    notarized "$work/app.zip"
    xcrun stapler staple "$app" >&2
  fi
  ln -s /Applications "$work/image/Applications"
  hdiutil create -quiet -volname "Ecran Server" -srcfolder "$work/image" -format UDZO -fs HFS+ "$work/$image" >&2
  codesign --sign "$identity" --timestamp "$work/$image" >&2
  if [ "$profile" = none ]; then
    # Under a name no list takes: a list is of the files named as a
    # release's are.
    mv "$work/$image" "$folder/not-notarized-$image"
    echo "made $folder/not-notarized-$image: signed, and not notarized. It opens on this Mac alone, and is in no list."
    return
  fi
  notarized "$work/$image"
  xcrun stapler staple "$work/$image" >&2
  mv "$work/$image" "$folder/$image"
  day=$(awk '$1 == "day" { print $2 }' "$listed")
  list "$version" "$day" "$folder" > "$work/list"
  mv "$work/list" "$listed"
  echo "made $folder/$image, and its line is in the list:"
  cat "$listed"
}

# Ecran for a Mac, the app that plays, and the disk image it is downloaded
# in (apps/client/mac/README.md, "A build for other Macs"). Built by Xcode for
# both processors, from a clean clone of the commit that is checked out:
# what git does not keep is not in a clone, so no machine's own settings
# are in the app (Config/Local.xcconfig), and the packages are the ones the
# kept Package.resolved names. What signs is named as for the server's
# app; `none` for the profile sends nothing to Apple, and the image is
# then in no list.
#
# The app this build is to Trakt is whoever runs this's to name, in
# TRAKT_CLIENT_ID: the repository names none, and without one the app
# shares no history.
#
# Before Apple's signature is put on it the app is held: both processors,
# the one program, the identifier and the version asked for, the licences
# of what it links; and after it, that it is the hardened runtime in the
# sandbox, with the entitlements the repository keeps and no other.
mac_app() {
  version=$1; folder=$2; identity=$3; profile=$4
  version_of "$version"
  [ "$(uname)" = Darwin ] || die "the app for a Mac is made on a Mac"
  [ -d "$folder" ] || die "$folder is no folder: the one a release was built into"
  folder=$(cd "$folder" && pwd)
  listed="$folder/ecran-$version.txt"
  image="ecran-$version-macos.dmg"
  [ "$profile" = none ] || [ -f "$listed" ] || die "$listed is not there: the list of the release built into the folder"
  [ ! -e "$folder/$image" ] && [ ! -e "$folder/not-notarized-$image" ] || die "the image is in $folder already"
  [ -z "$(git -C "$root" status --porcelain)" ] || die "the checkout has changes: the app is built from the commit that is checked out"
  prefix=${BUNDLE_ID_PREFIX:-live.ecran}
  trakt=${TRAKT_CLIENT_ID:-}
  echo "$trakt" | grep -Eq '^[A-Za-z0-9]{0,128}$' || die "TRAKT_CLIENT_ID is no client id: letters and digits"
  commit=$(git -C "$root" rev-parse HEAD)
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  source="$work/source"
  git clone -q "$root" "$source"
  git -C "$source" checkout -q --detach "$commit"

  # Signed by nobody here: the signature that counts is put on below, once
  # the app was held.
  xcodebuild -quiet -project "$source/apps/client/mac/Ecran.xcodeproj" -scheme Ecran-macOS -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath "$work/derived" -onlyUsePackageVersionsFromResolvedFile \
    ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO CODE_SIGN_IDENTITY=- \
    BUNDLE_ID_PREFIX="$prefix" TRAKT_CLIENT_ID="$trakt" build >&2
  mkdir "$work/image"
  app="$work/image/Ecran.app"
  ditto "$work/derived/Build/Products/Release/Ecran.app" "$app"
  plist="$app/Contents/Info.plist"
  # A bundle says three numbers and nothing after them: of a beta, its
  # three numbers.
  plutil -replace CFBundleShortVersionString -string "$(numbers_of "$version")" "$plist"
  plutil -replace CFBundleVersion -string "$(numbers_of "$version")" "$plist"

  # Held, before anything signs for it.
  [ "$(ls "$app/Contents/MacOS")" = Ecran ] || die "the app holds more than its one program: $(ls "$app/Contents/MacOS" | tr '\n' ' ')"
  for arch in arm64 x86_64; do
    case " $(lipo -archs "$app/Contents/MacOS/Ecran") " in *" $arch "*) ;; *) die "the app is not built for $arch" ;; esac
  done
  [ "$(plutil -extract CFBundleIdentifier raw "$plist")" = "$prefix.app" ] || die "the app is not $prefix.app"
  [ "$(plutil -extract TraktClientID raw "$plist")" = "$trakt" ] || die "the app is not the app to Trakt that was asked for"
  # The licences of what is linked into it go where the app goes, with
  # the commit a changed library is put in from.
  said="$app/Contents/Resources/Acknowledgements"
  "$source/packages/apple-player/licences.sh" held
  diff -r "$source/packages/apple-player/Licences" "$said/Licences" >&2 || die "the app does not carry the licences of what it links"
  for text in ABOUT.txt Ecran/LICENSE Ecran/NOTICE Comfortaa/OFL.txt Go/LICENSE; do
    [ -s "$said/$text" ] || die "the app does not carry $text"
  done
  echo "$commit" > "$said/REVISION"

  # Signed from the inside out: what Xcode leaves in the app's Frameworks
  # of each library it linked into the program, then the app, with the
  # hardened runtime, a time from Apple's own clock, and the entitlements
  # the repository keeps.
  entitlements="$source/apps/client/mac/Config/Ecran.entitlements"
  if [ -d "$app/Contents/Frameworks" ]; then
    for framework in "$app/Contents/Frameworks"/*; do
      codesign --force --sign "$identity" --options runtime --timestamp "$framework" >&2
    done
  fi
  codesign --force --sign "$identity" --options runtime --timestamp --entitlements "$entitlements" "$app" >&2
  codesign --verify --strict --deep "$app" >&2
  # Held again, as it is signed: what the signature itself says.
  codesign -d --entitlements - --xml "$app" > "$work/signed.plist" 2>/dev/null
  [ "$(plutil -p "$work/signed.plist")" = "$(plutil -p "$entitlements")" ] || die "the app is not signed with the entitlements the repository keeps"
  [ "$(plutil -extract 'com\.apple\.security\.app-sandbox' raw "$work/signed.plist")" = true ] || die "the app is not in the sandbox"
  codesign -d --verbose=2 "$app" 2>&1 | grep -q '^CodeDirectory.*flags=.*runtime' || die "the app is not signed for the hardened runtime"

  if [ "$profile" != none ]; then
    ditto -c -k --keepParent "$app" "$work/app.zip"
    notarized "$work/app.zip"
    xcrun stapler staple "$app" >&2
    # The Mac's own gate, asked as it asks at a first opening.
    spctl --assess --type execute "$app" >&2 || die "this Mac's own gate does not take the app"
  fi
  # In the image, beside the app: where it is dragged to, and the licences
  # once more, for whoever reads them before opening anything.
  ln -s /Applications "$work/image/Applications"
  ditto "$said" "$work/image/Acknowledgements"
  hdiutil create -quiet -volname "Ecran" -srcfolder "$work/image" -format UDZO -fs HFS+ "$work/$image" >&2
  codesign --sign "$identity" --timestamp "$work/$image" >&2
  if [ "$profile" = none ]; then
    mv "$work/$image" "$folder/not-notarized-$image"
    echo "made $folder/not-notarized-$image from $commit: signed, and not notarized. It opens on this Mac alone, and is in no list."
    return
  fi
  notarized "$work/$image"
  xcrun stapler staple "$work/$image" >&2
  mv "$work/$image" "$folder/$image"
  day=$(awk '$1 == "day" { print $2 }' "$listed")
  list "$version" "$day" "$folder" > "$work/list"
  mv "$work/list" "$listed"
  echo "made $folder/$image from $commit, and its line is in the list:"
  cat "$listed"
}

case ${1:-} in
  build) [ $# -eq 3 ] || die "build <version> <folder>"; build "$2" "$3" ;;
  same)  [ $# -eq 3 ] || die "same <version> <list>"; same "$2" "$3" ;;
  held)  [ $# -eq 3 ] || die "held <list> <signature>"; held "$2" "$3" ;;
  list)  [ $# -eq 4 ] || [ $# -eq 5 ] || die "list <version> <day> <folder> [<floors>]"; version_of "$2"; list "$2" "$3" "$4" "${5:-}" ;;
  mac)   [ $# -eq 5 ] || die "mac <version> <folder> <identity> <profile>"; mac "$2" "$3" "$4" "$5" ;;
  mac-app) [ $# -eq 5 ] || die "mac-app <version> <folder> <identity> <profile>"; mac_app "$2" "$3" "$4" "$5" ;;
  *) die "build <version> <folder> | same <version> <list> | held <list> <signature> | list <version> <day> <folder> [<floors>] | mac <version> <folder> <identity> <profile> | mac-app <version> <folder> <identity> <profile>" ;;
esac
