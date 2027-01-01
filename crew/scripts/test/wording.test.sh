#!/usr/bin/env bash
# PLUG-060: one task, one session. The skill and the scripts say so, and never speak of a
# "slice" — an undefined word that read as "a piece of a task shared out between sessions".
. "$(dirname "$0")/helpers.sh"
K="$S/../skills/crew"

echo "-- no 'slice' in the skill, its references or the scripts"
hits="$(grep -rli 'slice' "$K" "$S" "$S/../hooks" | grep -v '/test/' || true)"
check "no file says slice" "" "$hits"

echo "-- the rule is stated"
out="$(cat "$K/SKILL.md")"
check "SKILL.md: one task, one session" yes "$(contains "One task, one session" "$out")"
check "SKILL.md: split into sub-tasks to work in parallel" yes "$(contains "sub-tasks" "$out")"
out="$(cat "$K/references/playbook.md")"
check "playbook: one task, one session" yes "$(contains "One task, one session" "$out")"
check "playbook: ownership moves by an explicit hand-over" yes "$(contains "never has two owners" "$out")"

echo "-- coordinator/worker is a position; a role is a speciality (PLUG-221)"
hits="$(grep -rnE '^## Roles|^- roles:|take the role|coordinator role|skill, Roles|name, role|<role>\)' "$K" "$S/../README.md" "$S" "$S/../hooks" | grep -v '/test/' || true)"
check "no text calls a position a role" "" "$hits"
check "SKILL.md: Positions" yes "$(contains "## Positions" "$(cat "$K/SKILL.md")")"
check "SKILL.md points to the roles reference" yes "$(contains "references/roles.md" "$(cat "$K/SKILL.md")")"

echo "-- leads: one place for the rules, and the role plugin knows nothing of them (PLUG-222)"
check "the table and the dispute rules are in teams.md only" "teams.md" "$(cd "$K" && grep -rlE '^\| Assigns tasks|No second round' . | sed 's|.*/||' | paste -sd' ' -)"
check "SKILL.md, roles.md, watch.md, playbook.md point there" 4 "$(cd "$K" && grep -lE 'teams\.md|lead leads|crew with leads' SKILL.md references/roles.md references/watch.md references/playbook.md | grep -c .)"
check "crew never reads role.md or a role's memory" "" "$(grep -nE '\.roles/|role\.md' "$S"/*.sh "$S"/*.d/*.sh "$S"/../hooks/*.sh || true)"
P="$S/../../role"     # absent when crew is tested alone
check "the role plugin names no lead or team" "" "$([ ! -d "$P" ] || grep -rniE '\bteam lead|worker-lead|lead=|your lead' "$P" || true)"

finish
