#!/usr/bin/env bash
# Run every crew suite under each awk on PATH: the default, then gawk, mawk and busybox awk, each
# through a directory where `awk` links to it. gawk 5.3 aborted where the others passed (PLUG-206,
# PLUG-211), so a suite green under one awk proves nothing about the others. An awk whose version
# line matches one already run is skipped. A suite fails on a non-zero exit, and also on an awk
# abort in its output, which a test can miss. Suites run CREW_TEST_JOBS (4) at a time. Prints the failures and each suite's tally.
#   bash crew/scripts/test/run.sh                                                   # host: the awks it has
#   docker run --rm -v "$PWD":/w -w /w crew-test sh -c 'bash crew/scripts/test/run.sh'  # container: all three
D="$(cd "$(dirname "$0")" && pwd -P)"; ROOT="$(cd "$D/../.." && pwd -P)"; rc=0
JOBS="${CREW_TEST_JOBS:-4}"        # suites side by side; each has its own mktemp fixture
one() { # one <suite> <out dir> — run it, keep its output and exit code
    local b="${1##*/}"
    (cd "$ROOT" && bash "$1") > "$2/$b.out" 2>&1; echo $? > "$2/$b.rc"
}
if [ "${1:-}" = --one ]; then one "$2" "$3"; exit 0; fi
suites() {
    local t b out s dir; dir="$(mktemp -d)"
    printf '%s\0' "$D"/*.test.sh | xargs -0 -P "$JOBS" -I{} bash "$D/run.sh" --one {} "$dir"
    for t in "$D"/*.test.sh; do
        b="${t##*/}"; out="$(cat "$dir/$b.out" 2>&1)"; s="$(cat "$dir/$b.rc" 2>/dev/null || echo "without a result")"
        [ "$s" = 0 ] || { rc=1; echo "  FAIL $b exited $s"; }
        case "$out" in *"awk: "*fatal*|*"internal error"*) rc=1; echo "  FAIL $b: awk aborted" ;; esac
        printf '%s\n' "$out" | grep -v '^  ok ' || true
    done
    rm -rf "$dir"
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
