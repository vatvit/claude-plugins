#!/usr/bin/env bash
# Gather epic sub-task data for the Epic Dashboard and the epic work flow.
# Usage: epic-dashboard.sh <tasksDir> <prefix> <epic-ref> [--mode status|health] [health options]
#        epic-dashboard.sh <tasksDir> <prefix> --backlog [--tag T] [health options]
#   epic-ref: number (10), full ID (TASK-010) or epic-name (auth)
#   --backlog       the health leads for every open task instead of one epic's members (PLUG-193): epics
#                   themselves are left out (their members are in); --tag T keeps the open tasks tagged T.
#                   Output: {"scope":"backlog"[,"tag":"T"],"open":N,"health":{...}}. Health only: --mode is refused.
#   --mode status   (default) the output below, unchanged
#   --mode health   the same, plus "health": leads for Claude to judge (PLUG-189), for open members only
#       --stale-days N        in-progress and unchanged for N days or more is STALE (default 7)
#       --user-marker TEXT    a phrase that marks a wait on the user, any case (repeatable; replaces the
#                             defaults: "waits on the user", "needs a decision", "the user's call", ...); the last line wins
#       --external ERE        another tracker's id (default [A-Z][A-Z0-9]*-[0-9]+; our own prefix excluded)
#     "health":{"stale_days":N,"stale":[{"id","days"}],"waits_user":[{"id","days","line"}],
#       "waits_external":[{"id","ref","line"}],"maybe_done":[{"id","commit"}],"maybe_duplicate":[{"ids":[a,b]}]}
#     days: since the task file last changed (its last commit; now when it is uncommitted; its mtime
#     outside git). maybe_done: a commit whose message names the id is newer than that. TASK_NOW
#     (digits) stands in for the clock. Every value is data; an unknown option or mode is exit 2.
# Output: JSON object with epic info + sub-task statuses + work queue + recommendation
# {
#   "id":"TASK-010","title":"...","status":"...","priority":"...",
#   "epic-name":"auth","goal":"first line of Goal section",
#   "subtasks":[
#     {"id":"TASK-011","title":"...","status":"...","priority":"..."},
#     ...
#   ],
#   "queue":["TASK-012","TASK-013"],
#   "recommend":"TASK-012","recommend_reason":"in-progress"
# }
# subtasks: every member, in work order (closed ones last).
# queue:    the members still to work, in work order — in-progress, approved,
#           proposed, then priority, then id. Blocked and closed are left out.
# recommend_reason values: in-progress, approved, proposed, blocked (queue is
#   empty but something is blocked), all-done; absent when there are no sub-tasks.
# Exit 1 if the epic is not found or the task is not an epic.
#
# Membership is the sub-task's `epic: <epic-name>` field and nothing else. An
# epic's `## Sub-tasks` section, where older epics have one, is prose: listing
# the ids there as well stored one fact twice, and the dashboard read the list
# while `/task list` read the field, so the two views of one epic could disagree.
set -euo pipefail

TASKS_DIR="${1:?Usage: epic-dashboard.sh <tasksDir> <prefix> <epic-ref>|--backlog}"
PREFIX="${2:?}"
EPIC_REF="${3:?}"
shift 3

MODE=status STALE_DAYS=7 EXTERNAL='[A-Z][A-Z0-9]*-[0-9]+' MARKERS="" BACKLOG=0 TAG="" HAS_TAG=0
usage_err() { echo "ERROR: $1" >&2; exit 2; }
[ "$EPIC_REF" = "--backlog" ] && { BACKLOG=1; MODE=health; }
while [ $# -gt 0 ]; do
    case "$1" in
        --tag)
            [ "$BACKLOG" = 1 ] || usage_err "--tag goes with --backlog"
            [ -n "${2:-}" ] || usage_err "--tag takes a tag"
            TAG="$2"; HAS_TAG=1; shift 2 ;;
        --mode)
            [ "$BACKLOG" = 0 ] || usage_err "--backlog is health only; --mode goes with an epic"
            case "${2:-}" in status|health) MODE="$2" ;; *) usage_err "--mode status|health" ;; esac; shift 2 ;;
        --stale-days)
            case "${2:-}" in ""|*[!0-9]*) usage_err "--stale-days takes a number of days" ;; esac
            STALE_DAYS="$2"; shift 2 ;;
        --user-marker)
            [ -n "${2:-}" ] || usage_err "--user-marker takes a phrase"
            MARKERS="${MARKERS}${2}
