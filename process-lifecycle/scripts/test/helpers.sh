#!/usr/bin/env bash
# helpers.sh — shared by process-lifecycle's test suites. Sourced, never executed.
S="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FIX="$S/test/fixtures"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0

check() { # check <name> <expected> <actual>
    if [ "$2" = "$3" ]; then pass=$((pass+1)); echo "  ok   $1"
    else fail=$((fail+1)); echo "  FAIL $1"; echo "         expected: [$2]"; echo "         actual:   [$3]"; fi
}
has() { case "$2" in *"$1"*) echo yes ;; *) echo no ;; esac; }   # has <needle> <haystack>
fresh() { rm -rf "$TMP/$1"; mkdir -p "$TMP/$1"; echo "$TMP/$1"; }
summary() { echo; echo "passed: $pass  failed: $fail"; [ "$fail" -eq 0 ]; }

# def <dir> <name> — write stdin to <dir>/<name>.md: a definition for one case.
def() { cat > "$1/$2.md"; }

# pl <args...> — run process.sh; stdout+stderr in $out, exit status in $rc.
pl() { out="$(bash "$S/process.sh" "$@" 2>&1)"; rc=$?; }

# codes — the distinct "LEVEL code" pairs in $out, sorted, comma-joined: what a lint case asserts.
codes() {
    printf '%s\n' "$out" | awk '{ for (i = 1; i <= NF; i++) if ($i == "ERROR" || $i == "WARN") { print $i " " $(i+1); break } }' |
        LC_ALL=C sort -u | awk '{ s = s (NR > 1 ? ", " : "") $0 } END { print s }'
}
