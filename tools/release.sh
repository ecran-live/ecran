#!/bin/bash
# A release: the server's programs, a system each, the app for a Mac, and
# the list of them that is signed (docs/spec/releases.md).
#
#   tools/release.sh build <version> <folder>   the six programs, the setups a Windows machine
#                                               installs from, the packages and the images a Linux
#                                               machine installs from, and their list, built from
#                                               this checkout, into a new folder outside it, with
#                                               nobody's signature on any of them
#   tools/release.sh setups <version> <folder>  the two setups for Windows built again, over the two
#                                               programs for Windows that are in the folder: a
#                                               release's setup holds the program as Microsoft signed
#                                               it, so it is built after that signature
#   tools/release.sh list <version> <day> <folder> [<floors>]
#                                               the list of the programs in a folder, written out;
#                                               the lowest safe version from the file named, or
#                                               from tools/release-safe.txt
#   tools/release.sh sign <list> <key> [dry-run]
#                                               the list signed, by OpenSSH's own tool, with the key
#                                               in the file named; with the word `dry-run`, for a
#                                               use that no server takes for a release's
#   tools/release.sh held <list> <signature> [dry-run]
#                                               a list held to the project's keys, by OpenSSH's own
#                                               tool
#   tools/release.sh same <version> <list> [<folder>]
#                                               the same built again, from a clean clone of the commit
#                                               that is checked out, and held to the list given: a
#                                               file nobody signed by its line, byte for byte, and a
#                                               program for Windows that Microsoft signed, out of the
#                                               folder a release's files were downloaded into, by
#                                               what is under its signature
#   tools/release.sh feed <list> <signature>    what the update feed gives of a release, written
#                                               out: the list, and its signature's lines after it
#   tools/release.sh over <what stands> <a feed's file>
#                                               whether a feed's file is put where another stands,
#                                               or the word `none`: `put`, or `same` where the very
#                                               bytes stand already; refused over a newer version,
#                                               and over the same one with other bytes
#   tools/release.sh newest <version> <version> the newer of two versions
#   tools/release.sh fetched <list>             the files of a list that are fetched from the update
#                                               feed, a name a line: those that something installs
#                                               where a server runs, the two setups for Windows and
#                                               the image for a Mac; and the image of Ecran for a
#                                               Mac, which that app fetches for itself
#   tools/release.sh together <version> <folder> <file>
#                                               the two images for Linux that are in the folder as
#                                               the one image a registry is handed, and its digest
#   tools/release.sh page <version> <list>      what a release's page says, written out: what the
#                                               list's files are for, how the list is held, and
#                                               the release's own words (docs/releases)
#   tools/release.sh mac <version> <folder> <identity> <profile> [<keychain>]
#                                               on a Mac: the app and its disk image, from the two
#                                               macOS programs of the release built into the folder,
#                                               signed with the Developer ID named, notarized with
#                                               the credential a keychain keeps under the profile's
#                                               name, and written into the folder's list
#   tools/release.sh mac-app <version> <folder> <identity> <profile> [<keychain>]
#                                               on a Mac: Ecran itself, the app that plays, and its disk
#                                               image, built from a clean clone of the commit that is
#                                               checked out, signed and notarized the same way, and
#                                               written into the folder's list
#
# A release is made by the CI, from a tag (.github/workflows/release.yml):
# `build`; then, for what a system's own gate asks a signature for,
# Microsoft's on the programs for Windows, `setups` between the two it puts
# there, and `mac` and `mac-app` on a Mac; then `list` over the files as
# they are signed, and `sign`; then the release is made public, with what
# `page` says, its image handed to the registry as `together` writes it, the
# files that `fetched` names put at the update feed where a server, or
# Ecran on a Mac, fetches them, and last what `feed` writes put there,
# where `over` lets it.
# Anybody may run `build` and `same` over what
# they downloaded, and `held`: a list's line is the tagged source, built as
# this script builds it. Two files are not held so, since each is made on
# one machine: the two images for a Mac (docs/spec/on-a-mac.md;
# apps/client/mac/README.md, "A build for other Macs").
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
rehearsal=ecran-dry-run
signer=releases@ecran.live
systems="darwin/amd64 darwin/arm64 linux/amd64 linux/arm64 windows/amd64 windows/arm64"
# Where a release is read and its image pulled from, and the most a server
# reads of the feed's answer (domain.UpdatesMost).
repository=https://github.com/ecran-live/ecran
registry=ghcr.io/ecran-live/ecran-server
feed_most=16384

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