"; shift 2 ;;
        --external)
            [ -n "${2:-}" ] || usage_err "--external takes an extended regular expression"
            EXTERNAL="$2"; shift 2 ;;
        *) usage_err "unknown option: $1" ;;
    esac
done
# The pattern is data for awk's `~`, read through ENVIRON (no -v escape processing); a broken one is refused here.
printf 'x\n' | EXT="$EXTERNAL" awk '{ n = ($0 ~ ENVIRON["EXT"]) }' >/dev/null 2>&1 \
    || usage_err "--external is not a valid extended regular expression"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$SCRIPT_DIR/lib.sh"

# --- Resolve the epic: id, number or name, one resolver for all three ---
epic_out=""
[ "$BACKLOG" = 1 ] || epic_out=$("$SCRIPT_DIR/resolve-epic.sh" "$TASKS_DIR" "$PREFIX" "$EPIC_REF") || exit 1

epic_title="" epic_status="" epic_priority="" epic_name="" FULL_ID="" EPIC_FILE=""
while IFS='=' read -r key val; do
    case "$key" in
        id) FULL_ID="$val" ;;
        file) EPIC_FILE="$val" ;;
        title) epic_title="$val" ;;
        status) epic_status="$val" ;;
        priority) epic_priority="$val" ;;
        epic-name) epic_name="$val" ;;
    esac
done <<EOF
$epic_out
EOF

# JSON string escaping — one home for every string this script prints.
json_escape() { printf '%s\n' "$1" | awk "$_TASK_TEXT_AWK"'{ printf "%s", esc($0) }'; }

# --- Goal: first non-empty line after ## Goal ---
epic_goal=""
[ "$BACKLOG" = 1 ] || epic_goal=$(awk '
/^## Goal/ { in_goal=1; next }
in_goal && /^##/ { exit }
in_goal && /[^ \t]/ { print; exit }
' "$EPIC_FILE")

# --- Members, in work order ---
# awk emits one row per member: rank, priority rank, id number, id, title
# (JSON-escaped), status, priority; one sort orders them. An epic with no
# epic-name (the legacy `EPIC:` title form) has no members: an empty name
# would otherwise match every task without an epic. The backlog form reads
# the same rows for every task but epics, closed ones left out downstream
# (health reads open rows only), and with --tag only the tasks carrying it.
rows=""
if [ -n "$epic_name" ] || [ "$BACKLOG" = 1 ]; then
    rows=$("$SCRIPT_DIR/read-tasks.sh" "$TASKS_DIR" "$PREFIX" --all --records \
      | awk -F'\t' -v ename="$epic_name" -v self="$FULL_ID" -v bl="$BACKLOG" -v hastag="$HAS_TAG" -v tag="$TAG" "$_TASK_TEXT_AWK"'
        function flush(  r, p, n) {
            if (cur == "") return
            if (bl) { if (ty == "epic" || (hastag && index(tg, "\"" tag "\"") == 0)) return }
            else if (cur == self || ep != ename) return
            if (st == "") st = "proposed"
            r = (st == "in-progress") ? 1 : (st == "approved") ? 2 : (st == "blocked") ? 4 \
              : (st == "completed" || st == "rejected") ? 5 : 3
            p = (pr == "critical") ? 1 : (pr == "high") ? 2 : (pr == "medium") ? 3 : (pr == "low") ? 4 : 5
            n = cur; sub(/.*-/, "", n)
            printf "%d\t%d\t%d\t%s\t%s\t%s\t%s\n", r, p, n + 0, cur, esc(ti), st, pr
        }
        { if ($1 != cur) { flush(); cur = $1; ep = ""; ti = ""; st = ""; pr = ""; ty = ""; tg = "" }
          if ($2 == "epic") ep = $3
          else if ($2 == "type") ty = $3
          else if ($2 == "tags") tg = $3
          else if ($2 == "title") ti = $3
          else if ($2 == "status") st = $3
          else if ($2 == "priority") pr = $3 }
        END { flush() }
      ' | csort -t "$(printf '\t')" -k1,1n -k2,2n -k3,3n || true)
fi

subtasks_json="" queue_json="" recommend_id="" recommend_reason="" first_blocked=""
while IFS=$'\t' read -r rank _prio _num sid stitle sstatus spriority; do
    [ -n "$sid" ] || continue
    entry=$(printf '{"id":"%s","title":"%s","status":"%s"' "$sid" "$stitle" "$sstatus")
    [ -n "$spriority" ] && entry=$(printf '%s,"priority":"%s"' "$entry" "$spriority")
    subtasks_json="${subtasks_json:+$subtasks_json,}$entry}"
    case "$rank" in
        1|2|3)
            queue_json="${queue_json:+$queue_json,}\"$sid\""
            if [ -z "$recommend_id" ]; then
                recommend_id="$sid"; recommend_reason="$sstatus"
                case "$sstatus" in in-progress|approved) ;; *) recommend_reason="proposed" ;; esac
            fi ;;
        4)  [ -n "$first_blocked" ] || first_blocked="$sid" ;;
    esac
