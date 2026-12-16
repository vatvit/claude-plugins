#!/usr/bin/env bash
# context-gather.sh — what the register and the docs already say about a task or a topic, as a short
# extract with file:line, for the workflow's `context` step (PLUG-190). Read-only; every param is data.
#
# Usage: context-gather.sh <tasksDir> <prefix> <id|topic> [options]
#   <id|topic>        a task id or number (its title and tags give the words), or free text (its words)
#   --words "w1 w2"   search for these words instead (the way to narrow a cut extract)
#   --docs DIR        a docs folder to read rules from (repeatable; default: <project>/docs when it exists)
#   --marker ERE      what marks the user's own words, matched against the lowercased line (repeatable;
#                     replaces the defaults: «…», "the user said / asked / decided / wrote", "agreed with the user",
#                     "the user:", "the user, verbatim:", "(the user, <date>)")
#   --common PCT      a word in the titles or tags of more than PCT% of the tasks (a plugin or product name)
#                     says little about this task: all such words together count as one word, and are named
#                     (default 15; 100 counts every word; only in a register of 10 tasks or more, never for
#                     words given by --words). Two of them alone no longer make a match.
#                     Titles and tags, not whole files: every file carries the workflow table, whose words
#                     would all count as common.
#   --max N           hits per section (default 12)
#   --budget BYTES    the extract (default 12000, about 3k tokens); the pointers to lines not shown get a fifth
#                     more of their own, since printed last they would be cut first
# The task config may add the project's own words, each one ERE against the lowercased line, to the English ones:
#   contextRuleWords (a docs line's rule words), contextMarkers (the user's words), contextUserWords (a heading or
#   table header naming the user). For a register in another language (PLUG-202).
#
# Sections: the user's words (newest task first), related tasks (rejected ones flagged: a rejection is a
# decision), dependencies (with status; another tracker's id is "state unknown", never guessed), rules in
# the docs (a line with a rule word, or the user's words, sharing the task's words). A hit is a line holding at least one of the words. Nothing is dropped silently: a full section
# says how many more hits it had, and a cut extract says so, both with a narrower --words to try.
set -euo pipefail

TASKS_DIR="${1:?Usage: context-gather.sh <tasksDir> <prefix> <id|topic> [options]}"
PREFIX="${2:?}"
REF="${3:?}"
shift 3
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$SCRIPT_DIR/lib.sh"

usage_err() { echo "ERROR: $1" >&2; exit 2; }
WORDS="" MAX=12 BUDGET=12000 MARKERS="" DOCS="" COMMON=15
while [ $# -gt 0 ]; do
    case "$1" in
        --words)  [ -n "${2:-}" ] || usage_err "--words takes the words"; WORDS="$2"; shift 2 ;;
        --docs)   [ -n "${2:-}" ] || usage_err "--docs takes a folder"; DOCS="${DOCS}${2}
"; shift 2 ;;
        --marker) [ -n "${2:-}" ] || usage_err "--marker takes an extended regular expression"
                  printf 'x\n' | M="$2" awk '{ n = ($0 ~ ENVIRON["M"]) }' >/dev/null 2>&1 \
                      || usage_err "--marker is not a valid extended regular expression: $2"
                  MARKERS="${MARKERS}${2}
"; shift 2 ;;
        --common) case "${2:-}" in ""|*[!0-9]*) usage_err "--common takes a percentage" ;; esac; COMMON="$2"; shift 2 ;;
        --max)    case "${2:-}" in ""|*[!0-9]*) usage_err "--max takes a number" ;; esac; MAX="$2"; shift 2 ;;
        --budget) case "${2:-}" in ""|*[!0-9]*) usage_err "--budget takes a number of bytes" ;; esac; BUDGET="$2"; shift 2 ;;
        *) usage_err "unknown option: $1" ;;
    esac
done
[ -d "$TASKS_DIR" ] || usage_err "no tasks folder: $TASKS_DIR"

