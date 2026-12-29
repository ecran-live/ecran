#!/bin/sh
# Runs the Mac app's end-to-end spec: starts a stage (`stage.sh`: the real
# server and the stand-in plugin on this Mac alone, the server's owner
# made), runs the spec against it, and ends it, whatever the spec found.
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
. "$here/UITests/stage.sh"

# xcodebuild hands what begins with TEST_RUNNER_ to the spec, without it.
TEST_RUNNER_ECRAN_STAGE_SERVER=$stage_server TEST_RUNNER_ECRAN_STAGE_CONTROL=$stage_control \
    TEST_RUNNER_ECRAN_STAGE_PASSWORD=$stage_password \
    TEST_RUNNER_ECRAN_APP=${ECRAN_APP:-} \
    xcodebuild -project "$here/Ecran.xcodeproj" -scheme Ecran-macOS -destination 'platform=macOS' \
    -derivedDataPath "$here/build/DerivedData" test "$@"
