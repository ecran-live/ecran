#!/bin/sh
# Holds the kit's ways to a server against a real one, with no device and
# no screen: starts a stage (`stage.sh`), runs the kit's tests of a stage
# against it, and ends it, whatever they found. A device paired by a
# code, the server's rows, its shelves, a title and a picture over a
# connection held to the server's key, and who is refused. Then the same
# against a stage whose server was given no key for its catalogue, and
# against one left at its first start.
#
#     apps/client/flutter/tool/kit-against-a-stage.sh
#
# It needs Go and Flutter.
set -eu

here=$(cd "$(dirname "$0")/.." && pwd)

(
    . "$here/tool/stage.sh"
    cd "$here/kit"
    ECRAN_STAGE_SERVER=$stage_server ECRAN_STAGE_CONTROL=$stage_control flutter test test/stage
)

# A second stage, of its own: started and ended in a shell of its own, so
# that each is ended by whoever started it.
(
    ECRAN_STAGE_KEYLESS=1
    . "$here/tool/stage.sh"
    cd "$here/kit"
    ECRAN_STAGE_KEYLESS=1 ECRAN_STAGE_SERVER=$stage_server ECRAN_STAGE_CONTROL=$stage_control flutter test test/stage
)

# A third, left at its first start.
(
    ECRAN_STAGE_NO_OWNER=1
    . "$here/tool/stage.sh"
    cd "$here/kit"
    ECRAN_STAGE_NO_OWNER=1 ECRAN_STAGE_SERVER=$stage_server ECRAN_STAGE_CONTROL=$stage_control flutter test test/stage
)
