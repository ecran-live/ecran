#!/bin/sh
# Runs the Mac app's end-to-end spec: starts a stage (`stage.sh`: the real
# server and the stand-in plugin on this Mac alone, the server's owner
# made) and a second left at its first start, runs the spec against
# them, and ends them, whatever the spec found. The second's word goes
# from the stage to the spec, and is said nowhere.
#
#     apps/client/mac/UITests/run.sh [arguments for xcodebuild, as -only-testing:…]
#
# With ECRAN_APP set to the path of an Ecran.app, the spec drives that
# app and not the one Xcode builds for it: a build for other Macs, as it
# is signed and handed on.
#
# The spec takes the pointer and the keyboard while it runs, and macOS
# may ask once whether UI testing is allowed. It needs Go, Xcode, and the
# project made by xcodegen.
set -eu

here=$(cd "$(dirname "$0")/.." && pwd)

# Two stages: one left at its first start, for the part of the spec that
# makes a server with no owner its owner's, and the one every other part
# is driven against. Each start of `stage.sh` says how its own stage is
# ended; here both are, whatever the spec found.
ECRAN_STAGE_NO_OWNER=1
. "$here/UITests/stage.sh"
new_stage=$stage new_work=$work new_server=$stage_server new_word=$stage_word
ECRAN_STAGE_NO_OWNER=
. "$here/UITests/stage.sh"
trap 'kill "$stage" "$new_stage" 2>/dev/null || true; wait "$stage" "$new_stage" 2>/dev/null || true; rm -rf "$work" "$new_work"' EXIT INT TERM

# xcodebuild hands what begins with TEST_RUNNER_ to the spec, without it.
TEST_RUNNER_ECRAN_STAGE_SERVER=$stage_server TEST_RUNNER_ECRAN_STAGE_CONTROL=$stage_control \
    TEST_RUNNER_ECRAN_STAGE_PASSWORD=$stage_password \
    TEST_RUNNER_ECRAN_STAGE_NO_OWNER_SERVER=$new_server TEST_RUNNER_ECRAN_STAGE_WORD=$new_word \
    TEST_RUNNER_ECRAN_APP=${ECRAN_APP:-} \
    xcodebuild -project "$here/Ecran.xcodeproj" -scheme Ecran-macOS -destination 'platform=macOS' \
    -derivedDataPath "$here/build/DerivedData" test "$@"