done <<EOF
$rows
EOF

if [ -z "$recommend_id" ] && [ -n "$first_blocked" ]; then
    recommend_id="$first_blocked"; recommend_reason="blocked"
elif [ -z "$recommend_id" ] && [ -n "$subtasks_json" ]; then
    recommend_reason="all-done"
fi

# --- Health leads (--mode health, PLUG-189) ---
# health_json -> the "health" object. Leads only: each is a reason for Claude to look, never a verdict.
# Reads the open members from $rows, their files, and (in git) their last commit and the commits
# naming them. One awk pass does every lead, so the rules live in one place.
health_json() {
    local w now sid st ti ct rank
    w="$(mktemp -d)"
    now="${TASK_NOW:-}"; case "$now" in ""|*[!0-9]*) now="$(date +%s)" ;; esac
    local ingit=0
    git -C "$TASKS_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1 && ingit=1
    : > "$w/members"
    while IFS=$'\t' read -r rank _p _n sid ti st _pr; do
        [ -n "$sid" ] || continue
        case "$rank" in 1|2|3|4) ;; *) continue ;; esac
        ct=""
        if [ "$ingit" = 1 ]; then
            if [ -z "$(git -C "$TASKS_DIR" status --porcelain -- "$sid.md" 2>/dev/null)" ]; then
                ct="$(git -C "$TASKS_DIR" log -1 --format=%ct -- "$sid.md" 2>/dev/null || true)"
            fi
        else
            ct="$(stat -c %Y "$TASKS_DIR/$sid.md" 2>/dev/null || stat -f %m "$TASKS_DIR/$sid.md" 2>/dev/null || true)"
        fi
        case "$ct" in ""|*[!0-9]*) ct="$now" ;; esac
        printf '%s\t%s\t%s\t%s\t%s\n' "$sid" "$st" "$ct" "$TASKS_DIR/$sid.md" "$ti" >> "$w/members"
    done <<EOF