# The Go that go.mod names: every machine builds with that one.
toolchain_of() {
  toolchain=$(awk '$1 == "toolchain" { print $2 }' "$root/apps/server/core/go.mod")
  [ -n "$toolchain" ] || die "apps/server/core/go.mod names no toolchain"
  echo "$toolchain"
}

# Go writes into a program whether the checkout was changed. A file that git
# does not know counts, and a folder built into too, were it in here.
unchanged() {
  [ -z "$(git -C "$root" status --porcelain)" ] || die "the checkout has changes, or the folder is inside it: a program built from it would say so in its bytes"
}

# What a Windows machine installs from: the app that starts the server
# there, which is its own setup, a processor each, with the program for
# Windows that is in the folder inside it. The program is put where the
# app's code takes it in from for the moment of the build, a place git does
# not look at, so that the checkout stays one without changes.
setups_over() {
  version=$1; out=$2; toolchain=$3
  inside="$root/apps/server/windows/internal/inside/server"
  trap 'rm -f "$inside"/ecran-server-*.exe' EXIT
  for arch in amd64 arm64; do
    [ -f "$out/ecran-server-$version-windows-$arch.exe" ] || die "$out/ecran-server-$version-windows-$arch.exe is not there: the program a setup holds"
    cp "$out/ecran-server-$version-windows-$arch.exe" "$inside/ecran-server-$arch.exe"
    ( cd "$root/apps/server/windows" &&
      GOTOOLCHAIN=$toolchain GOFLAGS=-mod=readonly CGO_ENABLED=0 GOOS=windows GOARCH=$arch \
        go build -trimpath -buildvcs=true -tags release -ldflags "-H=windowsgui -X ecran.live/server-windows/internal/piece.Version=$version" \
        -o "$out/ecran-server-$version-windows-$arch-setup.exe" ./cmd/ecran-server-windows )
    rm -f "$inside/ecran-server-$arch.exe"
  done
}

# The setups alone, over the two programs for Windows in a folder. A
# release's setup holds the program as Microsoft signed it, and is then
# signed itself: so it is built between the two signatures, and by anybody
# who holds a release's setup to the source.
setups() {
  version=$1; out=$2
  version_of "$version"
  [ -d "$out" ] || die "$out is no folder: the one the two programs for Windows are in"
  out=$(cd "$out" && pwd)
  unchanged
  toolchain=$(toolchain_of) || exit 1
  setups_over "$version" "$out" "$toolchain"
  echo "built from $(git -C "$root" rev-parse HEAD) with $toolchain, over the programs in $out:"
  for arch in amd64 arm64; do
    name="ecran-server-$version-windows-$arch-setup.exe"
    printf '%s  %s  %s\n' "$(hash_of "$out/$name")" "$(wc -c < "$out/$name" | tr -d ' ')" "$name"
  done
}

build() {
  version=$1; out=$2
  version_of "$version"
  [ ! -e "$out" ] || die "$out is there already: a release is built into a new folder"
  mkdir -p "$out"
  out=$(cd "$out" && pwd)
  unchanged
  toolchain=$(toolchain_of) || exit 1
  for system in $systems; do
    os=${system%/*}; arch=${system#*/}
    case $os in darwin) word=macos ;; *) word=$os ;; esac
    case $os in windows) end=.exe ;; *) end= ;; esac
    ( cd "$root/apps/server/core" &&
      GOTOOLCHAIN=$toolchain GOFLAGS=-mod=readonly CGO_ENABLED=0 GOOS=$os GOARCH=$arch \
        go build -trimpath -buildvcs=true -ldflags "-X ecran.live/server/internal/domain.Version=$version" \
        -o "$out/ecran-server-$version-$word-$arch$end" ./cmd/ecran-server )
  done
  setups_over "$version" "$out" "$toolchain"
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

