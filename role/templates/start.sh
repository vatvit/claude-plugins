#!/usr/bin/env bash
# Start Claude Code in one of this project's roles. Run it in a terminal:
#   bash .roles/start.sh <role> [claude arguments]      e.g.  bash .roles/start.sh reviewer --resume
# The role (<role>/role.md) goes into the system prompt, and Claude's memory is the role's own <role>/memory/.
# Made by the role plugin, which it does not need to run; the plugin's `role.sh update` replaces it.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd -P)" || exit 1

refuse() {
    echo "$1" >&2; echo "usage: bash .roles/start.sh <role> [claude arguments]" >&2; echo "roles:" >&2
    for f in "$here"/*/role.md; do [ -f "$f" ] && { f="${f%/role.md}"; echo "  ${f##*/}" >&2; }; done
    exit 2
}
role="${1:-}"
case "$role" in
    '') refuse "Which role?" ;;
    -*|*[!abcdefghijklmnopqrstuvwxyz0123456789-]*) refuse "Not a role name: $role" ;;
esac
[ -f "$here/$role/role.md" ] || refuse "No such role: $role"
shift
for a in "$@"; do
    case "$a" in
        --settings|--settings=*|--system-prompt|--system-prompt[-=]*|--append-system-prompt*|--agent|--agent=*)
            [ "${a#--system-prompt-snapshot}" = "$a" ] || continue
            refuse "$a would displace the role or its memory" ;;
    esac
done
command -v claude >/dev/null 2>&1 || { echo "claude is not on PATH" >&2; exit 1; }

# The memory is not in git, so a linked worktree has none: use the main tree's.
base="$here"
top="$(git -C "$here" rev-parse --show-toplevel 2>/dev/null)" && top="$(cd "$top" && pwd -P)" \
    && common="$(cd "$here" && cd "$(git rev-parse --git-common-dir)" && pwd -P)" \
    && [ "${common##*/}" = .git ] && base="${common%/.git}${here#"$top"}"
memory="$base/$role/memory"
mkdir -p "$memory" || exit 1
json="$(printf '%s' "$memory" | sed 's/\\/\\\\/g; s/"/\\"/g')"

cd "$here/.." || exit 1      # one folder for every start, so --resume finds the role's sessions
export CLAUDE_ROLE_NAME="$role"
exec claude --name "$role" --append-system-prompt-file "$here/$role/role.md" \
    --settings "{\"autoMemoryDirectory\":\"$json\"}" "$@"
