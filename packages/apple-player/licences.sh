#!/bin/sh
# The licence texts of what the player's package links through MPVKit:
# each fetched from the library's own source, at the version MPVKit's
# build names for the tag Package.swift pins. A built app that is handed
# on carries the folder they are in, Licences, whole
# (THIRD-PARTY-NOTICES.md, "If you hand a build on").
#
#   packages/apple-player/licences.sh         Licences/texts written anew, whole
#   packages/apple-player/licences.sh held    asks nobody: Licences/libraries.json and the texts held to each other
#
# The texts are made by this and never edited. A pin that changes
# changes the versions here, then libraries.json, then the notices.
#
# Where a version is a commit: uavs3d is built from its main branch as
# it stood (the commit named is the last that changed its licence), and
# LuaJIT from its branch v2.1, whose version is its commit's own second.
# glslang, SPIRV-Tools and SPIRV-Cross are the commits Shaderc and
# MoltenVK name at their versions.
set -eu

here=$(cd "$(dirname "$0")" && pwd)/Licences
die() { echo "licences: $*" >&2; exit 1; }

# What libraries.json names, and what texts/ holds: the same files.
held() {
  named=$(grep -o '"[A-Za-z0-9._-]*\.txt"' "$here/libraries.json" | tr -d '"' | LC_ALL=C sort -u)
  kept=$(cd "$here/texts" && LC_ALL=C ls | LC_ALL=C sort)
  [ -n "$named" ] || die "libraries.json names no text"
  [ "$named" = "$kept" ] || die "libraries.json and texts/ do not name the same files"
  for name in $kept; do
    [ -s "$here/texts/$name" ] || die "texts/$name is empty"
  done
}

if [ "${1:-}" = held ]; then
  held
  exit 0
fi
[ $# -eq 0 ] || die "no word, or held"

github=https://raw.githubusercontent.com
made=$(mktemp -d)
trap 'rm -rf "$made"' EXIT

get() {
  curl -fsSL --max-time 60 -o "$made/$1" "$2" || die "$2 was not fetched"
  [ -s "$made/$1" ] || die "$2 is empty"
}

# The GNU licences, as FFmpeg carries them, and Apache's, as MoltenVK does.
get LGPL-3.0.txt     "$github/FFmpeg/FFmpeg/n9.0.2/COPYING.LGPLv3"
get GPL-3.0.txt      "$github/FFmpeg/FFmpeg/n9.0.2/COPYING.GPLv3"
get LGPL-2.1.txt     "$github/FFmpeg/FFmpeg/n9.0.2/COPYING.LGPLv2.1"
get Apache-2.0.txt   "$github/KhronosGroup/MoltenVK/v1.4.2/LICENSE"

# What each library says of itself.
get mpv.txt          "$github/mpv-player/mpv/v0.41.0/Copyright"
get FFmpeg.txt       "$github/FFmpeg/FFmpeg/n9.0.2/LICENSE.md"
get libass.txt       "$github/libass/libass/0.17.5/COPYING"
get FreeType.txt     "$github/freetype/freetype/VER-2-14-3/LICENSE.TXT"
get FreeType-FTL.txt "$github/freetype/freetype/VER-2-14-3/docs/FTL.TXT"
get HarfBuzz.txt     "$github/harfbuzz/harfbuzz/14.2.0/COPYING"
get libunibreak.txt  "$github/adah1972/libunibreak/libunibreak_6_1/LICENCE"
get Nettle.txt       "https://git.lysator.liu.se/nettle/nettle/-/raw/nettle_3.10_release_20240616/README"
get GMP.txt          "$github/alisw/GMP/v6.2.1/README"
get dav1d.txt        "$github/videolan/dav1d/1.5.3/COPYING"
get uavs3d.txt       "$github/uavs3/uavs3d/74109648c0f67fded6598ccdf37dd1c75a21c0e6/COPYING"
get libdovi.txt      "$github/quietvoid/dovi_tool/libdovi-3.3.2/dolby_vision/LICENSE"
get uchardet.txt     "https://gitlab.freedesktop.org/uchardet/uchardet/-/raw/v0.0.8/COPYING"
get LittleCMS.txt    "$github/mm2/Little-CMS/lcms2.17/LICENSE"
get glslang.txt      "$github/KhronosGroup/glslang/7a47e2531cb334982b2a2dd8513dca0a3de4373d/LICENSE.txt"
get LuaJIT.txt       "$github/LuaJIT/LuaJIT/2460b3ff93a1c955de3d62cfc825de7d68dc272e/COPYRIGHT"

rm -rf "$here/texts"
mkdir "$here/texts"
cp "$made"/*.txt "$here/texts/"
held
echo "licences: $(ls "$here/texts" | wc -l | tr -d ' ') texts, in $here/texts"
