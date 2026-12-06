#!/usr/bin/env bash
# home.test.sh — the project folder is enough (root CLAUDE.md, "Without HOME"): lint and show never
# touch HOME, and a run lives in the project, so they work with HOME unset, missing or read-only.
. "$(dirname "$0")/helpers.sh"

echo "home"
out="$(env -u HOME bash "$S/process.sh" lint "$FIX/release" 2>&1)"; rc=$?
check "H1 HOME unset: lint works" "0|yes" "$rc|$(has 'in 2 processes' "$out")"

out="$(HOME="$TMP/missing" bash "$S/process.sh" show plugin-release "$FIX/release" 2>&1)"; rc=$?
check "H2 HOME missing: show works" "0|plugin-release 0.1" "$rc|$(printf '%s\n' "$out" | head -1)"

ro=$(fresh ro); chmod 555 "$ro"
out="$(HOME="$ro" bash "$S/process.sh" lint "$FIX/release" 2>&1)"; rc=$?
check "H3 HOME read-only: lint works, writes nothing there" "0|" "$rc|$(ls -A "$ro")"
chmod 755 "$ro"

p=$(fresh hp); mkdir -p "$p/processes"; cp "$FIX/release/plugin-release.md" "$FIX/release/plugin-release-one.md" "$p/processes/"
out="$(cd "$p" && env -u HOME -u CLAUDE_PROJECT_DIR bash "$S/process.sh" start plugin-release change=x 2>&1)"; rc=$?
check "H4 HOME unset: a run starts in the project" "0|yes" "$rc|$([ -f "$p/.process-lifecycle/runs/$(printf '%s\n' "$out" | sed -n 's/^run: //p' | head -1)/run.md" ] && echo yes)"

summary
