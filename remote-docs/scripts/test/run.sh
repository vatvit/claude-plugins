#!/usr/bin/env bash
# Run every remote-docs suite under each awk on PATH: the default, then gawk, mawk and busybox awk, each
# through a directory where `awk` links to it. gawk 5.3 aborted where the others passed (PLUG-206,
# PLUG-211), so a suite green under one awk proves nothing about the others. An awk whose version
# line matches one already run is skipped. A suite fails on a non-zero exit, and also on an awk
# abort in its output, which a test can miss. Prints the failures and each suite's tally.
#   bash remote-docs/scripts/test/run.sh                                                   # host: the awks it has
#   docker run --rm -v "$PWD":/w -w /w bash:5 sh -c 'apk add -q git gawk mawk && git config --global --add safe.directory "*" && bash remote-docs/scripts/test/run.sh'  # container: all three
D="$(cd "$(dirname "$0")" && pwd -P)"; ROOT="$(cd "$D/../.." && pwd -P)"; rc=0
suites() {
    local t out s
    for t in "$D"/*.test.sh; do
        out="$(cd "$ROOT" && bash "$t" 2>&1)"; s=$?
        [ "$s" -eq 0 ] || { rc=1; echo "  FAIL $(basename "$t") exited $s"; }
        case "$out" in *"awk: "*fatal*|*"internal error"*) rc=1; echo "  FAIL $(basename "$t"): awk aborted" ;; esac
        printf '%s\n' "$out" | grep -v '^  ok ' || true
    done
}
# busybox awk has no --version: its usage banner names it instead.
awkname() { local v; v="$(awk --version 2>&1 | head -1)"
    case "$v" in *unrecognized*|*nvalid*|*sage*) v="$(awk 2>&1 | head -1)" ;; esac
    printf '%s\n' "$v" | cut -c1-40; }
seen="$(awkname)"
echo "== awk: $seen"
suites
for a in gawk mawk busybox; do
    p="$(command -v "$a" 2>/dev/null)" || continue
    shim="$(mktemp -d "${TMPDIR:-/tmp}/awk-$a.XXXXXX")"
    ln -s "$p" "$shim/awk"
    v="$(PATH="$shim:$PATH" awkname)"
    if printf '%s\n' "$seen" | grep -qxF -- "$v"; then rm -rf "$shim"; continue; fi
    seen="$seen
$v"
    echo "== awk: $a ($v)"
    PATH="$shim:$PATH" suites
    rm -rf "$shim"
done
[ "$rc" -eq 0 ] && echo "ALL GREEN" || echo "FAILURES"
exit "$rc"
