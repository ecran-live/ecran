#!/bin/sh
# Runs the end-to-end spec of the app for iPhone and iPad: starts a stage
# (`stage.sh`: the real server and the stand-in plugin on this Mac alone,
# the server's owner made) and a second left at its first start, runs
# the spec against them in a simulator, and ends them, whatever the spec
# found. The second's word goes from the stage to the spec, and is said
# nowhere.
#
#     apps/client/ios/UITests/run.sh [arguments for xcodebuild, as -only-testing:…]
#
# The simulator is the one ECRAN_SIMULATOR names, as xcodebuild takes a
# destination; an iPhone unless told:
#
#     ECRAN_SIMULATOR='platform=iOS Simulator,name=iPad Air 11-inch (M3),OS=18.6' apps/client/ios/UITests/run.sh
#
# A simulator reaches this Mac's own 127.0.0.1, where the stage listens.
# Nothing of the Mac's screen, pointer or keyboard is taken: the
# simulator needs no window. It needs Go, Xcode with a simulator's
# runtime for iOS, and the project made by xcodegen.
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
    xcodebuild -project "$here/Ecran.xcodeproj" -scheme Ecran-iOS \
    -destination "${ECRAN_SIMULATOR:-platform=iOS Simulator,name=iPhone 16,OS=18.6}" \
    -derivedDataPath "$here/build/DerivedData" test "$@"
