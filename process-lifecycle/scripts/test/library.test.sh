#!/usr/bin/env bash
# library.test.sh — several definition folders (libraries): names, full ids <library>/<process>, a bare
# id meaning "in my own library", the snapshot keeping the layout, and the libraries listing.
. "$(dirname "$0")/helpers.sh"

at() { local p="$1"; shift; out="$(cd "$p" && CLAUDE_PROJECT_DIR="$p" bash "$S/process.sh" "$@" 2>&1)"; rc=$?; }
runid() { printf '%s\n' "$out" | sed -n 's/^run: //p' | head -1; }

p=$(fresh lib); mkdir -p "$p/processes" "$p/lib/company" "$p/lib/team"
printf -- '---\nprovider: git\nremote-url: https://example.com/company.git\npurpose: reference\nscope: company\n---\n' > "$p/lib/company/.source.md"
printf -- '---\nname: acme/team-a\nprovider: copy\nscope: team\n---\n' > "$p/lib/team/.source.md"
def "$p/processes" top <<'EOF'
---
process: top
version: 1
---
### go
kind: call
run: company/release

### ok
kind: approval
needs: [go]
by: user
EOF
def "$p/lib/company" release <<'EOF'
---
process: release
version: 2
---
### build
kind: action
level: L2

### part
kind: call
needs: [build]
run: sub

### fine
kind: approval
needs: [part]
by: user
EOF
def "$p/lib/company" sub <<'EOF'
---
process: sub
version: 1
---
### step
kind: action
level: L4
run: s.sh
EOF
def "$p/lib/team" release <<'EOF'
---
process: release
version: 7
---
### ask
kind: question
level: L0
EOF
printf '{ "definitions": ["processes", "lib/company", "lib/team"] }\n' > "$p/.process-lifecycle.json"

echo "library: lint and show across libraries"
at "$p" lint
check "B1 lint with no path reads every library; one id in two libraries is no clash" "0|no" "$rc|$(has dup-process "$out")"
check "B1 it counts every process" "yes" "$(has 'in 4 processes' "$out")"
at "$p" show company/release
check "B2 show takes a full id; a bare call resolves in its own library" "0|yes|yes" "$rc|$(has 'company/release' "$out")|$(has 'company/sub' "$out")"
at "$p" show top
check "B2 a bare id in show is the project's own" "0|yes" "$rc|$(has 'company/release' "$out")"

echo "library: libraries"
at "$p" libraries
check "B3 one line per library: name, folder, processes, origin" "yes|yes|yes" \
    "$(has '(project)  processes  1 process' "$out")|$(has 'company  lib/company  2 processes  git https://example.com/company.git  writes never  scope company' "$out")|$(has 'acme/team-a  lib/team  1 process  copy  writes never  scope team' "$out")"

echo "library: start"
at "$p" start acme/team-a/release
r=$(runid)
check "B4 start by full id; the run id has the library" "0|yes" "$rc|$(has 'acme-team-a-release-' "$r")"
check "B4 the snapshot keeps the layout; next names the full id" "yes|yes" \
    "$([ -f "$p/.process-lifecycle/runs/$r/defs/acme/team-a/release.md" ] && echo yes)|$(has 'process: acme/team-a/release 7' "$out")"
at "$p" start release
check "B5 a bare id is the project's own; found elsewhere, a hint with the full ids" "1|yes|yes" \
    "$rc|$(has 'company/release' "$out")|$(has 'acme/team-a/release' "$out")"
at "$p" start top
r=$(runid)
check "B6 a call across libraries starts a child of the full id" "0|yes" "$rc|$(has 'process: company/release' "$(cat "$p/.process-lifecycle/runs/$r.go/run.md")")"
at "$p" record "$r.go" build done
at "$p" next "$r.go"
check "B6 the child's bare call resolves in its own library, from the snapshot" "yes" "$(has "$r.go.part" "$out")"
at "$p" runs
check "B7 runs show full ids" "yes|yes" "$(has 'company/release' "$out")|$(has 'acme/team-a/release' "$out")"

echo "library: errors"
q=$(fresh lib2); mkdir -p "$q/processes" "$q/lib/x"
def "$q/processes" own <<'EOF'
---
process: own
version: 1
---
### go
kind: call
run: release

### ok
kind: approval
needs: [go]
by: user
EOF
def "$q/lib/x" release <<'EOF'
---
process: release
version: 1
---
### a
kind: action
level: L4
run: a.sh
EOF
printf '{ "definitions": "processes, lib/x" }\n' > "$q/.process-lifecycle.json"
at "$q" lint
check "B8 a bare run is looked up only in its own library" "1|yes" "$rc|$(has 'ERROR run' "$out")"
check "B8 the error names the full id it may mean" "yes" "$(has 'x/release' "$out")"
check "B9 definitions may be a comma-separated string" "yes" "$(has 'in 2 processes' "$out")"
mkdir -p "$q/lib/y"; printf -- '---\nname: x\n---\n' > "$q/lib/y/.source.md"
printf '{ "definitions": ["processes", "lib/x", "lib/y"] }\n' > "$q/.process-lifecycle.json"
at "$q" lint
check "B10 two libraries with one name are refused" "1|yes" "$rc|$(has 'two libraries named x' "$out")"
printf '{ "definitions": ["processes", "lib/none"] }\n' > "$q/.process-lifecycle.json"
at "$q" lint
check "B11 a missing library folder is an error" "1|yes" "$rc|$(has 'lib/none' "$out")"

summary
