#!/usr/bin/env bash
# Shared test helpers for the role suites. Sourced by every *.test.sh. Everything happens under mktemp -d.
# A fake `claude` on PATH records its arguments, directory and role, so no session is ever started.
set -uo pipefail

S="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"     # role/scripts
P="$(cd "$S/.." && pwd -P)"                                  # role/
TMP="$(mktemp -d)"; TMP="$(cd "$TMP" && pwd -P)"             # macOS: /var -> /private/var
trap 'chmod -R u+w "$TMP"; rm -rf "$TMP"' EXIT
pass=0 fail=0
unset CLAUDE_ROLE_NAME CLAUDE_PROJECT_DIR
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
export GIT_CONFIG_NOSYSTEM=1 HOME="$TMP/home"; mkdir -p "$HOME" "$TMP/bin"
cat > "$TMP/bin/claude" <<'FAKE'
#!/usr/bin/env bash
{ echo "cwd=$PWD"; echo "role=${CLAUDE_ROLE_NAME:-}"; for a in "$@"; do echo "arg=$a"; done; } > "$FAKE_OUT"
FAKE
chmod +x "$TMP/bin/claude"
export PATH="$TMP/bin:$PATH" FAKE_OUT="$TMP/claude.out"

check() { # check <name> <expected> <actual>
    if [ "$2" = "$3" ]; then pass=$((pass+1)); echo "  ok   $1"
    else fail=$((fail+1)); echo "  FAIL $1"; echo "         expected: [$2]"; echo "         actual:   [$3]"; fi
}
has() { # has <name> <needle> <haystack>
    case "$3" in *"$2"*) check "$1" yes yes ;; *) check "$1" "contains: $2" "$3" ;; esac
}
finish() { echo "$(basename "$0"): $pass passed, $fail failed"; [ "$fail" -eq 0 ]; }

new_repo() { mkdir -p "$1" && git -C "$1" init -q; }
role() { local d="$1"; shift; (cd "$d" && bash "$S/role.sh" "$@" 2>&1); }          # role <dir> <args...>
start() { local d="$1"; shift; rm -f "$FAKE_OUT"; (cd "$d" && bash .roles/start.sh "$@" 2>&1 </dev/null); }
seen() { cat "$FAKE_OUT" 2>/dev/null; }                                              # what the fake claude got
hook() { # hook <dir> <sid> [role] [source]
    printf '{"session_id":"%s","cwd":"%s","hook_event_name":"SessionStart","source":"%s"}' "$2" "$1" "${4:-startup}" \
        | CLAUDE_ROLE_NAME="${3:-}" bash "$P/hooks/session-start.sh" 2>"$TMP/hook.err"
}
fill() { # fill <dir> <role> <title> <zone> <decides>
    printf -- '---\ntitle: %s\nzone: %s\ndecides: %s\n---\n\nRules.\n' "$3" "$4" "$5" > "$1/.roles/$2/role.md"
}
