"""Monte Carlo statistics, verdicts and report rendering (plan D9, section 5). Integers only.

All statistics are integers: mean = tdiv(sum, n); nearest-rank percentiles on the sorted scores;
rates in bp (truncated). Percentages are shown with two decimals using integer arithmetic only.
A tie for first counts as first for every tied bot (A16), also for the sub-criteria that say
"highest" or "lowest" (a bot equal to the best counts as having it).
"""
import json

from arith import tdiv

BOT_ORDER = ("conservative", "political", "aggressive",
             "sentinel_a", "sentinel_b", "sentinel_c", "sentinel_d")
# Diagnostic bots (X3): selectable by explicit name only; never part of `--bots all` or the verdicts.
DIAG_BOTS = ("sentinel_e", "sentinel_f", "political_noaudit", "aggressive_lean", "political_v2", "political_v3", "aggressive_v2", "aggressive_v3", "aggressive_v4", "aggressive_v5")
DISPLAY_ORDER = BOT_ORDER + DIAG_BOTS
# `--bots full`: the original seven + sentinel_e + sentinel_f + political_v2, political_v3, aggressive_v2 + aggressive_v3 + aggressive_v4 + aggressive_v5 (15 bots, PO decisions 14-15).
FULL_ORDER = BOT_ORDER + ("sentinel_e", "sentinel_f", "political_v2", "political_v3", "aggressive_v2", "aggressive_v3", "aggressive_v4", "aggressive_v5")
MAIN = ("conservative", "political", "aggressive")   # original trio: library fallback (also for stored reports without a "main" field)
DEFAULT_MAIN = ("conservative", "political_v3", "aggressive_v5")   # CLI default main bots (PO decision 17; was political_v2/aggressive_v4 under PO decision 12)
SENTINELS = ("sentinel_a", "sentinel_b", "sentinel_c", "sentinel_d", "sentinel_e", "sentinel_f")
FIRST_METRICS = ("mean", "median", "p10", "p90", "max", "surv_bp")   # PO decision 11: max added (6 metrics)
# Spec 8.2 targets, bp, at Q4, Q8, Q12 (v2 defaults: lambda = 0.25, b = 20%). Used when no cfg is given;
# the report recomputes them from the CURRENT lambda_bp and base_share[0] (m6_targets below).
M6_TARGETS = ((4, 3270), (8, 3870), (12, 4100))
M6_TOL_BP = 100
M6_QUARTERS = (4, 8, 12)
M6_FIXED = 10 ** 12             # fixed-point scale for the integer-only recurrence
M6_W_PRED_NUM = 13500           # spec 8.2 Predatory weight 1.35 (spec constant; not a tuning knob)
M6_BASIS = ("spec 8.2 recurrence s' = (1 - lambda) x 1.35 s / (1 + 0.35 s) + lambda x b, evaluated in integer "
            "fixed point (scale 10^12, floor division), s0 = b = base_share[0], then rounded half up to the "
            "spec table's 0.1 pp precision (10 bp)")