# One file's line of a list, by its name.
line_of() { awk -v name="$2" 'NR > 4 && $3 == name' "$1"; }

# A release built again, and held to its list. A file that nobody signed is
# held by its line: the same hash, so the same bytes. A program for Windows
# is signed after it is built, and its line is the signed file's: it is held
# out of the folder a release's files were downloaded into, as the built one
# under a signature (apps/server/windows/cmd/same-but-signed), the setup
# built here over the signed program the release has, since that is what a
# release's setup holds. The two images for a Mac are each made on one
# machine, and nothing here holds them.
same() {
  version=$1; theirs=$2; files=${3:-}
  version_of "$version"
  [ -f "$theirs" ] || die "$theirs is no file"
  [ -z "$files" ] || [ -d "$files" ] || die "$files is no folder: the one a release's files were downloaded into"
  [ -z "$files" ] || files=$(cd "$files" && pwd)
  scratch=$(mktemp -d)
  trap 'rm -rf "$scratch"' EXIT
  commit=$(git -C "$root" rev-parse HEAD)
  git clone -q "$root" "$scratch/source"
  git -C "$scratch/source" checkout -q --detach "$commit"
  "$scratch/source/tools/release.sh" build "$version" "$scratch/built" > "$scratch/said"
  ours="$scratch/built/ecran-$version.txt"
  if cmp -s "$ours" "$theirs"; then
    echo "the same: this machine built commit $commit into the programs that list names, byte for byte."
    return
  fi
  head -4 "$theirs" > "$scratch/theirs.head"; head -4 "$ours" > "$scratch/ours.head"
  if ! cmp -s "$scratch/theirs.head" "$scratch/ours.head"; then
    echo "NOT the same. The first lines of the list given, and of the one built here from $commit:"
    diff "$scratch/theirs.head" "$scratch/ours.head" || true
    exit 1
  fi
  toolchain=$(toolchain_of) || exit 1
  over=
  if [ -n "$files" ] && [ -f "$files/ecran-server-$version-windows-amd64.exe" ] && [ -f "$files/ecran-server-$version-windows-arm64.exe" ]; then
    mkdir "$scratch/over"
    cp "$files/ecran-server-$version-windows-amd64.exe" "$files/ecran-server-$version-windows-arm64.exe" "$scratch/over/"
    "$scratch/source/tools/release.sh" setups "$version" "$scratch/over" > "$scratch/said.setups"
    over=$scratch/over
  fi
  wrong=0; unseen=0
  for name in $( { awk 'NR > 4 { print $3 }' "$theirs"; awk 'NR > 4 { print $3 }' "$ours"; } | LC_ALL=C sort -u); do
    mine=$(line_of "$ours" "$name"); yours=$(line_of "$theirs" "$name")
    if [ "$mine" = "$yours" ]; then
      echo "the same                     $name"
      continue
    fi
    case $name in
      *.dmg)
        if [ -z "$mine" ]; then
          echo "not held                     $name: an image for a Mac is made on one machine"
          unseen=$((unseen + 1))
          continue
        fi ;;
      ecran-server-"$version"-windows-*.exe)
        if [ -n "$mine" ] && [ -n "$yours" ] && [ -z "$files" ]; then
          echo "not looked at                $name: signed after it was built; name the folder the release's files are in"
          unseen=$((unseen + 1))
          continue
        fi
        if [ -n "$mine" ] && [ -n "$yours" ] && [ -f "$files/$name" ]; then
          if [ "$(hash_of "$files/$name")  $(wc -c < "$files/$name" | tr -d ' ')  $name" != "$yours" ]; then
            echo "NOT the list's own           $name, as it is in $files"
            wrong=1
            continue
          fi
          case $name in *-setup.exe) built=$over/$name ;; *) built=$scratch/built/$name ;; esac
          if [ -f "$built" ] && ( cd "$scratch/source/apps/server/windows" && GOTOOLCHAIN=$toolchain GOFLAGS=-mod=readonly go run ./cmd/same-but-signed "$files/$name" "$built" ); then
            echo "the same, under a signature  $name"
            continue
          fi
        fi ;;
    esac
    echo "NOT the same                 $name"
    wrong=1
  done
  if [ "$wrong" != 0 ]; then
    echo "NOT the same: this machine built commit $commit into other files than that list names."
    exit 1
  fi
  echo "the same, but for $unseen that nothing here holds: this machine built commit $commit into the files that list names."
}

