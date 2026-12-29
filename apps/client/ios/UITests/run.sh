#!/bin/sh
# Runs the end-to-end spec of the app for iPhone and iPad: starts a stage
# (`stage.sh`: the real server and the stand-in plugin on this Mac alone,
# the server's owner made), runs the spec against it in a simulator, and
# ends it, whatever the spec found.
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
. "$here/UITests/stage.sh"

# xcodebuild hands what begins with TEST_RUNNER_ to the spec, without it.
TEST_RUNNER_ECRAN_STAGE_SERVER=$stage_server TEST_RUNNER_ECRAN_STAGE_CONTROL=$stage_control \
    TEST_RUNNER_ECRAN_STAGE_PASSWORD=$stage_password \
    xcodebuild -project "$here/Ecran.xcodeproj" -scheme Ecran-iOS \
    -destination "${ECRAN_SIMULATOR:-platform=iOS Simulator,name=iPhone 16,OS=18.6}" \
    -derivedDataPath "$here/build/DerivedData" test "$@"