# Paths print relative to the project: the git top level of the tasks folder, else its parent.
PROJ="$(git -C "$TASKS_DIR" rev-parse --show-toplevel 2>/dev/null || (cd "$TASKS_DIR/.." && pwd))"
[ -n "$DOCS" ] || { [ -d "$PROJ/docs" ] && DOCS="$PROJ/docs
"; } || true

W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT

SELF=""
if id="$(task_canonical_id "$PREFIX" "$REF" 2>/dev/null)" && [ -f "$TASKS_DIR/$id.md" ]; then SELF="$id"; fi

"$SCRIPT_DIR/read-tasks.sh" "$TASKS_DIR" "$PREFIX" --all --records > "$W/rec" 2>/dev/null || true
for f in "$TASKS_DIR"/"$PREFIX"-*.md; do [ -f "$f" ] && printf '%s\n' "$f"; done > "$W/tasks"
# Docs files never read: docs-manager's generated index and its diagram sources state no rule, they repeat the
# docs (PLUG-200). Its conventions, named here once (PLUG-209); without docs-manager no such file exists.
DOCS_SKIP=('_index.md' '*.diagram.md')
declare -a skip=()
for p in "${DOCS_SKIP[@]}"; do skip=("${skip[@]+"${skip[@]}"}" ! -name "$p"); done
: > "$W/docs"
printf '%s' "$DOCS" | while IFS= read -r d; do
    [ -n "$d" ] && [ -d "$d" ] && find "$d" -type f -name '*.md' "${skip[@]}" 2>/dev/null
done | csort > "$W/docs"
if [ -n "$MARKERS" ]; then printf '%s' "$MARKERS" > "$W/markers"
else printf '%s\n' '«' 'the user[^.;]{0,40}(said|says|asked|wrote|decided|answered)' 'agreed with the user' \
    'the user, 20[0-9][0-9]-' 'user\x27s (words|call|decision)' 'the user(, verbatim)?:' > "$W/markers"; fi
printf '%s\n' "$WORDS" > "$W/words"

# The words of the project, in its language (PLUG-202): the task config may add an expression each for the markers,
# the rule words of a docs line and the words naming the user in a heading or table header. Added to the English
# defaults, so a mixed register keeps both; --marker given replaces the markers, the config ones included.
CFG="$("$SCRIPT_DIR/resolve-config.sh" "$PROJ" 2>/dev/null)" || CFG=""
CFG_FILE="$(task_kv "$CFG" configFile)"
if [ -z "$CFG_FILE" ]; then CFG_KV=""
elif [ "$(task_kv "$CFG" configScope)" = global ]; then CFG_KV="$(task_config_read "$CFG_FILE" "$(task_kv "$CFG" projectDir)" 2>/dev/null || true)"
else CFG_KV="$(task_config_read "$CFG_FILE" 2>/dev/null || true)"; fi
# project_re <key> <file> -> the key's expression appended to the file; a broken one is named on stderr and left out
project_re() {
    local v; v="$(task_kv "$CFG_KV" "$1")"; [ -n "$v" ] || return 0
    if printf 'x\n' | M="$v" awk '{ n = ($0 ~ ENVIRON["M"]) }' >/dev/null 2>&1; then printf '%s\n' "$v" >> "$2"
    else echo "context-gather: $1 in the task config is not a valid extended regular expression, ignored: $v" >&2; fi
}
: > "$W/rules"; : > "$W/users"
project_re contextRuleWords "$W/rules"; project_re contextUserWords "$W/users"
[ -n "$MARKERS" ] || project_re contextMarkers "$W/markers"

printf '%s\n' "$_TASK_TEXT_AWK" > "$W/text.awk"     # esc and cut, shared with the other scripts (lib.sh)
LC_ALL=C awk -F'\t' -v self="$SELF" -v ref="$REF" -v pfx="$PREFIX" -v proj="$PROJ/" -v max="$MAX" -v common="$COMMON" \
    -v budget="$BUDGET" -v tdir="$TASKS_DIR" -v wf="$W/words" -v mf="$W/markers" -v tf="$W/tasks" \
    -v df="$W/docs" -v rf="$W/rules" -v uf="$W/users" -f "$W/text.awk" -f "$SCRIPT_DIR/context-gather.awk" "$W/rec"