$rows
EOF
    if [ -n "$MARKERS" ]; then printf '%s' "$MARKERS" > "$w/markers"
    else printf '%s\n' "waits on the user" "waiting on the user" "waiting for the user" \
        "needs the user" "question for the user" "user to decide" "needs a decision" \
        "the user's call" "the user's eye" "the user's approval" > "$w/markers"; fi
    : > "$w/commits"
    [ "$ingit" = 1 ] && git -C "$TASKS_DIR" log -F --grep="$PREFIX-" --format='%ct%x09%h%x09%s' > "$w/commits" 2>/dev/null || true
    EXT="$EXTERNAL" LC_ALL=C awk -F'\t' -v now="$now" -v sd="$STALE_DAYS" -v own="$PREFIX-" \
        -v mk="$w/markers" -v cm="$w/commits" "$_TASK_TEXT_AWK"'
      function trim(s) { gsub(/^[ \t>*-]+|[ \t]+$/, "", s); return s }
      # names <s> <id> -> 1 if <s> holds <id> as a whole id, not a prefix of a longer one
      function names(s, id,  p, a, b) {
          while ((p = index(s, id)) > 0) {
              a = (p > 1) ? substr(s, p - 1, 1) : ""; b = substr(s, p + length(id), 1)
              if (a !~ /[A-Za-z0-9]/ && b !~ /[0-9]/) return 1
              s = substr(s, p + length(id))
          }
          return 0
      }
      function add(k, v) { L[k] = L[k] (L[k] == "" ? "" : ",") v }
      BEGIN {
          nm = 0; while ((getline l < mk) > 0) { l = tolower(trim(l)); if (l != "") M[++nm] = l }
          nc = 0; while ((getline l < cm) > 0) { split(l, a, "\t"); nc++; CT[nc] = a[1]; CH[nc] = a[2]; CS[nc] = substr(l, length(a[1]) + length(a[2]) + 3) }
          ext = ENVIRON["EXT"]
          split("a an the as of to for and in on with by is be", sw, " "); for (k in sw) STOP[sw[k]] = 1
      }
      {
          id = $1; st = $2; ct = $3 + 0; f = $4; days = int((now - ct) / 86400); if (days < 0) days = 0
          if (st == "in-progress" && days >= sd + 0) add("stale", "{\"id\":\"" id "\",\"days\":" days "}")
          fm = 0; ln = 0; wu = ""; we = ""; wr = ""
          while ((getline l < f) > 0) {
              ln++
              if (ln == 1 && l == "---") { fm = 1; continue }
              if (fm) { if (l == "---") fm = 0; continue }
              low = tolower(l)
              for (k = 1; k <= nm; k++) if (index(low, M[k])) { wu = trim(l); break }   # the newest (last) line wins
              if (we == "" && low ~ /block|wait|depend|until|pending/) {
                  s = l
                  while (match(s, ext)) {
                      r = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
                      if (RLENGTH == 0) break
                      if (index(r, own) != 1) { we = trim(l); wr = r; break }
                  }
              }
          }
          close(f)
          if (wu != "") add("waits_user", "{\"id\":\"" id "\",\"days\":" days ",\"line\":\"" esc(cut(wu, 200)) "\"}")
          if (we != "") add("waits_external", "{\"id\":\"" id "\",\"ref\":\"" esc(wr) "\",\"line\":\"" esc(cut(we, 200)) "\"}")
          for (k = 1; k <= nc; k++) if (CT[k] + 0 > ct && names(CS[k], id)) {
              add("maybe_done", "{\"id\":\"" id "\",\"commit\":\"" CH[k] "\"}"); break }
          n++; ID[n] = id; t = tolower($5); gsub(/[^a-z0-9]+/, " ", t)
          W[n] = ""; nw = split(t, ws, " ")
          for (k = 1; k <= nw; k++) if (!(ws[k] in STOP) && index(" " W[n] " ", " " ws[k] " ") == 0) W[n] = W[n] " " ws[k]
      }
      END {
          for (i = 1; i < n; i++) for (j = i + 1; j <= n; j++) {
              ni = split(W[i], A, " "); nj = split(W[j], B, " "); if (ni < 2 || nj < 2) continue
              both = 0; for (k = 1; k <= ni; k++) if (index(W[j] " ", " " A[k] " ")) both++
              if (both / (ni + nj - both) >= 0.8) add("maybe_duplicate", "{\"ids\":[\"" ID[i] "\",\"" ID[j] "\"]}")
          }
          printf "{\"stale_days\":%d,\"stale\":[%s],\"waits_user\":[%s],\"waits_external\":[%s],\"maybe_done\":[%s],\"maybe_duplicate\":[%s]}", \
              sd, L["stale"], L["waits_user"], L["waits_external"], L["maybe_done"], L["maybe_duplicate"]
      }' "$w/members"
    rm -rf "$w"
}

# --- Output JSON ---
if [ "$BACKLOG" = 1 ]; then
    open=$(printf '%s\n' "$rows" | awk -F'\t' '$1 >= 1 && $1 <= 4' | wc -l | tr -d ' ')
    printf '{"scope":"backlog"'
    [ "$HAS_TAG" = 1 ] && printf ',"tag":"%s"' "$(json_escape "$TAG")"
    printf ',"open":%d,"health":%s}\n' "$open" "$(health_json)"
    exit 0
fi
printf '{"id":"%s","title":"%s","status":"%s"' "$FULL_ID" "$(json_escape "$epic_title")" "$epic_status"
[ -n "$epic_priority" ] && printf ',"priority":"%s"' "$epic_priority"
[ -n "$epic_name" ] && printf ',"epic-name":"%s"' "$(json_escape "$epic_name")"
[ -n "$epic_goal" ] && printf ',"goal":"%s"' "$(json_escape "$epic_goal")"
printf ',"subtasks":[%s],"queue":[%s]' "$subtasks_json" "$queue_json"
[ -n "$recommend_id" ] && printf ',"recommend":"%s"' "$recommend_id"
[ -n "$recommend_reason" ] && printf ',"recommend_reason":"%s"' "$recommend_reason"
[ "$MODE" = health ] && printf ',"health":%s' "$(health_json)"
printf '}\n'
