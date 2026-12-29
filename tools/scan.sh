#!/usr/bin/env bash
# The scan that stands before every commit: this repository's history is
# public, so what enters one commit is out for good.
#
#   tools/scan.sh                    everything: the files as they are, and the whole history
#   tools/scan.sh --staged           what is about to be committed (the pre-commit hook)
#   tools/scan.sh --message <file>   a commit's message (the commit-msg hook)
#
# Three checks, each over the same text:
#
#   1. gitleaks, for keys and tokens.
#   2. The private list: names, addresses and the like that belong to the
#      people who run the project and not to the project. It is kept
#      outside this repository, one entry a line (lines that begin with #
#      are comments), in ../ecran-ops/private-list.txt or wherever
#      ECRAN_PRIVATE_LIST points. An entry is found wherever it stands in
#      a line, in either case; one written `word: …` only as whole words.
#      One written `now: …` (also `now: word: …`) is held to from now on:
#      it is looked for in the files, in what is staged and in a message,
#      and not in the history, which is older than the rule it stands for.
#      Where the list is absent the check is skipped, and the scan says so.
#   3. The product's former name, which does not cross into this
#      repository.
#
# It ends with 0 when all of it is clean, 1 when anything was found, and
# 2 when it could not run.

set -euo pipefail

usage() {
  sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
}

mode=all
message=
case "${1:-}" in
  '') ;;
  --staged) mode=staged ;;
  --message)
    mode=message
    message=${2:-}
    [ -n "$message" ] && [ -f "$message" ] || usage
    ;;
  *) usage ;;
esac

root=$(git rev-parse --show-toplevel)
cd "$root"

if ! command -v gitleaks >/dev/null 2>&1; then
  echo 'scan: gitleaks is not installed (https://github.com/gitleaks/gitleaks); nothing was scanned' >&2
  exit 2
fi

former_name='open[-_ ]?indexing'
list=${ECRAN_PRIVATE_LIST:-$root/../ecran-ops/private-list.txt}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
found=0

# The list, in four files: what is held to always and what from now on,
# each as entries found anywhere in a line and as whole words.
if [ -f "$list" ]; then
  grep -v -E '^[[:space:]]*(#|$)' "$list" >"$work/listed" || true
  grep -v '^now: ' "$work/listed" >"$work/always" || true
  sed -n 's/^now: //p' "$work/listed" >"$work/now"
  for part in always now; do
    grep -v '^word: ' "$work/$part" >"$work/$part-entries" || true
    sed -n 's/^word: //p' "$work/$part" >"$work/$part-words"
  done
  if [ ! -s "$work/always" ] && [ ! -s "$work/now" ]; then
    echo "scan: the private list at $list is empty; that check is skipped" >&2
  fi
else
  echo "scan: no private list at $list; that check is skipped" >&2
fi

# Says what was found, at most twenty lines of it.
report() {
  found=1
  echo "scan: $1" >&2
  head -n 20 "$2" | sed 's/^/    /' >&2
  if [ "$(wc -l <"$2")" -gt 20 ]; then
    echo '    …' >&2
  fi
}

# Checks 2 and 3 over one file of text: search <the file> <what it is>
# [history]. The history is not held to the entries marked `now: `.
search() {
  local parts='always now' part
  if [ "${3:-}" = history ]; then
    parts=always
  fi
  for part in $parts; do
    if [ -s "$work/$part-entries" ] && grep -n -i -F -f "$work/$part-entries" "$1" >"$work/hits"; then
      report "an entry of the private list, in $2" "$work/hits"
    fi
    if [ -s "$work/$part-words" ] && grep -n -i -w -F -f "$work/$part-words" "$1" >"$work/hits"; then
      report "an entry of the private list, in $2" "$work/hits"
    fi
  done
  if grep -n -i -E "$former_name" "$1" >"$work/hits"; then
    report "the former name, in $2" "$work/hits"
  fi
}

# Check 1. What it finds is shown with the secret itself struck out.
leaks() {
  if ! gitleaks "$@" --redact --verbose --no-banner --log-level warn >&2; then
    found=1
  fi
}

case "$mode" in
  message)
    # Git drops the lines that begin with # from a message; so does this.
    grep -v '^#' "$message" >"$work/message" || true
    search "$work/message" 'the commit message'
    leaks stdin <"$work/message"
    ;;

  staged)
    leaks git --pre-commit --staged .

    # Whose name the commit will carry.
    {
      git var GIT_AUTHOR_IDENT
      git var GIT_COMMITTER_IDENT
    } | sed 's/ [0-9]* [-+][0-9]*$//' >"$work/names"
    search "$work/names" "the commit's author and committer"

    git diff --cached --name-only --diff-filter=ACMR >"$work/paths"
    search "$work/paths" 'the names of the staged files'

    while IFS= read -r -d '' path; do
      git show ":$path" >"$work/staged" 2>/dev/null || continue
      search "$work/staged" "$path (as staged)"
    done < <(git diff --cached --name-only -z --diff-filter=ACMR)
    ;;

  all)
    # The files as they are: everything a commit could take, so the
    # tracked files and the new ones that are not ignored.
    git ls-files -co --exclude-standard >"$work/paths"
    search "$work/paths" 'the names of the files'

    mkdir "$work/tree"
    while IFS= read -r -d '' path; do
      [ -f "$path" ] || continue
      search "$path" "$path"
      mkdir -p "$work/tree/$(dirname "$path")"
      cp "$path" "$work/tree/$path"
    done < <(git ls-files -z -co --exclude-standard)
    leaks dir "$work/tree"

    # The whole history: every change, message, author and committer.
    if git rev-parse --verify -q HEAD >/dev/null; then
      leaks git .
      git log --all -p --format='commit %H%nAuthor: %an <%ae>%nCommitter: %cn <%ce>%n%n%B' >"$work/history"
      search "$work/history" 'the history' history
    fi
    ;;
esac

if [ "$found" -ne 0 ]; then
  echo 'scan: not clean' >&2
  exit 1
fi
echo 'scan: clean' >&2