def m6_targets(lambda_bp, base_share0):
    """Spec 8.2 targets (bp) at Q4, Q8, Q12 for the CURRENT lambda_bp and base_share[0], integers only.
    Iterates the real-valued recurrence in 10^12 fixed point, then rounds to the nearest 10 bp (the spec
    table is quoted to 0.1 pp). At lambda_bp 2500, base_share[0] 2000 this gives 3270 / 3870 / 4100."""
    lam, b, big = lambda_bp, base_share0, M6_FIXED
    x = b * big // 10000
    out = []
    for q in range(1, max(M6_QUARTERS) + 1):
        x = ((10000 - lam) * M6_W_PRED_NUM * x * big) // (10000 * (big * 10000 + 3500 * x)) \
            + lam * b * big // 10 ** 8
        if q in M6_QUARTERS:
            bp = (x * 10000 + big // 2) // big
            out.append((q, ((bp + 5) // 10) * 10))
    return tuple(out)


def cfg_m6_targets(cfg_dump):
    d = {k: v for k, v in cfg_dump}
    return m6_targets(d["lambda_bp"], d["base_share"][0])
# run record: (seed, score, status, divest, margin, heat, quarters)
R_SEED, R_SCORE, R_STATUS, R_DIVEST, R_MARGIN, R_HEAT, R_Q = range(7)


# ------------------------------------------------------------------ number formatting

def fmt_pct(bp_value):
    """bp -> 'D.DD%' with integer arithmetic only (sign handled, no rounding: bp is exact)."""
    sign = "-" if bp_value < 0 else ""
    whole, frac = divmod(abs(bp_value), 100)
    return "%s%d.%02d%%" % (sign, whole, frac)


def rate_bp(count, n):
    return tdiv(count * 10000, n)


def fmt_pp(bp_value):
    """Signed delta in percentage points, e.g. +0.25 pp."""
    sign = "-" if bp_value < 0 else "+"
    whole, frac = divmod(abs(bp_value), 100)
    return "%s%d.%02d pp" % (sign, whole, frac)


# ------------------------------------------------------------------ statistics (D9)

def nearest_rank(sorted_scores, pct):
    """Nearest-rank percentile: s[ceil(pct*n/100) - 1] with integer ceiling."""
    n = len(sorted_scores)
    k = -((-pct * n) // 100)  # ceil(pct * n / 100), integer only
    return sorted_scores[max(1, k) - 1]


def lower_median(sorted_scores):
    return sorted_scores[(len(sorted_scores) - 1) // 2]


def score_stats(scores):
    s = sorted(scores)
    n = len(s)
    assert n > 0
    return {"n": n, "mean": tdiv(sum(s), n), "median": lower_median(s), "p10": nearest_rank(s, 10),
            "p90": nearest_rank(s, 90), "max": s[-1]}


def bottom_decile_mean(scores):
    """Mean of the lowest ceil(n/10) scores (PO decision 16), integer tdiv (floor toward zero)."""
    s = sorted(scores)
    n = len(s)
    assert n > 0
    k = -((-n) // 10)  # ceil(n / 10), integer only
    return tdiv(sum(s[:k]), k)


def bot_stats(records):
    """Per-bot statistics from a list of run records."""
    n = len(records)
    st = score_stats([r[R_SCORE] for r in records])
    st["bottom_decile_mean"] = bottom_decile_mean([r[R_SCORE] for r in records])
    indicted = sum(1 for r in records if r[R_STATUS] == "indicted")
    bankrupt = sum(1 for r in records if r[R_STATUS] == "bankrupt")
    surv = [r[R_SCORE] for r in records if r[R_STATUS] == "survived"]
    neg = sum(1 for x in surv if x < 0)
    divest = sum(1 for r in records if r[R_DIVEST])
    margin = sum(1 for r in records if r[R_MARGIN])
    ss = score_stats(surv) if surv else None
    st.update({
        "surv_n": len(surv), "indicted_n": indicted, "bankrupt_n": bankrupt,
        "divest_n": divest, "margin_n": margin,
        "surv_neg_n": neg, "surv_neg_bp": rate_bp(neg, len(surv)) if surv else 0,
        "surv_median": ss["median"] if ss else None, "surv_p90": ss["p90"] if ss else None,
        "surv_bp": rate_bp(n - indicted - bankrupt, n),
        "indicted_bp": rate_bp(indicted, n),
        "bankrupt_bp": rate_bp(bankrupt, n),
        "divest_bp": rate_bp(sum(1 for r in records if r[R_DIVEST]), n),
        "margin_bp": rate_bp(sum(1 for r in records if r[R_MARGIN]), n),
    })
    return st


def top_score_share(scores_by_bot, bots=MAIN):
    """Paired top-score share in bp per bot. scores_by_bot[bot] is the seed-ordered score list.
    Per seed, every bot tied for the highest score among `bots` counts (A16)."""
    n = len(scores_by_bot[bots[0]])
    for b in bots:
        assert len(scores_by_bot[b]) == n, "unpaired score lists"
    wins = {b: 0 for b in bots}
    for k in range(n):
        best = max(scores_by_bot[b][k] for b in bots)
        for b in bots:
            if scores_by_bot[b][k] == best:
                wins[b] += 1
    return {b: rate_bp(wins[b], n) for b in bots}


def first_on(stats, bots=MAIN, metrics=FIRST_METRICS):
    """For each bot, the list of metrics on which it is first (ties count for every tied bot)."""
    out = {b: [] for b in bots}
    for m in metrics:
        best = max(stats[b][m] for b in bots)
        for b in bots:
            if stats[b][m] == best:
                out[b].append(m)
    return out


# ------------------------------------------------------------------ calibration (M6)

def calibration_summary(paths, n_runs_lost_control=0):
    """paths: list (one per seed) of share lists (bp) for Q1..Q12 (may be shorter on early loss).
    Returns {'mean': [12 averages], 'min': [...], 'max': [...], 'count': [...]} over the seeds that
    reached each quarter, plus whether every quarter is seed-independent (min == max)."""
    mean, lo, hi, cnt = [], [], [], []
    for q in range(12):
        vals = [p[q] for p in paths if len(p) > q]
        cnt.append(len(vals))
        if vals:
            mean.append(tdiv(sum(vals), len(vals)))
            lo.append(min(vals))
            hi.append(max(vals))
        else:
            mean.append(0)
            lo.append(0)
            hi.append(0)
    indep = all(lo[q] == hi[q] for q in range(12) if cnt[q])
    return {"mean": mean, "min": lo, "max": hi, "count": cnt, "seed_independent": indep}


# ------------------------------------------------------------------ verdicts

def _row(vid, check, measured, threshold, ok):
    return {"id": vid, "check": check, "measured": measured, "threshold": threshold,
            "result": "PASS" if ok else "FAIL"}


def _cnt(s, key, bp_key):
    """Count for a rate (count*10000 vs bound*n checks); falls back to bp*n/10000 for hand-built stats."""
    return s[key] if key in s else tdiv(s[bp_key] * s["n"], 10000)


def _in(s, key, bp_key, lo_bp, hi_bp):
    """lo <= rate <= hi decided on counts: count*10000 vs bound*n (no truncated percentages)."""
    c = _cnt(s, key, bp_key) * 10000
    return lo_bp * s["n"] <= c <= hi_bp * s["n"]


def build_verdicts(stats, top, calib, targets=M6_TARGETS, calib_info=None, main=MAIN):
    """Mechanical M1..M6 verdict rows. stats: bot -> bot_stats dict (the three main bots and every
    sentinel present); top: bot -> top-score share bp (main 3); main: the three main bots by role
    (safe, political, aggressive); calib: calibration_summary dict or None."""
    main = tuple(main)
    c, p, a = (stats[b] for b in main)
    rows = []

    # M1
    rows.append(_row("M1", "Conservative survival", fmt_pct(c["surv_bp"]), ">= 98.00%",
                     _cnt(c, "surv_n", "surv_bp") * 10000 >= 9800 * c["n"]))
    rows.append(_row("M1", "Conservative-role P90 lowest of 3 (ties count; M1 rewritten by PO decision after the diagnosis)",
                     "C=%d P=%d A=%d" % (c["p90"], p["p90"], a["p90"]),
                     "C <= P and C <= A", c["p90"] <= p["p90"] and c["p90"] <= a["p90"]))
    rows.append(_row("M1", "Conservative-role max lowest of 3 (ties count; M1 rewritten by PO decision)",
                     "C=%d P=%d A=%d" % (c["max"], p["max"], a["max"]),
                     "C <= P and C <= A", c["max"] <= p["max"] and c["max"] <= a["max"]))
    rows.append(_row("M1", "Conservative-role median between 50% and 80% of political-role median (PO decision 7)",
                     "C=%d P=%d (100xC=%d, 50xP=%d, 80xP=%d)" % (c["median"], p["median"], 100 * c["median"],
                                                                 50 * p["median"], 80 * p["median"]),
                     "50*P <= 100*C <= 80*P (inclusive)", 50 * p["median"] <= 100 * c["median"] <= 80 * p["median"]))
    # M2
    rows.append(_row("M2", "Political median highest of 3 (ties count)",
                     "C=%d P=%d A=%d" % (c["median"], p["median"], a["median"]),
                     "P >= C and P >= A", p["median"] >= c["median"] and p["median"] >= a["median"]))
    rows.append(_row("M2", "Political survival", fmt_pct(p["surv_bp"]), ">= 90.00%",
                     _cnt(p, "surv_n", "surv_bp") * 10000 >= 9000 * p["n"]))
    rows.append(_row("M2", "Political P10 vs Conservative P10", "P=%d C=%d" % (p["p10"], c["p10"]),
                     "P >= C", p["p10"] >= c["p10"]))
    # M3
    rows.append(_row("M3", "Aggressive P90 > Conservative P90 (PO decision 11)",
                     "A=%d C=%d" % (a["p90"], c["p90"]),
                     "A > C (strict)", a["p90"] > c["p90"]))
    rows.append(_row("M3", "Aggressive max highest of 3 (ties count)",
                     "C=%d P=%d A=%d" % (c["max"], p["max"], a["max"]),
                     "A >= C and A >= P", a["max"] >= c["max"] and a["max"] >= p["max"]))
    a_loss = a["indicted_n"] + a["bankrupt_n"] if "indicted_n" in a else \
        tdiv((a["indicted_bp"] + a["bankrupt_bp"]) * a["n"], 10000)
    a_loss_bp = tdiv(a_loss * 10000, a["n"]) if a["n"] else 0
    rows.append(_row("M3", "Aggressive-role loss rate (indicted + bankrupt) <= 20% AND Aggressive-role mean of the bottom decile "
                           "< Conservative-role mean of the bottom decile (PO decision 16)",
                     "loss %s; bottom-decile mean A=%d C=%d" % (fmt_pct(a_loss_bp), a["bottom_decile_mean"],
                                                                c["bottom_decile_mean"]),
                     "loss <= 20.00% and A bottom-decile mean < C bottom-decile mean",
                     a_loss * 10000 <= 2000 * a["n"] and a["bottom_decile_mean"] < c["bottom_decile_mean"]))
    rows.append(_row("INFO", "Aggressive P10 vs Conservative P10 (informational, not a verdict row; superseded M3 clause)",
                     "A P10=%d C P10=%d" % (a["p10"], c["p10"]), "informational", True))
    rows[-1]["result"] = "INFO"
    fz = stats.get("aggressive")
    if fz is None:
        rows.append(_row("M3", "Frozen aggressive bot loss rate (indicted + bankrupt)",
                         "n/a (frozen aggressive not in run)", ">= 10.00%", False))
    else:
        fz_loss = fz["indicted_n"] + fz["bankrupt_n"] if "indicted_n" in fz else \
            tdiv((fz["indicted_bp"] + fz["bankrupt_bp"]) * fz["n"], 10000)
        fz_bp = tdiv(fz_loss * 10000, fz["n"]) if fz["n"] else 0
        rows.append(_row("M3", "Frozen aggressive bot loss rate (indicted + bankrupt)", fmt_pct(fz_bp), ">= 10.00%",
                         fz_loss * 10000 >= 1000 * fz["n"]))
    rows.append(_row("M3", "Aggressive runs with >= 1 divestiture", fmt_pct(a["divest_bp"]),
                     ">= 20.00% (no upper bound; PO decision 11)", _in(a, "divest_n", "divest_bp", 2000, 10000)))
    rows.append(_row("M3", "Aggressive runs with >= 1 margin-call sale", fmt_pct(a["margin_bp"]),
                     ">= 5.00% (PO decision 11)", _in(a, "margin_n", "margin_bp", 500, 10000)))
    rows.append(_row("M3", "Aggressive bankrupt rate", fmt_pct(a["bankrupt_bp"]), "<= 10.00%",
                     _in(a, "bankrupt_n", "bankrupt_bp", 0, 1000)))
    # M4
    fo = first_on(stats, main)
    nm = len(FIRST_METRICS)
    all_first = [b for b in main if len(fo[b]) == nm]
    # M4 compares the three main bots only; sentinels are excluded (spec 9.4 wording is ambiguous).
    rows.append(_row("M4", "No main bot first on all of mean/median/P10/P90/max/survival (ties count; "
                           "three main bots only, sentinels excluded: spec 9.4 wording ambiguous; PO decision 11)",
                     "; ".join("%s=%d" % (b, len(fo[b])) for b in main) + " of %d" % nm,
                     "no bot with %d of %d" % (nm, nm), not all_first))
    rows.append(_row("M4", "Political and Aggressive roles each first on >= 1 of the %d metrics (ties count; "
                           "Conservative role exempt; PO decision 11)" % nm,
                     "; ".join("%s=%s" % (b, ",".join(fo[b]) or "none") for b in main),
                     "political and aggressive roles >= 1", all(len(fo[b]) >= 1 for b in (main[1], main[2]))))
    for b in (main[1], main[2]):
        rows.append(_row("M4", "%s top score on >= 5%% of seeds (paired, ties count; PO decision 10; Conservative role exempt)" % b,
                         fmt_pct(top[b]), ">= 5.00%", top[b] >= 500))
    # M5
    for b in [x for x in SENTINELS if x in stats]:
        rows.append(_row("M5", "%s median <= 1.10 x political-role (%s) median" % (b, main[1]),
                         "%d vs %d (100x%d=%d, 110x%d=%d)" % (stats[b]["median"], p["median"],
                                                              stats[b]["median"], 100 * stats[b]["median"],
                                                              p["median"], 110 * p["median"]),
                         "100*sentinel <= 110*political", 100 * stats[b]["median"] <= 110 * p["median"]))
    # M6
    for q, target in targets:
        if calib is None:
            rows.append(_row("M6", "C1 share at Q%d (always Predatory)" % q, "not run", "abs(delta) <= 1.00 pp", False))
            continue
        got = calib["mean"][q - 1]
        d = got - target
        rows.append(_row("M6", "C1 share at Q%d (always Predatory) vs spec 8.2 %s" % (q, fmt_pct(target)),
                         "%s (delta %s)" % (fmt_pct(got), fmt_pp(d)), "abs(delta) <= 1.00 pp",
                         abs(d) <= M6_TOL_BP))
    if calib is not None:
        lost = (calib_info or {}).get("lost_control_runs", 0)
        indep = calib.get("seed_independent", True)
        rows.append(_row("M6", "Calibration integrity (deterministic: indicates a bug if violated)",
                         "seed-independent=%s; lost-control runs=%d" % ("yes" if indep else "NO", lost),
                         "seed-independent and 0 lost-control runs", indep and lost == 0))
    return rows


# ------------------------------------------------------------------ rendering

def _config_lines(cfg_dump):
    return ", ".join("%s=%s" % (k, ",".join(str(x) for x in v) if isinstance(v, list) else v)
                     for k, v in cfg_dump)


def build_report(data):
    """data: dict with seeds (str), bots (list), cfg (list of [name, value]), overrides (list of
    [name, value-string] differing from defaults), hashes (bot -> [seed, hash]), runs (bot -> records),
    calib (calibration dict or None), calib_info (dict). Returns the report dict (JSON-able)."""
    bots = [b for b in DISPLAY_ORDER if b in data["runs"]]
    stats = {b: bot_stats(data["runs"][b]) for b in bots}
    top = None
    verdicts = None
    targets_used = cfg_m6_targets(data["cfg"])
    main = tuple(data.get("main", MAIN))
    if all(b in stats for b in main) and all(b in stats for b in SENTINELS[:4]):
        top = top_score_share({b: [r[R_SCORE] for r in data["runs"][b]] for b in main}, main)
        verdicts = build_verdicts(stats, top, data["calib"], targets_used, data["calib_info"], main)
    return {"provenance": {"seeds": data["seeds"], "bots": bots, "config": [list(x) for x in data["cfg"]],
                           "knob_overrides_differing_from_default": data["overrides"],
                           "state_hash_first_seed": data["hashes"], "main_bots": list(main),
                           "nonlist_knobs": list(data.get("nonlist", []))},
            "m6_targets_bp": [list(x) for x in targets_used], "m6_targets_basis": M6_BASIS,
            "stats": stats, "top_score_share_bp": top, "verdicts": verdicts,
            "calibration": data["calib"], "calibration_info": data["calib_info"]}


def render_json(rep):
    return json.dumps(rep, sort_keys=True, indent=1) + "\n"


def render_md(rep):
    pv = rep["provenance"]
    L = ["# Plutocracy MVE Monte Carlo report", ""]
    if pv.get("nonlist_knobs"):
        L += ["**NON-LIST KNOB: this run changes fields outside the spec 9.4 tuning list (--allow-nonlist): %s**"
              % ", ".join(pv["nonlist_knobs"]), ""]
    L += ["## Provenance", ""]
    L.append("- seeds: %s" % pv["seeds"])
    L.append("- bots: %s" % ", ".join(pv["bots"]))
    L.append("- main bots (roles safe, political, aggressive): %s" % ", ".join(pv.get("main_bots", MAIN)))
    ov = pv["knob_overrides_differing_from_default"]
    L.append("- knob overrides differing from defaults: %s" % (", ".join("%s=%s" % (k, v) for k, v in ov) or "none"))
    L.append("- config: %s" % _config_lines(pv["config"]))
    L.append("- state_hash of the final state of the first seed (paired seeds, D10):")
    for b in pv["bots"]:
        seed, h = pv["state_hash_first_seed"][b]
        L.append("  - %s seed %d: %s" % (b, seed, h))
    L += ["", "## Per-bot statistics (scores and money in $k; scores are integers; lost runs score min(0, score at loss) and are included)", ""]
    L.append("| bot | n | mean | median | P10 | bottom-decile mean | P90 | max | survival | indicted | bankrupt | >=1 divest | "
             ">=1 margin sale | top-score share (paired, main 3) |")
    L.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
    for b in pv["bots"]:
        s = rep["stats"][b]
        t = fmt_pct(rep["top_score_share_bp"][b]) if rep["top_score_share_bp"] and b in rep["top_score_share_bp"] else "-"
        L.append("| %s | %d | %d | %d | %d | %d | %d | %d | %s | %s | %s | %s | %s | %s |" % (
            b, s["n"], s["mean"], s["median"], s["p10"], s["bottom_decile_mean"], s["p90"], s["max"], fmt_pct(s["surv_bp"]),
            fmt_pct(s["indicted_bp"]), fmt_pct(s["bankrupt_bp"]), fmt_pct(s["divest_bp"]),
            fmt_pct(s["margin_bp"]), t))
    L += ["", "Top-score share: per seed, the main bot(s) with the highest score; a tie counts for every "
          "tied bot (A16), so shares can sum to more than 100%.", ""]
    L += ["## Survivor-only statistics (runs that neither indicted nor went bankrupt; same D9 definitions)", "",
          "| bot | survivors | survivors with score < 0 | % of survivors | survivor median | survivor P90 |",
          "|---|---|---|---|---|---|"]
    for b in pv["bots"]:
        s = rep["stats"][b]
        if s["surv_n"]:
            L.append("| %s | %d | %d | %s | %d | %d |" % (b, s["surv_n"], s["surv_neg_n"], fmt_pct(s["surv_neg_bp"]),
                                                       s["surv_median"], s["surv_p90"]))
        else:
            L.append("| %s | 0 | 0 | - | - | - |" % b)
    L += ["", "Note: lost runs (indicted or bankrupt) score min(0, S), where S is the normal score formula on the "
          "state at the moment of loss (product-owner decision replacing spec 6.11's 'lost run = 0'), so a loss "
          "never outscores the same position kept alive. The survivor-only columns show survivors separately.", ""]
    cal = rep["calibration"]
    L += ["## M6 calibration (C1 always Predatory, events and AI reactions off)", ""]
    if cal is None:
        L.append("not run")
    else:
        info = rep["calibration_info"]
        L.append("| quarter | C1 share mean | min | max | seeds |")
        L.append("|---|---|---|---|---|")
        for q in range(12):
            L.append("| Q%d | %s | %s | %s | %d |" % (q + 1, fmt_pct(cal["mean"][q]), fmt_pct(cal["min"][q]),
                                                      fmt_pct(cal["max"][q]), cal["count"][q]))
        L += ["", "Seed-independent (min == max at every quarter): %s" % ("yes" if cal["seed_independent"] else "NO"),
              "Runs that lost C1 control (divestiture or margin sale) before the end: %d of %d" % (
                  info["lost_control_runs"], info["runs"]),
              "Runs that ended early (indicted or bankrupt): %d of %d" % (info["early_end_runs"], info["runs"]), ""]
        L.append("M6 targets used: lambda_bp=%d, base_share[0]=%d; %s." % (
            dict((k, v) for k, v in pv["config"])["lambda_bp"], dict((k, v) for k, v in pv["config"])["base_share"][0],
            rep["m6_targets_basis"]))
        L.append("")
        L.append("| quarter | spec 8.2 target | measured | delta |")
        L.append("|---|---|---|---|")
        for q, tg in rep["m6_targets_bp"]:
            L.append("| Q%d | %s | %s | %s |" % (q, fmt_pct(tg), fmt_pct(cal["mean"][q - 1]),
                                                 fmt_pp(cal["mean"][q - 1] - tg)))
    L += ["", "## Verdicts (mechanical; ties count as first/highest/lowest per A16)", ""]
    if rep["verdicts"] is None:
        L.append("not computed: needs the three main bots and sentinel_a..d")
    else:
        L.append("| id | check | measured | threshold | result |")
        L.append("|---|---|---|---|---|")
        for v in rep["verdicts"]:
            L.append("| %s | %s | %s | %s | %s |" % (v["id"], v["check"], v["measured"], v["threshold"],
                                                     v["result"]))
        L += ["", "Summary:"]
        for m in ("M1", "M2", "M3", "M4", "M5", "M6"):
            rs = [v["result"] for v in rep["verdicts"] if v["id"] == m]
            L.append("- %s: %s (%d of %d sub-criteria pass)" % (
                m, "PASS" if all(r == "PASS" for r in rs) else "FAIL", rs.count("PASS"), len(rs)))
    return "\n".join(L) + "\n"
