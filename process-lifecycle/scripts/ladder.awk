# ladder.awk — the ladder report. Input: run.awk telemetry lines from every run, sorted by start time:
#   run<TAB>started<TAB>process<TAB>node<TAB>level<TAB>kind<TAB>clean|rework<TAB>minutes<TAB>value
# -v UP (clean runs in a row to move up), DOWN (rework percent to move down), MIN (runs before a step can
# move down), FILTER (one process, or empty). Evidence counts only the runs at a step's current level: the
# level of its latest run, so a step that was just moved starts afresh.

BEGIN { FS = "\t" }

FILTER != "" && ($3 "") != FILTER { next }

{
    k = $3 SUBSEP $4
    if (!(k in n)) { nk++; keys[nk] = k; pname[k] = $3; nname[k] = $4 }
    n[k]++; m = n[k]
    lv[k, m] = $5; kd[k] = $6; oc[k, m] = $7; mins[k, m] = $8; vl[k, m] = $9
    if (!(($1 "") in seen)) { seen[$1 ""] = 1; runs++ }
}

function rank(l) { return substr(l, 2) + 0 }

END {
    if (!nk) { print "ladder: no finished steps" (FILTER == "" ? "" : " of " FILTER); exit 0 }
    print "ladder: " runs " runs read; up after " UP " clean runs in a row, down at " DOWN "% rework over " MIN "+ runs"
    cand = 0
    for (x = 1; x <= nk; x++) {
        k = keys[x]; last = n[k]; cur = lv[k, last]; r = rank(cur)
        # the runs at the current level, newest last
        c = 0; split("", w)
        for (j = 1; j <= last; j++) if ((lv[k, j] "") == cur) { c++; w[c] = j }
        rew = 0; for (j = 1; j <= c; j++) if (oc[k, w[j]] == "rework") rew++
        name = pname[k] " " nname[k] " " cur
        if (r >= 1 && r <= 3 && c >= UP) {
            ok = 1; tot = 0; cnt = 0
            for (j = c - UP + 1; j <= c; j++) {
                if (oc[k, w[j]] != "clean") ok = 0
                if (mins[k, w[j]] != "") { tot += mins[k, w[j]]; cnt++ }
            }
            if (ok) {
                print "up: " name " -> L" (r + 1) " — clean in the last " UP " runs (no fail, no redo, approval accepted)" \
                    (cnt ? "; ~" int(tot / cnt + 0.5) " min each" : "") (r == 3 ? "; it could become a script" : "")
                cand++
            }
        }
        if (r >= 1 && c >= MIN && rew * 100 >= DOWN * c) {
            print "down: " name " -> L" (r - 1) " — reworked in " rew " of " c " runs (" int(rew * 100 / c) "%)"
            cand++
        }
        if (kd[k] == "question" && r <= 2 && c >= UP) {
            same = 1
            for (j = c - UP + 2; j <= c; j++) if ((vl[k, w[j]] "") != (vl[k, w[c - UP + 1]] "")) same = 0
            if (same) {
                print "same: " name " — answered " vl[k, w[c]] " in the last " UP " runs: make it the default, or a rule"
                cand++
            }
        }
    }
    if (!cand) print "no candidates yet"
}
