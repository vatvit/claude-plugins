#!/usr/bin/env bash
# survey.sh — onboard a legacy project: find the docs it already has, plan, build docs/.
# Sourced by docs.sh, never executed. Relies on lib.sh, external.sh and move.sh (the mover, the link
# rewriter and the mention scanner) being sourced first.
#
#   docs.sh survey [project]            read-only; prints the plan, one row per source
#   docs.sh onboard <plan> [project]    applies an approved plan (survey output, edited)
#
# A plan row is tab-separated:  action<TAB>kind<TAB>source<TAB>destination<TAB>bytes
#
#   move    source -> destination under docs/ (git mv when tracked); links rewritten both ways
#   link    left in place, listed in docs/_index.md's sources block (README, code-side docs)
#   ignore  left in place, listed in that block under "Not documentation"
#   adopt   already under docs/ but has no frontmatter; onboard adds it
#   write   a doc to write from the code (Claude's job; onboard only reports it)
#   cite    evidence for a `write` row (Makefile, compose, CI); never acted on
#
# Everything is relative to the project, and both commands run inside it. A source is
# handled once it is under docs/ with frontmatter or linked from a doc under docs/ — so the
# sources block is what makes a second survey propose nothing. `write` and `cite` rows are
# proposed only before the first onboard, when docs/_index.md has no sources block yet.

SOURCES_START="<!-- SOURCES:START — written by docs.sh onboard; sources kept in place, linked from here -->"
SOURCES_END="<!-- SOURCES:END -->"
ONBOARD_ACTIONS="move link ignore adopt write cite"

# onboarded -> 0 when docs/_index.md carries the sources block, i.e. onboard has run
onboarded() { [ -f docs/_index.md ] && has_marker docs/_index.md "$SOURCES_START"; }

# survey_rows -> plan rows without the bytes column. Runs in the project.
survey_rows() {
  local files linked nofm ob=0 f
  files="$(mktemp)"; linked="$(mktemp)"; nofm="$(mktemp)"
  project_files > "$files"
  if [ -d docs ]; then
    doc_links docs | cut -f3 > "$linked"
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      [ "$(head -n 1 "$f")" = "---" ] || normalize_path "$f" >> "$nofm"
    done <<EOF
$(docs_find docs "" -type f -name '*.md' | csort)
EOF
  fi
  onboarded && ob=1
  awk -v linkedf="$linked" -v nofmf="$nofm" -v ob="$ob" -v exts="$EXTERNAL_EXTS" '
    function base(p,   i) { i = split(p, a, "/"); return a[i] }
    function ext(p,   b, i) { b = tolower(base(p)); i = split(b, a, "."); return i > 1 ? a[i] : "" }
    # a destination nothing else claims: on a clash, the parent folder name goes in front
    function claim(d, src,   b, dir, i, n) {
      if (!(d in taken)) { taken[d] = 1; return d }
      n = split(src, s, "/"); b = base(d); dir = substr(d, 1, length(d) - length(b))
      d = dir (n > 1 ? s[n - 1] : "root") "-" b
      for (i = 2; d in taken; i++) d = dir i "-" b
      taken[d] = 1; return d
    }
    function row(a, k, s, d) { printf "%s\t%s\t%s\t%s\n", a, k, s, d }
    BEGIN {
      while ((getline l < linkedf) > 0) linked[l] = 1
      while ((getline l < nofmf) > 0) nofm[l] = 1
      n = split(exts, x, " "); for (i = 1; i <= n; i++) isext[x[i]] = 1
      n = split("doc documentation wiki", x, " "); for (i = 1; i <= n; i++) docdir[x[i]] = 1
      n = split("adr adrs decisions", x, " "); for (i = 1; i <= n; i++) adrdir[x[i]] = 1
      n = split("md markdown rst adoc txt", x, " "); for (i = 1; i <= n; i++) prose[x[i]] = 1
    }
    { f[++nf] = $0; taken[$0] = 1 }
    END {
      for (j = 1; j <= nf; j++) {
        p = f[j]; lp = tolower(p); b = tolower(base(p)); e = ext(p)
        c = split(p, part, "/"); split(lp, lpart, "/")
        if (index(p, "docs/") == 1) {
          if (p in nofm) row("adopt", "docs", p, p)
          continue
        }
        if (p in linked) continue
        # evidence for how to run, build and test
        if (b == "makefile" || b == "gnumakefile" || b == "justfile" || b == "taskfile.yml" || b == "jenkinsfile" \
            || b ~ /^dockerfile/ || b ~ /^(docker-)?compose[^\/]*\.ya?ml$/ || p == ".gitlab-ci.yml" \
            || index(p, ".github/workflows/") == 1 || b == "azure-pipelines.yml" || b == "bitbucket-pipelines.yml") {
          if (!ob) row("cite", "build", p, "-")
          continue
        }
        if (b == "claude.md" || b == "agents.md") { row("link", "agent", p, "-"); continue }
        if (b ~ /^(readme|changelog|contributing|code_of_conduct|security|history)(\.(md|markdown|rst|adoc|txt))?$/) {
          row("link", "meta", p, "-"); continue
        }
        if (b ~ /^(openapi|swagger|asyncapi)/ && (e == "yaml" || e == "yml" || e == "json")) {
          row("link", "api", p, "-"); continue
        }
        # a documentation folder moves wholesale, images and all, so its links keep working
        for (i = 1; i < c; i++) if ((lpart[i] in docdir) || (lpart[i] in adrdir)) break
        if (i < c) {
          rest = ""; for (k = i + 1; k <= c; k++) rest = rest (rest == "" ? "" : "/") part[k]
          if (lpart[i] in adrdir) { kind = "adr"; d = "docs/decisions/" rest }
          else if (e in isext) { kind = "external"; d = "docs/external/" rest }
          else { kind = (e in prose) ? "doc" : "asset"; d = "docs/" rest }
          # a .txt reads as markdown as it is, so it moves as one and gets frontmatter
          if (e == "markdown") d = substr(d, 1, length(d) - 8) "md"
          else if (e == "txt") d = substr(d, 1, length(d) - 3) "md"
          row("move", kind, p, claim(d, p)); continue
        }
        if (e in isext) { row("ignore", "external", p, "-"); continue }
        if (e == "md" || e == "markdown" || e == "rst" || e == "adoc") {
          if (c == 1) {
            d = "docs/" tolower(p); if (e == "markdown") d = substr(d, 1, length(d) - 8) "md"
            row("move", "doc", p, claim(d, p))
          } else row("link", "doc", p, "-")
        }
      }
      if (!ob) {
        n = split("overview.md architecture.md how-to-run.md", w, " ")
        for (i = 1; i <= n; i++) {
          for (j = 1; j <= nf; j++) if (tolower(base(f[j])) == w[i] && index(f[j], "docs/") == 1) break
          if (j > nf && !(("docs/" w[i]) in taken)) row("write", "from-code", "-", "docs/" w[i])
        }
      }
    }' "$files"
  rm -f "$files" "$linked" "$nofm"
  return 0
}

