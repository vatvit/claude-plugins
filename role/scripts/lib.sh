#!/usr/bin/env bash
# lib.sh — shared helpers for role's own scripts and hook. Sourced, never executed.
# templates/start.sh is not among its users: it runs in a project without the plugin.

ROLE_PLUGIN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"

# csort — bytewise whatever the user's locale; every sort goes through it
csort() { LC_ALL=C sort "$@"; }

# role_slug_ok <name> — a plain slug. The letters are spelled out: [a-z] matches capitals in some locales.
role_slug_ok() {
    case "$1" in ''|-*|*[!abcdefghijklmnopqrstuvwxyz0123456789-]*) return 1 ;; esac
    return 0
}

# role_root — the project: the nearest folder up from $CLAUDE_PROJECT_DIR or $PWD with a .roles/,
# else the git work tree, else that folder itself.
role_root() {
    local s d; s="$(cd "${CLAUDE_PROJECT_DIR:-$PWD}" && pwd -P)" || return 1; d="$s"
    while [ -n "$d" ]; do [ -d "$d/.roles" ] && { printf '%s\n' "$d"; return 0; }; d="${d%/*}"; done
    git -C "$s" rev-parse --show-toplevel 2>/dev/null || printf '%s\n' "$s"
}

# role_state_dir <root> — per-project state, shared by every worktree: <git common dir>/role, else .role/
role_state_dir() {
    local g
    g="$(cd "$1" && g="$(git rev-parse --git-common-dir 2>/dev/null)" && cd "$g" && pwd -P)" \
        && printf '%s/role\n' "$g" || printf '%s/.role\n' "$1"
}

# role_fields <role.md> — title=, zone=, decides= lines from its frontmatter; an absent one is empty
role_fields() {
    awk '
        NR == 1 && $0 !~ /^---[ \t\r]*$/ { exit }
        NR > 1 && /^---[ \t\r]*$/ { exit }
        match($0, /^(title|zone|decides):/) {
            k = substr($0, 1, RLENGTH - 1); s = substr($0, RLENGTH + 1)
            sub(/^[ \t]+/, "", s); sub(/[ \t\r]+$/, "", s)
            if (s ~ /^".*"$/) { sub(/^"/, "", s); sub(/"$/, "", s) }
            v[k] = s
        }
        END { print "title=" v["title"]; print "zone=" v["zone"]; print "decides=" v["decides"] }
    ' "$1"
}

# kv <key> — its value from key=value lines on stdin; empty when absent
kv() { sed -n "s/^$1=//p" | head -1; }

# replace_file <dest> — stdin over dest, atomically
replace_file() {
    local t; t="$(mktemp "$1.XXXXXX")" || return 1
    cat > "$t" && mv "$t" "$1" || { rm -f "$t"; return 1; }
}

# json_esc <text> — for a one-line JSON string
json_esc() { printf '%s' "$1" | tr '\n\t' '  ' | sed 's/\\/\\\\/g; s/"/\\"/g'; }
