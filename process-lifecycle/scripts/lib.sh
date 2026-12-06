#!/usr/bin/env bash
# lib.sh — shared helpers for process-lifecycle. Sourced, never executed.
#
# SCOPE: this file belongs to process-lifecycle and is sourced only by its own scripts. Plugins must
# work standalone and in any combination (repo CLAUDE.md, Plugin Independence), so nothing here is
# shared with another plugin. The definition format is read only by parse.awk; graph logic lives in
# graph.awk.

PL_SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

pl_die() { echo "process-lifecycle: $*" >&2; exit 1; }

# pl_is_definition <file> — 0 when the file's frontmatter names a process.
pl_is_definition() {
    awk 'NR == 1 && $0 != "---" { exit 1 }
         NR > 1 && $0 == "---" { exit (f ? 0 : 1) }
         NR > 1 && /^process:[ \t]*[^ \t]/ { f = 1 }
         END { if (NR < 2) exit 1 }' "$1" 2>/dev/null
}

# pl_collect <path>... — the definition files to load, one per line. A file given by name is always
# loaded (lint reports it when it is not a definition); a directory contributes only its definitions,
# found recursively, in a stable order. A missing path is fatal.
pl_collect() {
    local p f
    for p in "$@"; do
        if [ -d "$p" ]; then
            find "$p" -type f -name '*.md' | LC_ALL=C sort | while IFS= read -r f; do
                if pl_is_definition "$f"; then printf '%s\n' "$f"; fi
            done
        elif [ -f "$p" ]; then printf '%s\n' "$p"
        else pl_die "no such file or directory: $p"
        fi
    done
}

# pl_records <listfile> <out> — parse every file named in <listfile> into tab-separated records.
pl_records() {
    local -a files=()
    local f
    while IFS= read -r f; do files[${#files[@]}]="$f"; done < "$1"
    if [ "${#files[@]}" -eq 0 ]; then : > "$2"; return 0; fi
    awk -f "$PL_SCRIPTS/parse.awk" "${files[@]}" > "$2"
}

# pl_json_str <file> <key> — a string (or bare whole number) from a flat JSON object; empty when the file or key is absent.
pl_json_str() {
    [ -f "$1" ] || return 0
    awk -v key="$2" '{
        s = s $0 " "
    } END {
        p = index(s, "\"" key "\"")
        if (!p) exit
        s = substr(s, p + length(key) + 2)
        if (match(s, /^[ ]*:[ ]*[0-9]+/)) { s = substr(s, 1, RLENGTH); sub(/^[ ]*:[ ]*/, "", s); print s; exit }
        if (!match(s, /^[ ]*:[ ]*"/)) exit
        s = substr(s, RLENGTH + 1)
        e = index(s, "\"")
        if (e) print substr(s, 1, e - 1)
    }' "$1" || true
}

# pl_project — the project root: $CLAUDE_PROJECT_DIR, else the git top level, else the current dir.
pl_project() {
    if [ -n "${CLAUDE_PROJECT_DIR:-}" ] && [ -d "$CLAUDE_PROJECT_DIR" ]; then printf '%s\n' "$CLAUDE_PROJECT_DIR"; return 0; fi
    git rev-parse --show-toplevel 2>/dev/null || pwd
}

# pl_path <key> <default> — a location from .process-lifecycle.json, relative to the project unless absolute.
pl_path() {
    local proj v
    proj="$(pl_project)"
    v="$(pl_json_str "$proj/.process-lifecycle.json" "$1")"
    [ -n "$v" ] || v="$2"
    case "$v" in /*) printf '%s\n' "$v" ;; *) printf '%s\n' "$proj/$v" ;; esac
}

pl_defs_dir() { pl_path definitions processes; }
pl_runs_dir() { pl_path runs .process-lifecycle/runs; }

# pl_lock <dir> / pl_unlock <dir> — a mkdir lock around check-and-append, so two sessions recording
# into one run cannot both pass the check. Waits about 10 s, then gives up naming the lock.
# Locks held are listed in PL_HELD, so pl_release_all (the caller's EXIT trap) frees them on any exit.
PL_HELD=""
pl_lock() {
    local n=0
    while ! mkdir "$1/.lock" 2>/dev/null; do
        n=$((n + 1))
        [ "$n" -lt 100 ] || pl_die "the run is locked: $1/.lock (remove it if no session is recording)"
        sleep 0.1
    done
    PL_HELD="$PL_HELD$1/.lock
"
}
pl_unlock() {
    rmdir "$1/.lock" 2>/dev/null || true
    PL_HELD="$(printf '%s' "$PL_HELD" | grep -vxF "$1/.lock" || true)"
    [ -z "$PL_HELD" ] || PL_HELD="$PL_HELD
"
}
pl_release_all() {
    local l
    printf '%s' "$PL_HELD" | while IFS= read -r l; do [ -n "$l" ] && rmdir "$l" 2>/dev/null; done
    PL_HELD=""
}

# pl_now — UTC time for the log.
pl_now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
