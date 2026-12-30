# Starts a stage for whoever reads this file into its own script (`. stage.sh`,
# with `here` set to apps/client/mac): builds the real server, the stand-in plugin
# and `ecran-stage`, which starts the two on this Mac alone and makes the
# server's owner; waits until it says where it is; and ends it when the
# script that read this ends, whatever that found.
#
# It leaves three values: `stage_server`, where the server listens,
# `stage_control`, where the stage is told what its owner does, and
# `stage_password`, the owner's, made up by the stage for that start.

# With ECRAN_STAGE_KEYLESS=1 the server is built as a release is, without
# the stand-in for the catalogue: the stage then gives it no key, and it
# answers as a server whose owner gave it none.
if [ "${ECRAN_STAGE_KEYLESS:-}" = 1 ]; then
    programs="$here/build/stage-keyless"
    (cd "$here/../../server/core" && go build -o "$programs/" ./cmd/ecran-server ./cmd/ecran-standin ./cmd/ecran-stage)
else
    programs="$here/build/stage"
    (cd "$here/../../server/core" && go build -tags stage -o "$programs/" ./cmd/ecran-server ./cmd/ecran-standin ./cmd/ecran-stage)
fi

# With ECRAN_STAGE_NO_OWNER=1 the stage makes no owner: the server is left
# at its first start, and `stage_word` is the word it said, in the
# password's place.
no_owner=""
if [ "${ECRAN_STAGE_NO_OWNER:-}" = 1 ]; then no_owner="-no-owner"; fi

work=$(mktemp -d)
"$programs/ecran-stage" $no_owner "$work" > "$work/where" 2> "$work/said" &
stage=$!
trap 'kill "$stage" 2>/dev/null || true; wait "$stage" 2>/dev/null || true; rm -rf "$work"' EXIT INT TERM

# Its first line says where it is, once the server's owner is made.
tries=0
until [ -s "$work/where" ]; do
    tries=$((tries + 1))
    if [ "$tries" -gt 300 ] || ! kill -0 "$stage" 2>/dev/null; then
        echo "stage.sh: the stage did not come up: $(cat "$work/said")" >&2
        exit 1
    fi
    sleep 0.1
done
value() { sed -n "s/.*\"$1\":\"\\([^\"]*\\)\".*/\\1/p" "$work/where"; }
stage_server=$(value server)
stage_control=$(value control)
# The owner's password, which the stage makes up anew at each start for
# whoever signs in at its server's page: a spec does.
stage_password=$(value password)
# The word of a server left at its first start: handed on, and said nowhere.
stage_word=$(value word)