cmd_survey() {
  local project="${1:-.}"
  [ -d "$project" ] || { echo "No such project: $project" >&2; return 1; }
  (
    cd "$project" || exit 1
    printf '# action\tkind\tsource\tdestination\tbytes\n'
    while IFS=$'\t' read -r a k s d; do
      [ -n "$a" ] || continue
      if [ "$s" = "-" ]; then n="-"; else n="$(wc -c < "$s" | tr -d ' ')"; fi
      printf '%s\t%s\t%s\t%s\t%s\n' "$a" "$k" "$s" "$d" "$n"
    done <<EOF
$(survey_rows)
EOF
  )
}

# plan_check <plan> -> reports every problem; non-zero if any. Runs in the project.
plan_check() {
  local rc=0 a k s d seen known
  seen="$(mktemp)"
  while IFS=$'\t' read -r a k s d _; do
    case "$a" in ''|'#'*) continue ;; esac
    known=0; for k in $ONBOARD_ACTIONS; do [ "$k" = "$a" ] && known=1; done
    [ "$known" = 1 ] || { echo "PLAN: unknown action '$a' for $s" >&2; rc=1; continue; }
    case "$a" in write|cite) continue ;; esac
    case "/$s/" in */../*|//*) echo "PLAN: source must be inside the project: $s" >&2; rc=1; continue ;; esac
    [ -f "$s" ] || { echo "PLAN: no such file: $s" >&2; rc=1; continue; }
    case "$a" in
      move)
        case "/$d/" in /docs/*/) ;; *) echo "PLAN: destination must be under docs/: $s -> $d" >&2; rc=1; continue ;; esac
        case "/$d/" in */../*) echo "PLAN: destination must be inside docs/: $d" >&2; rc=1; continue ;; esac
        [ -e "$d" ] && { echo "PLAN: refusing to overwrite: $d" >&2; rc=1; continue; }
        grep -qxF -- "$d" "$seen" && { echo "PLAN: two sources move to $d" >&2; rc=1; continue; }
        printf '%s\n' "$d" >> "$seen" ;;
      adopt)
        case "$s" in docs/*.md) ;; *) echo "PLAN: adopt is for a doc under docs/: $s" >&2; rc=1 ;; esac ;;
    esac
  done < "$1"
  rm -f "$seen"
  return $rc
}

# add_frontmatter <file> — title from the first `# ` heading (else the file name), and the
# description left as TODO, the same placeholder `index` gives a new _index.md
add_frontmatter() {
  local f="$1" title tmp
  [ "$(head -n 1 "$f")" = "---" ] && return 0
  title="$(awk '/^# / { sub(/^# +/, ""); print; exit }' "$f")"
  [ -n "$title" ] || { title="$(basename "$f")"; title="${title%.*}"; }
  tmp="$(mktemp)"
  { printf -- '---\ntitle: %s\ndescription: TODO\n---\n\n' "$title"; cat "$f"; } > "$tmp"
  mv "$tmp" "$f"
  echo "FRONTMATTER: $f"
}

# write_sources <rowsfile> — merge `link`/`ignore` rows into docs/_index.md's sources block.
# Rows already in the block are kept, so the block only grows; a stale row is a broken link
# that `links` reports.
write_sources() {
  local rows="$1" all block tmp sec path kind
  all="$(mktemp)"; block="$(mktemp)"
  if onboarded; then   # rows already there, read back from the block's own lines
    awk -v s="$SOURCES_START" -v e="$SOURCES_END" '
      $0 == s { on = 1; sec = "link"; next } $0 == e { on = 0 }
      on && /^### Not documentation/ { sec = "ignore" }
      on && /^- \[`/ { p = $0; sub(/^- \[`/, "", p); k = p; sub(/`.*$/, "", p)
                       sub(/^.* — /, "", k); if (k == $0) k = "-"; printf "%s\t%s\t%s\n", sec, p, k }' docs/_index.md > "$all"
  fi
  cat "$rows" >> "$all"
  {
    printf '%s\n## Elsewhere in this repository\n\n' "$SOURCES_START"
    printf 'Documentation kept beside the code it describes, linked rather than moved.\n\n'
    csort -u "$all" | awk -F'\t' '$1 == "link"' | while IFS=$'\t' read -r sec path kind; do
      printf -- '- [`%s`](%s) — %s\n' "$path" "$(md_dest "$(relpath docs "$path")")" "$kind"
    done
    if awk -F'\t' '$1 == "ignore" { f = 1 } END { exit !f }' "$all"; then
      printf '\n### Not documentation\n\n'
      csort -u "$all" | awk -F'\t' '$1 == "ignore"' | while IFS=$'\t' read -r sec path kind; do
        printf -- '- [`%s`](%s) — %s\n' "$path" "$(md_dest "$(relpath docs "$path")")" "$kind"
      done
    fi
    printf '%s\n' "$SOURCES_END"
  } > "$block"
  tmp="$(mktemp)"
  if onboarded; then
    block_rewrite docs/_index.md "$SOURCES_START" "$SOURCES_END" "$block" > "$tmp"
  else
    { cat docs/_index.md; printf '\n'; cat "$block"; } > "$tmp"
  fi
  write_if_changed "$tmp" docs/_index.md "SOURCES" || true
  rm -f "$all" "$block"
}

cmd_onboard() {
  local plan="${1:-}" project="${2:-.}"
  [ -n "$plan" ] || { echo "Usage: docs.sh onboard <plan-file> [project]" >&2; return 2; }
  [ -f "$plan" ] || { echo "No such plan: $plan" >&2; return 1; }
  [ -d "$project" ] || { echo "No such project: $project" >&2; return 1; }
  plan="$(cd "$(dirname "$plan")" && pwd)/$(basename "$plan")"
  (
    cd "$project" || exit 1
    plan_check "$plan" || { echo "Plan rejected; nothing was changed." >&2; exit 1; }
    moves="$(mktemp)"; rows="$(mktemp)"
    while IFS=$'\t' read -r a k s d _; do
      case "$a" in
        move) printf '%s\t%s\n' "$s" "$d" >> "$moves" ;;
        link|ignore) printf '%s\t%s\t%s\n' "$a" "$s" "$k" >> "$rows" ;;
      esac
    done < "$plan"

    while IFS=$'\t' read -r s d; do
      [ -n "$s" ] && { move_file "$s" "$d" || exit 1; }
    done < "$moves"

    if [ -s "$moves" ]; then
      while IFS= read -r f; do
        case "$f" in *.md) rewrite_links "$f" "$(moved_from "$moves" "$f")" "$moves" ;; esac
      done <<EOF
$(project_files)
EOF
      # non-markdown text naming a moved file: reported, never rewritten (markdown links were)
      awk -F'\t' '{ print $1 "\t" $2 "\t0" }' "$moves" > "$moves.m"
      project_files | text_files > "$moves.l"
      report_mentions "$moves.m" "$moves.l"
      rm -f "$moves.m" "$moves.l"
    fi

    while IFS=$'\t' read -r a k s d _; do
      case "$a" in
        move) case "$d" in
                *.md) add_frontmatter "$d" ;;
                *) [ "$k" != doc ] || echo "REVIEW: $d is not markdown: no frontmatter, not in _index.md; convert it, or link it from a doc" ;;
              esac ;;
        adopt) add_frontmatter "$s" ;;
        write) echo "TO WRITE: $d" ;;
      esac
    done < "$plan"

    mkdir -p docs
    cmd_index --write docs
    write_sources "$rows"
    rm -f "$moves" "$rows"
    out="$(cmd_links docs || true)"
    [ -z "$out" ] || printf '%s\n' "$out"
    exit 0
  )
}
