#!/usr/bin/env bash
# Tests for scripts/mirror-export.sh (docs/mirror.md), on a fixture source and mirror. Dual-target:
#   bash scripts/test/mirror-export.test.sh
#   docker run --rm -v "$PWD":/w -w /w bash:5 sh -c 'apk add -q git && bash scripts/test/mirror-export.test.sh'
set -uo pipefail
D="$(cd "$(dirname "$0")" && pwd -P)"; ROOT="$D/../.."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; failn=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); echo "  ok $1"; else failn=$((failn + 1)); echo "  FAIL $1"; echo "    want: $2"; echo "    got:  $3"; fi; }
yn() { if "$@" > /dev/null 2>&1; then echo yes; else echo no; fi; }
has() { case "$2" in *"$1"*) echo yes ;; *) echo no ;; esac; }
export GIT_CONFIG_NOSYSTEM=1 HOME="$T/home"; mkdir -p "$HOME"
git config --global user.name "Source Person"; git config --global user.email "source@example.com"
git config --global init.defaultBranch main

# The source: the scripts under test, docs-manager (the exported index generator), names to replace.
S="$T/src"; git init -q "$S"; mkdir -p "$S/scripts" "$S/.claude-plugin" "$S/plug/scripts" "$S/docs/guides" "$S/docs/notes"
cp "$ROOT/scripts/mirror-export.sh" "$ROOT/scripts/check-push-leaks.sh" "$S/scripts/"
cp -R "$ROOT/docs-manager" "$S/docs-manager"
cat > "$S/scripts/mirror.conf" <<'X'
# test identity
id.url=https://example.org/srcowner
id.marketplace=srcowner-plugins
id.owner=srcowner
id.name=Sam
exclude=CLAUDE.md
exclude=docs/guides/
X
cat > "$S/.claude-plugin/marketplace.json" <<'X'
{
  "name": "srcowner-plugins",
  "owner": {
    "name": "Sam"
  },
  "plugins": [
    {
      "name": "plug",
      "source": "./plug"
    }
  ]
}
X
printf 'Install: /plugin install plug@srcowner-plugins\nBy Sam, see https://example.org/srcowner (Samuel and srcownerish stay).\nno final newline' > "$S/plug/README.md"
printf '#!/usr/bin/env bash\necho srcowner\n' > "$S/plug/scripts/run.sh"; chmod +x "$S/plug/scripts/run.sh"
printf '\000\001srcowner\000' > "$S/plug/blob.bin"
printf 'dev notes of srcowner\n' > "$S/CLAUDE.md"
printf -- '---\ntitle: g\ndescription: Guide.\n---\n\n# g\n' > "$S/docs/guides/g.md"
printf -- '---\ntitle: n\ndescription: A note.\n---\n\n# n\n' > "$S/docs/notes/n.md"
(cd "$S" && bash docs-manager/scripts/docs.sh index --write > /dev/null)
git -C "$S" add -A && git -C "$S" commit -q -m "base"
sc() { (cd "$S" && "$@") > /dev/null && git -C "$S" add -A && git -C "$S" commit -q -m "$msg"; }   # msg=… sc <cmd>

# The mirror: its own identity, its conf committed.
M="$T/mir"; mkdir -p "$M/.mirror"; git -C "$M" init -q
git -C "$M" config user.name "Mirror Person"; git -C "$M" config user.email "mirror@example.net"
printf 'id.url=https://example.net/mirrowner\nid.marketplace=mirr-plugins\nid.owner=mirrowner\nid.name=Max\n' > "$M/.mirror/conf"
git -C "$M" add -A && git -C "$M" commit -q -m "mirror conf"
mx() { out="$(bash "$S/scripts/mirror-export.sh" "$@" 2>&1)"; rc=$?; }
heads() { git -C "$M" rev-list --count HEAD; }

echo "-- first export"
mx status "$M"; check "status before any export" "never exported" "$out"
mx export "$M"
check "exits 0" 0 "$rc$([ "$rc" = 0 ] || printf ': %s' "$out")"
check "names replaced as whole words, the rest kept byte for byte" "$(printf 'Install: /plugin install plug@mirr-plugins\nBy Max, see https://example.net/mirrowner (Samuel and srcownerish stay).\nno final newline')" "$(cat "$M/plug/README.md")"
check "…in marketplace.json too" yes "$(yn grep -q '"name": "mirr-plugins"' "$M/.claude-plugin/marketplace.json")"
check "exec bit kept" yes "$(yn test -x "$M/plug/scripts/run.sh")"
check "a binary file copied as it is" yes "$(yn cmp -s "$S/plug/blob.bin" "$M/plug/blob.bin")"
check "excluded paths are not exported" no:no "$( [ -e "$M/CLAUDE.md" ] && echo yes || echo no):$( [ -e "$M/docs/guides" ] && echo yes || echo no)"
check "the doc index regenerated without them" no:yes "$(yn grep -q 'guides/' "$M/docs/_index.md"):$(yn grep -q 'notes/' "$M/docs/_index.md")"
check "manifest and upstream recorded" yes:"$(git -C "$S" rev-parse HEAD)" "$(yn grep -q '	plug/README.md$' "$M/.mirror/manifest"):$(cat "$M/.mirror/upstream")"
check "one commit, by the mirror's identity" "2:Mirror Person" "$(heads):$(git -C "$M" log -1 --format=%an)"
check "…with a snapshot message and trailer" "yes:yes" "$(has 'Snapshot from upstream' "$(git -C "$M" log -1 --format=%B)"):$(has "Upstream: $(git -C "$S" rev-parse HEAD | cut -c1-12)" "$(git -C "$M" log -1 --format=%B)")"
check "the source's author never reaches the mirror" no "$(has 'Source Person' "$(git -C "$M" log --format='%an %ae %cn %ce')")"
mx export "$M"
check "a second run with no source change is a no-op" "0:2:yes" "$rc:$(heads):$(has 'up to date' "$out")"

