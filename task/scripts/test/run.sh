#!/usr/bin/env bash
# Run every task suite; prints failures and each suite's tally. Dual-target:
#   bash task/scripts/test/run.sh
#   docker build -t task-test task/scripts/test   # once: bash:5 (Alpine/busybox) + git + gawk + mawk
#   docker run --rm -v "$PWD":/w -w /w task-test bash task/scripts/test/run.sh
# Every suite runs under the default awk, then again under each of gawk, mawk and busybox awk
# found on PATH, through a directory where `awk` links to it: each awk has crashed where the
# others passed (PLUG-206). The image has all three; a host runs those it has. An awk whose
# version line matches one already run is skipped.
D="$(cd "$(dirname "$0")" && pwd -P)"; rc=0
suites() {
    for t in "$D"/*.test.sh; do
        out="$(bash "$t" 2>&1)" || rc=1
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