# What a signature is made for, and held for: a release's list, or with the
# word `dry-run` a list that is no release's. The name is inside what is
# signed, and a server takes the first alone.
use_of() {
  case ${1:-} in
    '') echo "$namespace" ;;
    dry-run) echo "$rehearsal" ;;
    *) die "\"$1\" is no use of a signature: nothing, or dry-run" ;;
  esac
}

# The list signed with the key in a file, which is whoever runs this's to
# keep: the signature is written beside the list.
sign() {
  use=$(use_of "${3:-}") || exit 1
  [ -f "$1" ] && [ -f "$2" ] || die "a list and a key are two files"
  [ ! -e "$1.sig" ] || die "$1.sig is there already"
  ssh-keygen -Y sign -f "$2" -n "$use" "$1"
}

held() {
  use=$(use_of "${3:-}") || exit 1
  [ -f "$1" ] && [ -f "$2" ] || die "a list and its signature are two files"
  ssh-keygen -Y verify -f "$keys" -I "$signer" -n "$use" -s "$2" < "$1"
}

# What the update feed gives of a release: the list, and after it the lines
# of its signature, one file. A server takes the two apart at the
# signature's first line, and reads no more of an answer than so many bytes.
feed() {
  [ -f "$1" ] && [ -f "$2" ] || die "a list and its signature are two files"
  [ "$(head -n 1 "$2")" = "-----BEGIN SSH SIGNATURE-----" ] || die "$2 is no signature as OpenSSH writes one"
  [ "$(tail -c 1 "$1" | wc -l | tr -d ' ')" = 1 ] || die "$1 does not end its last line"
  size=$(( $(wc -c < "$1") + $(wc -c < "$2") ))
  [ "$size" -le "$feed_most" ] || die "the list and its signature are $size bytes: a server reads $feed_most of the feed's answer and no more"
  cat "$1" "$2"
}

# The version a feed's file is of: its second line.
feed_version() { awk 'NR == 2 && $1 == "version" && NF == 2 { print $2 }' "$1"; }

# Whether a feed's file is put where another stands. The feed does not take
# back what it said: a list is not put over one of a newer version, whichever
# run ends last, nor over its own version with other bytes, since a version
# is one release. What stands and is no list is put over: that is its mend.
over() {
  stands=$1; new=$2
  [ -f "$new" ] || die "$new is not there: a feed's file"
  version=$(feed_version "$new")
  version_of "$version"
  if [ "$stands" = none ]; then echo put; return; fi
  [ -f "$stands" ] || die "$stands is not there: what stands at the feed, or the word none"
  if cmp -s "$stands" "$new"; then echo same; return; fi
  there=$(feed_version "$stands")
  if ! is_version "$there"; then echo put; return; fi
  [ "$(kind_of "$there")" = "$(kind_of "$version")" ] || die "what stands is the list of $there, and this one is of $version: a list is put at the address of its own kind"
  [ "$(order_of "$there")" \< "$(order_of "$version")" ] || die "the list of $there stands there, with other bytes, and is not older than $version: the feed does not take back what it said, and a version is one release"
  echo put
}

# The files of a list that are fetched from the update feed. Those that
# something installs where a server runs, which are the two setups for
# Windows and the image for a Mac, each by the name a server writes for it;
# and the image of Ecran for a Mac, the app that plays, which asks the feed
# itself and fetches its own, by the name that app writes for it. A list
# that lacks one is no release's: a server or an app there would be told of
# a version it cannot fetch.
fetched() {
  [ -f "$1" ] || die "$1 is no list"
  version=$(feed_version "$1")
  version_of "$version"
  for arch in amd64 arm64; do
    name=ecran-server-$version-windows-$arch-setup.exe
    [ "$(awk -v name="$name" 'NR > 4 && NF == 3 && $3 == name' "$1" | wc -l | tr -d ' ')" = 1 ] || die "the list of $version does not name $name, which a server on Windows fetches"
    echo "$name"
  done
  name=ecran-server-$version-macos.dmg
  [ "$(awk -v name="$name" 'NR > 4 && NF == 3 && $3 == name' "$1" | wc -l | tr -d ' ')" = 1 ] || die "the list of $version does not name $name, which a server on a Mac fetches"
  echo "$name"
  name=ecran-$version-macos.dmg
  [ "$(awk -v name="$name" 'NR > 4 && NF == 3 && $3 == name' "$1" | wc -l | tr -d ' ')" = 1 ] || die "the list of $version does not name $name, which Ecran on a Mac fetches"
  echo "$name"
}

