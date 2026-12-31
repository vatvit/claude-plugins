#!/usr/bin/env bash
# role SessionStart hook. Silent, and without a fork, in a project with no .roles/.
# A session started by .roles/start.sh (CLAUDE_ROLE_NAME) is recorded in <state>/sessions/<session id>,
# which crew reads. A recorded session that comes back without its role is reported. Always exits 0.
IFS= read -r -d '' PAYLOAD || true
re='"cwd"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)"'; d=""
[[ $PAYLOAD =~ $re ]] && d="${BASH_REMATCH[1]}"
d="${d//\\\"/\"}"; d="${d//\\\\/\\}"
[ -n "$d" ] || d="${CLAUDE_PROJECT_DIR:-$PWD}"
while [ -n "$d" ] && [ ! -d "$d/.roles" ]; do case "$d" in */*) d="${d%/*}" ;; *) d="" ;; esac; done
[ -n "$d" ] || exit 0
re='"session_id"[[:space:]]*:[[:space:]]*"([A-Za-z0-9_-]+)"'
[[ $PAYLOAD =~ $re ]] || exit 0
SID="${BASH_REMATCH[1]}"
(
    . "$(cd "$(dirname "${BASH_SOURCE[0]}")/../scripts" && pwd -P)/lib.sh"
    dir="$(role_state_dir "$d")/sessions"; file="$dir/$SID"
    was="" since=""
    [ ! -f "$file" ] || { was="$(kv role < "$file")"; since="$(kv since < "$file")"; }
    now="${CLAUDE_ROLE_NAME:-}"
    role_slug_ok "$now" && [ -f "$d/.roles/$now/role.md" ] || now=""
    say=""
    if [ -n "$now" ]; then
        [ "$was" = "$now" ] && [ -n "$since" ] || since="$(date +%s)"
        { mkdir -p "$dir" && { echo "role=$now"; role_fields "$d/.roles/$now/role.md"; echo "since=$since"; } | replace_file "$file"; } 2>/dev/null \
            || echo "role: cannot write $dir — crew will not see this session's role" >&2
        find "$dir" -type f -mtime +30 -exec rm -f {} + 2>/dev/null
        [ -z "$was" ] || [ "$was" = "$now" ] \
            || say="This session was in the role $was and now starts as $now, so the two are mixed. For a clean one: bash .roles/start.sh $now"
    elif [ -n "$was" ]; then
        say="This session was started in the role $was and is now resumed without it: after compaction the role is lost and memory is the project's. Quit and run: bash .roles/start.sh $was --resume $SID"
    fi
    [ -z "$say" ] || { say="$(json_esc "role: $say")"
        printf '{"systemMessage":"%s","hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$say" "$say"; }
)
exit 0
