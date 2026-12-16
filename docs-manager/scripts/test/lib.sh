#!/usr/bin/env bash
# Sourced by every docs-manager suite (PLUG-182): the one copy of the assertions, the counters and the fixture
# writers. A suite sets `set -uo pipefail`, sources this file, and ends with `report <name>`. Helpers that only
# one suite needs stay in that suite.

DOCS="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/docs.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0 skipped=0

check() { # check <name> <expected> <actual>
    if [ "$2" = "$3" ]; then pass=$((pass+1)); echo "  ok   $1"
    else fail=$((fail+1)); echo "  FAIL $1"; echo "         expected: [$2]"; echo "         actual:   [$3]"; fi
}
skip() { skipped=$((skipped+1)); echo "  skip $1"; }               # skip <name> — a check this host cannot run
has() { echo "$1" | grep -qF -- "$2" && echo yes || echo no; }   # has <haystack> <needle>
count() { echo "$1" | grep -cF -- "$2"; }                          # count <haystack> <needle>
yn() { [ -e "$1" ] && echo yes || echo no; }                       # yn <path> — does it exist
rep() { local i=0; while [ "$i" -lt "$2" ]; do printf '%s' "$1"; i=$((i+1)); done; }  # rep <s> <n>

fresh() { rm -rf "$TMP/$1"; mkdir -p "$TMP/$1"; echo "$TMP/$1"; }   # fresh <name> -> an empty dir under TMP
put() { mkdir -p "$(dirname "$1")"; cat > "$1"; }                    # put <path> — body from stdin
doc() { # doc <path> [description] [frontmatter line…] — a doc with title and description; body from stdin
    local f="$1" d="${2:-d}"; [ "$#" -ge 2 ] && shift 2 || shift
    mkdir -p "$(dirname "$f")"
    { printf -- '---\ntitle: t\ndescription: %s\n' "$d"; for l in "$@"; do printf '%s\n' "$l"; done
      printf -- '---\n\n'; cat; } > "$f"
}
card() { # card <dir> <description> [frontmatter line…] — a folder card (_index.md)
    local d="$1" desc="$2"; shift 2
    mkdir -p "$d"
    { printf -- '---\ntitle: t\ndescription: %s\n' "$desc"; for l in "$@"; do printf '%s\n' "$l"; done
      printf -- '---\n\n# t\n'; } > "$d/_index.md"
}
# tree_sum <dir> -> every file under it (git's own dir left out) with its checksum, bytewise sorted: equal
# output means the run wrote nothing
tree_sum() { (cd "$1" && find . -type f ! -path './.git/*' | LC_ALL=C sort | while IFS= read -r f; do printf '%s %s\n' "$f" "$(cksum < "$f")"; done); }

report() { # report <suite> — the tally, and the exit status of the suite
    echo
    echo "$1: $pass passed, $fail failed, $skipped skipped"
    [ "$fail" -eq 0 ]
}
