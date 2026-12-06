#!/usr/bin/env bash
# standalone.test.sh — the plugin works alone (root CLAUDE.md, Plugin Independence: "Prove it"): copy
# it where there are no sibling plugins and no repo root, and run the other suites from the copy.
. "$(dirname "$0")/helpers.sh"

echo "standalone"
solo="$(fresh solo)/process-lifecycle"
cp -R "$S/.." "$solo"
rc=0
for t in "$solo"/scripts/test/*.test.sh; do
    case "$t" in */standalone.test.sh) continue ;; esac
    bash "$t" > "$TMP/solo.log" 2>&1 || { rc=1; cat "$TMP/solo.log"; }
done
check "P1 every suite passes in a copy with no siblings" 0 "$rc"
check "P2 the copy has no repo root above it" "no" "$([ -e "$solo/../.claude-plugin/marketplace.json" ] && echo yes || echo no)"

summary