# The newer of two versions, as versions are ordered: a stable release
# after every beta of its three numbers.
newest() {
  version_of "$1"; version_of "$2"
  if [ "$(order_of "$1")" \< "$(order_of "$2")" ]; then echo "$2"; else echo "$1"; fi
}

# The two images for Linux as the one a registry is handed under the
# release's version: the files' own parts, and a list over them. What it
# says is the digest a registry then says the image has.
together() {
  version=$1; folder=$2; out=$3
  version_of "$version"
  [ ! -e "$out" ] || die "$out is there already"
  folder=$(cd "$folder" && pwd) || exit 1
  case $out in /*) ;; *) out=$PWD/$out ;; esac
  toolchain=$(toolchain_of) || exit 1
  ( cd "$root/apps/server/core" &&
    GOTOOLCHAIN=$toolchain GOFLAGS=-mod=readonly CGO_ENABLED=0 go run -trimpath ./cmd/ecran-linux together \
      "$folder/ecran-server-$version-linux-amd64-image.tar" "$folder/ecran-server-$version-linux-arm64-image.tar" "$out" )
}

# What a release's page says: of a beta that it is one, which file is for
# what, out of the list, how the list is held, and under them the release's
# own words, which a person writes into docs/releases before the tag.
page() {
  version=$1; listed=$2
  version_of "$version"
  [ -f "$listed" ] || die "$listed is not there: the release's list"
  [ "$(feed_version "$listed")" = "$version" ] || die "$listed is not the list of $version"
  words="$root/docs/releases/$version.md"
  [ -s "$words" ] || die "docs/releases/$version.md is not there: what is in the release, written before its tag"
  has() { [ -n "$(line_of "$listed" "$1")" ]; }
  row() { printf '| %s | %s |\n' "$1" "$2"; }
  at="$repository/blob/v$version"
  if [ "$(kind_of "$version")" = beta ]; then
    echo "> **This is a beta.** It is released to be tried before the stable release of $(numbers_of "$version"), and may have faults that a stable release would not. A server whose owner chose the channel \"Beta\" is told of it; one on \"Stable\" is not."
    echo
  fi
  echo "## What to download"
  echo
  row "To have" "Take"
  row "---" "---"
  ! has "ecran-server-$version-macos.dmg" || row "The server on a Mac, as an app in the menu bar" "\`ecran-server-$version-macos.dmg\`"
  ! has "ecran-$version-macos.dmg" || row "Ecran on a Mac, the app that plays" "\`ecran-$version-macos.dmg\`"
  ! has "ecran-server-$version-windows-amd64-setup.exe" || row "The server on Windows" "\`ecran-server-$version-windows-amd64-setup.exe\`, or \`ecran-server-$version-windows-arm64-setup.exe\` on ARM"
  ! has "ecran-server-$version-linux-amd64.deb" || row "The server on Debian or Ubuntu" "\`ecran-server-$version-linux-amd64.deb\`, or \`ecran-server-$version-linux-arm64.deb\` on ARM"
  ! has "ecran-server-$version-linux-amd64-image.tar" || row "The server in a container" "\`docker pull $registry:$version\`, or for \`docker load\` the file \`ecran-server-$version-linux-amd64-image.tar\`, on ARM \`ecran-server-$version-linux-arm64-image.tar\`"
  row "The server's bare program" "\`ecran-server-$version-<system>-<processor>\`, with \`.exe\` after it for Windows"
  echo
  echo "[How each is installed, and what was run of it]($at/docs/server/installing.md)."
  echo
  echo "## That a file is the project's"
  echo
  echo "\`ecran-$version.txt\` lists every file of the release with its size and its SHA-256, and \`ecran-$version.txt.sig\` is the project's signature over that list. [How both are held, and how the same bytes are built from the tag]($at/docs/spec/releases.md)."
  echo
  echo "## What is in this release"
  echo
  cat "$words"
}

# Apple's notary, asked with the credential a keychain keeps under the
# profile's name: the login keychain, or the one named.
notary() {
  if [ -n "$keychain" ]; then
    xcrun notarytool "$@" --keychain-profile "$profile" --keychain "$keychain" --output-format json
  else
    xcrun notarytool "$@" --keychain-profile "$profile" --output-format json
  fi
}

# One member of the notary's answer, whatever it printed beside it.
answered() { tr -d '\n' | sed -n 's/^[^{]*\({.*}\)[^}]*$/\1/p' | plutil -extract "$1" raw -o - - 2>/dev/null; }

# A file sent to the notary, and its answer waited for. The two are two
# calls: a machine that loses its network while Apple looks has ended the
# wait and not what was sent, so the wait is taken up again by what was
# sent's own id, and an upload that got no id is made again.
notarized() {
  sent=
  for try in 1 2 3; do
    sent=$(notary submit "$1" 2>/dev/null | answered id) || sent=
    [ -z "$sent" ] || break
    echo "release: the notary took no upload of $1 ($try of 3)" >&2
    sleep 30
  done
  [ -n "$sent" ] || die "the notary took no upload of $1"
  state=
  for try in 1 2 3 4 5; do
    state=$(notary wait "$sent" 2>/dev/null | answered status) || state=
    [ -z "$state" ] || break
    echo "release: the wait for the notary's answer ended without one ($try of 5)" >&2
    sleep 30
  done
  if [ "$state" != Accepted ]; then
    notary log "$sent" >&2 || true
    die "the notary did not take $1: ${state:-no answer}"
  fi
}

# What an older Ecran for a Mac asks the system of a newer one before it is
# put in its place: a Developer ID's, of this team, under this identifier.
developer_id_of() {
  echo "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"$1\" and identifier \"$2\""
}

# Apple's clock is asked for the time of a signature, which a notary wants:
# not of one made with no identity (`-`), which nobody is asked for.
stamp_of() { case $1 in -) echo --timestamp=none ;; *) echo --timestamp ;; esac; }

# The Mac's app, and the disk image it is downloaded in. The server inside
# the app is the list's own program, each held to its line before Apple's
# signature is put on it. What signs is named by whoever runs this and is in
# a keychain: a Developer ID, and the profile `xcrun notarytool
# store-credentials` kept a notary's credential under; the login keychain,
# or one named after them, which the CI makes for one run and takes away.
# With the word `none` for the profile nothing is sent to Apple: such an
# image opens on the Mac it was made on and is refused on every other, and
# is written into no list. With `-` for the identity nobody signs at all.
mac() {
  version=$1; folder=$2; identity=$3; profile=$4; keychain=${5:-}
  [ "$identity" != - ] || [ "$profile" = none ] || die "the notary takes nothing that nobody signed"
  stamp=$(stamp_of "$identity")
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
  # And the version whole under a key of the app's own, which the app reads
  # to know a newer one from an older.
  plutil -replace EcranVersion -string "$version" "$app/Contents/Info.plist"

  # Signed from the inside out: the two servers, then the app that holds
  # them. The hardened runtime and a time from Apple's own clock are what a
  # notary asks for.
  for arch in arm64 amd64; do
    codesign --force --sign "$identity" --options runtime $stamp --identifier "$prefix.server.program" "$app/Contents/MacOS/ecran-server-$arch" >&2
  done
  codesign --force --sign "$identity" --options runtime $stamp "$app" >&2
  codesign --verify --strict --deep "$app" >&2
  # The app lets a newer one take its place only where the system says that
  # the same team signed it, as a Developer ID's app under the app's own
  # identifier. A release's app is held to those very words as it is signed:
  # one that no older app would take is no release's. What nobody signed has
  # no team, and installs nothing.
  if [ "$identity" != - ]; then
    team=$(codesign -dv "$app" 2>&1 | awk -F= '$1 == "TeamIdentifier" { print $2 }')
    codesign --verify -R="anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"$team\" and identifier \"$prefix.server\"" "$app" >&2 \
      || die "the app is not signed as an older one of it asks: a Developer ID's, of one team, under $prefix.server"
  fi

  # The app is notarized and carries its ticket itself, and the image that
  # holds it too: either is then opened on a Mac that reaches nobody.
  if [ "$profile" != none ]; then
    ditto -c -k --keepParent "$app" "$work/app.zip"
    notarized "$work/app.zip"
    xcrun stapler staple "$app" >&2
  fi
  ln -s /Applications "$work/image/Applications"
  hdiutil create -quiet -volname "Ecran Server" -srcfolder "$work/image" -format UDZO -fs HFS+ "$work/$image" >&2
  codesign --sign "$identity" $stamp "$work/$image" >&2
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
# the one program and the one installer in it, the identifiers and the
# version asked for, the licences of what it links; and after it, that it
# is the hardened runtime in the sandbox, with the entitlements the
# repository keeps and no other, that the installer in it has no
# entitlement at all, and that both are signed as an older Ecran asks of a
# newer one before it lets it take its place.
mac_app() {
  version=$1; folder=$2; identity=$3; profile=$4; keychain=${5:-}
  [ "$identity" != - ] || [ "$profile" = none ] || die "the notary takes nothing that nobody signed"
  stamp=$(stamp_of "$identity")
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
  # And the version whole under a key of the app's own, which the installer
  # in it reads to know a newer one from an older.
  plutil -replace EcranVersion -string "$version" "$plist"
  # The installer: the one program of the app that is outside the sandbox.
  installer="$app/Contents/XPCServices/EcranInstaller.xpc"

  # Held, before anything signs for it.
  [ "$(ls "$app/Contents/MacOS")" = Ecran ] || die "the app holds more than its one program: $(ls "$app/Contents/MacOS" | tr '\n' ' ')"
  [ "$(ls "$app/Contents/XPCServices")" = EcranInstaller.xpc ] || die "the app holds more than its one installer: $(ls "$app/Contents/XPCServices" | tr '\n' ' ')"
  [ "$(ls "$installer/Contents/MacOS")" = EcranInstaller ] || die "the installer holds more than its one program: $(ls "$installer/Contents/MacOS" | tr '\n' ' ')"
  for arch in arm64 x86_64; do
    case " $(lipo -archs "$app/Contents/MacOS/Ecran") " in *" $arch "*) ;; *) die "the app is not built for $arch" ;; esac
    case " $(lipo -archs "$installer/Contents/MacOS/EcranInstaller") " in *" $arch "*) ;; *) die "the installer is not built for $arch" ;; esac
  done
  [ "$(plutil -extract CFBundleIdentifier raw "$plist")" = "$prefix.app" ] || die "the app is not $prefix.app"
  [ "$(plutil -extract CFBundleIdentifier raw "$installer/Contents/Info.plist")" = "$prefix.app.installer" ] || die "the installer is not $prefix.app.installer"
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
  # of each library it linked into the program, the installer, then the
  # app, with the hardened runtime, a time from Apple's own clock, and the
  # entitlements the repository keeps. The installer is signed with none:
  # that is what leaves it outside the sandbox.
  entitlements="$source/apps/client/mac/Config/Ecran.entitlements"
  if [ -d "$app/Contents/Frameworks" ]; then
    for framework in "$app/Contents/Frameworks"/*; do
      codesign --force --sign "$identity" --options runtime $stamp "$framework" >&2
    done
  fi
  codesign --force --sign "$identity" --options runtime $stamp "$installer" >&2
  codesign --force --sign "$identity" --options runtime $stamp --entitlements "$entitlements" "$app" >&2
  codesign --verify --strict --deep "$app" >&2
  # Held again, as it is signed: what the signature itself says.
  codesign -d --entitlements - --xml "$app" > "$work/signed.plist" 2>/dev/null
  [ "$(plutil -p "$work/signed.plist")" = "$(plutil -p "$entitlements")" ] || die "the app is not signed with the entitlements the repository keeps"
  [ "$(plutil -extract 'com\.apple\.security\.app-sandbox' raw "$work/signed.plist")" = true ] || die "the app is not in the sandbox"
  codesign -d --verbose=2 "$app" 2>&1 | grep -q '^CodeDirectory.*flags=.*runtime' || die "the app is not signed for the hardened runtime"
  # The installer's signature says no entitlement, or an empty list of them.
  codesign -d --entitlements - --xml "$installer" > "$work/installer.plist" 2>/dev/null || true
  [ ! -s "$work/installer.plist" ] || [ "$(plutil -p "$work/installer.plist")" = "$(printf '{\n}')" ] || die "the installer is signed with an entitlement: it has none"
  codesign -d --verbose=2 "$installer" 2>&1 | grep -q '^CodeDirectory.*flags=.*runtime' || die "the installer is not signed for the hardened runtime"
  # An older Ecran lets a newer one take its place only where the system
  # says that the same team signed the app and the installer in it, each as
  # a Developer ID's under its own identifier. A release's app is held to
  # those very words as it is signed: one that no older app would take is no
  # release's. What nobody signed has no team, and installs nothing.
  if [ "$identity" != - ]; then
    team=$(codesign -dv "$app" 2>&1 | awk -F= '$1 == "TeamIdentifier" { print $2 }')
    codesign --verify -R="$(developer_id_of "$team" "$prefix.app")" "$app" >&2 \
      || die "the app is not signed as an older one of it asks: a Developer ID's, of one team, under $prefix.app"
    codesign --verify -R="$(developer_id_of "$team" "$prefix.app.installer")" "$installer" >&2 \
      || die "the installer is not signed as an older one of it asks: a Developer ID's, of the app's team, under $prefix.app.installer"
  fi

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
  codesign --sign "$identity" $stamp "$work/$image" >&2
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
  setups) [ $# -eq 3 ] || die "setups <version> <folder>"; setups "$2" "$3" ;;
  same)  [ $# -eq 3 ] || [ $# -eq 4 ] || die "same <version> <list> [<folder>]"; same "$2" "$3" "${4:-}" ;;
  sign)  [ $# -eq 3 ] || [ $# -eq 4 ] || die "sign <list> <key> [dry-run]"; sign "$2" "$3" "${4:-}" ;;
  held)  [ $# -eq 3 ] || [ $# -eq 4 ] || die "held <list> <signature> [dry-run]"; held "$2" "$3" "${4:-}" ;;
  list)  [ $# -eq 4 ] || [ $# -eq 5 ] || die "list <version> <day> <folder> [<floors>]"; version_of "$2"; list "$2" "$3" "$4" "${5:-}" ;;
  feed)  [ $# -eq 3 ] || die "feed <list> <signature>"; feed "$2" "$3" ;;
  over)  [ $# -eq 3 ] || die "over <what stands, or none> <a feed's file>"; over "$2" "$3" ;;
  newest) [ $# -eq 3 ] || die "newest <version> <version>"; newest "$2" "$3" ;;
  fetched) [ $# -eq 2 ] || die "fetched <list>"; fetched "$2" ;;
  together) [ $# -eq 4 ] || die "together <version> <folder> <file>"; together "$2" "$3" "$4" ;;
  page)  [ $# -eq 3 ] || die "page <version> <list>"; page "$2" "$3" ;;
  mac)   [ $# -eq 5 ] || [ $# -eq 6 ] || die "mac <version> <folder> <identity> <profile> [<keychain>]"; mac "$2" "$3" "$4" "$5" "${6:-}" ;;
  mac-app) [ $# -eq 5 ] || [ $# -eq 6 ] || die "mac-app <version> <folder> <identity> <profile> [<keychain>]"; mac_app "$2" "$3" "$4" "$5" "${6:-}" ;;
  *) die "build <version> <folder> | setups <version> <folder> | same <version> <list> [<folder>] | sign <list> <key> [dry-run] | held <list> <signature> [dry-run] | list <version> <day> <folder> [<floors>] | feed <list> <signature> | over <what stands, or none> <a feed's file> | newest <version> <version> | fetched <list> | together <version> <folder> <file> | page <version> <list> | mac <version> <folder> <identity> <profile> [<keychain>] | mac-app <version> <folder> <identity> <profile> [<keychain>]" ;;
esac