echo "-- drift and sync"
msg="dev notes only" sc sh -c 'echo more >> CLAUDE.md'
mx status "$M"; check "a commit to an excluded path is no drift" "behind: 0" "${out%% source*}"
mx export "$M"; check "…and exports nothing" "0:2" "$rc:$(heads)"
msg="plug: tell srcowner users more" sc sh -c 'printf "more\n" >> plug/scripts/run.sh'
mx status "$M"; check "drift counts the source commits since the last sync" "behind: 1" "${out%% source*}"
mx export "$M"
check "sync commits" "0:3" "$rc:$(heads)"
body="$(git -C "$M" log -1 --format=%B)"
check "…listing the upstream subjects with names replaced" yes:no "$(has '- plug: tell mirrowner users more' "$body"):$(has srcowner "$body")"
check "…and the range as a trailer" yes "$(has "Upstream: $(git -C "$S" rev-parse HEAD~2 | cut -c1-12)..$(git -C "$S" rev-parse HEAD | cut -c1-12)" "$body")"

echo "-- the leak gate"
before="$(git -C "$M" rev-parse HEAD)"
msg="note" sc sh -c 'printf "a\nWritten by SRCOWNER\n" > plug/NOTE.md'
mx export "$M"
check "a name left in the export stops the run" 2 "$rc"
check "…naming file and line" yes "$(has 'plug/NOTE.md:2	Written by SRCOWNER' "$out")"
check "…with no commit, the mirror as it was" "$before:" "$(git -C "$M" rev-parse HEAD):$(git -C "$M" status --porcelain)"
msg="note fixed" sc sh -c 'printf "a\nWritten by us\n" > plug/NOTE.md'
mx export "$M"; check "a clean change then goes" 0 "$rc"
printf 'forbidden-word\n' > "$M/.git/push-deny"
msg="word" sc sh -c 'printf "a forbidden-word\n" > plug/W.md'
mx export "$M"; check "the mirror's own deny list counts too" "2:yes" "$rc:$(has 'plug/W.md:1' "$out")"
rm "$M/.git/push-deny"; mx export "$M"

echo "-- the mirror's own additions"
mkdir -p "$M/extra" "$M/docs/own"; printf 'mine\n' > "$M/extra/x.md"
printf -- '---\ntitle: own\ndescription: Mirror docs.\n---\n\n# own\n' > "$M/docs/own/o.md"
printf '    {\n      "name": "extra",\n      "source": "./extra"\n    }\n' > "$M/.mirror/marketplace-overlay.json"
(cd "$M" && bash docs-manager/scripts/docs.sh index --write > /dev/null); git -C "$M" add -A; git -C "$M" commit -q -m "mirror: own plugin and docs"
msg="plug change" sc sh -c 'echo x >> plug/README.md'
mx export "$M"
check "a sync with a mirror-only plugin and docs goes (the index block is the export's)" 0 "$rc$([ "$rc" = 0 ] || printf ': %s' "$out")"
check "…the mirror-only file survives" mine "$(cat "$M/extra/x.md")"
check "…marketplace.json lists both" yes:yes "$(yn grep -q '"name": "plug"' "$M/.claude-plugin/marketplace.json"):$(yn grep -q '"name": "extra"' "$M/.claude-plugin/marketplace.json")"
check "…and stays valid JSON shape" yes "$(yn grep -q '^    },$' "$M/.claude-plugin/marketplace.json")"
check "…the index lists the mirror's docs" yes "$(yn grep -q 'own/' "$M/docs/_index.md")"

echo "-- refusals"
printf 'edited\n' >> "$M/plug/README.md"; git -C "$M" commit -q -am "mirror edit"
msg="another" sc sh -c 'echo y >> plug/scripts/run.sh'
mx export "$M"
check "a managed file edited in the mirror refuses the sync, naming it" "2:yes" "$rc:$(has '  plug/README.md' "$out")"
git -C "$M" revert --no-edit HEAD > /dev/null
mx export "$M"; check "…and goes once the edit is undone" 0 "$rc$([ "$rc" = 0 ] || printf ': %s' "$out")"
printf 'mirror text\n' > "$M/plug/NEW.md"; git -C "$M" add -A; git -C "$M" commit -q -m "mirror: a file"
msg="new file" sc sh -c 'printf "source text\n" > plug/NEW.md'
mx export "$M"; check "a source file colliding with a mirror-only file is refused" "2:yes" "$rc:$(has '  plug/NEW.md' "$out")"
mx export "$M" --adopt; check "…unless adopted" "0:source text" "$rc:$(cat "$M/plug/NEW.md")"
msg="gone" sc git rm -q plug/NEW.md
mx export "$M"; check "a file the source dropped is dropped" "0:no" "$rc:$( [ -e "$M/plug/NEW.md" ] && echo yes || echo no)"
printf 'x\n' > "$M/dirty"; mx export "$M"; check "a dirty mirror is refused" 2 "$rc"; rm "$M/dirty"
printf 'id.url=a\nid.marketplace=b\nid.owner=c\n' > "$M/.mirror/conf"; git -C "$M" commit -q -am "conf"
msg="more" sc sh -c 'echo z >> plug/README.md'
mx export "$M"; check "a key the mirror has no value for is refused, named" "2:yes" "$rc:$(has 'id.name' "$out")"

echo "mirror-export: $pass passed, $failn failed"
[ "$failn" -eq 0 ]
