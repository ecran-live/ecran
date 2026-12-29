#!/bin/sh
# Holds the Swift package's ways to a server against a real one, with no
# screen: starts a stage (`stage.sh`), runs the package's `StageTests`
# against it, and ends it, whatever they found. Seconds, where the app's
# own spec is a minute, and neither the pointer nor the keyboard is taken:
# a device paired by a code, the server's rows, a film's versions, a
# file's bytes over a connection held to the server's key, and who is
# refused. Then the same against a stage whose server was given no key
# for its catalogue (`KeylessStageTests`): what it says of the titles its
# own folders hold, and that it says so of everything else.
#
#     apps/client/mac/UITests/kit.sh [arguments for swift test]
#
# It needs Go and Swift.
set -eu

here=$(cd "$(dirname "$0")/.." && pwd)
. "$here/UITests/stage.sh"

ECRAN_STAGE_SERVER=$stage_server ECRAN_STAGE_CONTROL=$stage_control \
    swift test --package-path "$here/../../../packages/apple-kit" --filter StageTests "$@"

# A second stage, of its own, beside the first: started and ended in a
# shell of its own, so that each is ended by whoever started it.
(
    ECRAN_STAGE_KEYLESS=1
    . "$here/UITests/stage.sh"
    ECRAN_STAGE_KEYLESS=1 ECRAN_STAGE_SERVER=$stage_server ECRAN_STAGE_CONTROL=$stage_control \
        swift test --package-path "$here/../../../packages/apple-kit" --filter KeylessStageTests "$@"
)
