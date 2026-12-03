"""Balance-failure classifier (best-response plan section 6; milestone BR4).

Pure and integer-only. Judged on VALIDATE statistics of the finalists against role-bot statistics measured
on the same validate seeds. All comparisons are integer and inclusive (cross-multiplied, no division).

Rows are dicts: id, finalist (genome id or "-"), condition, measured, threshold, triggered.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

RED_IDS = ("RED-1", "RED-2", "RED-3", "RED-4")
AMB_IDS = ("AMB-1", "AMB-2", "AMB-3", "AMB-4", "AMB-5")
INC_IDS = ("INC-1", "INC-2", "INC-3", "INC-4")

# Every threshold of section 6 in one place (percent = integer percent of the reference).
THRESH = {
    "low_loss_bp": 100,        # "low loss": loss <= 1%
    "surv_bp": 9800,           # survival >= 98%
    "red1_pct": 110,           # RED-1 median >= 110% of Political
    "red2_pct": 105,           # RED-2 median and P90 >= 105% of Political
    "red3_p90_pct": 115,       # RED-3 P90 >= 115% of Political P90
    "red3_mean_pct": 115,      # RED-3 mean >= 115% of Political mean
    "red4_divest_bp": 2000,    # RED-4 divest < 20%
    "amb1_pct": 103,           # AMB-1 median >= 103% of Political (survival >= 98%)
    "amb2_no_office_bp": 5000, # AMB-2 no office captured in >= 50% of runs
    "amb2_ap_median": 4,       # AMB-2 or median AP actions per run <= 4
    "amb3_drop_pct": 10,       # AMB-3 ablation drops the train median by >= 10%
    "amb4_pct": 105,           # AMB-4 beats Aggressive on median, P90, max by >= 5% each
    "amb4_divest_bp": 2000,    # AMB-4 divest >= 20%
    "amb5_gap_pct": 5,         # AMB-5 train vs validate median gap > 5%
}

# Documented role: the shipped value of AMB-1 is 103 (section 6). Section 6's calibration sentence says the
# r09 sentinel_f row must land on AMBER by AMB-1, but sentinel_f is only +1.5% above Political there, so it
# does not (see tests); AMB-1 needs <= 101 for that. Kept as written; the planner decides.


def loss_n(st):
    return st["indicted_n"] + st["bankrupt_n"]


def low_loss(st, t=THRESH):
    return loss_n(st) * 10000 <= t["low_loss_bp"] * st["n"]


def surv_ok(st, t=THRESH):
    return st["surv_n"] * 10000 >= t["surv_bp"] * st["n"]


def divest_lt(st, bp):
    return st["divest_bp"] < bp          # divest_bp = floor(10000*count/n), so this equals count*10000 < bp*n


def divest_ge(st, bp):
    return not divest_lt(st, bp)


def _row(rid, fid, cond, measured, threshold, triggered):
    return {"id": rid, "finalist": fid, "condition": cond, "measured": measured, "threshold": threshold,
            "triggered": bool(triggered)}


DEFAULT_ROLES = ("conservative", "political_v3", "aggressive_v5")     # role bots (C, P, A) the thresholds judge against
DEFAULT_ROLE_PRESETS = ("CONSERVATIVE", "POLITICAL_V3", "AGGRESSIVE_V5")


def parse_roles(text):
    """'CONSERVATIVE,POLITICAL_V3,AGGRESSIVE_V4' (three preset names: C, P, A) -> the three role bot names."""
    from bestresponse import genome as G
    names = [t.strip().upper() for t in text.split(",") if t.strip()]
    if len(names) != 3:
        raise ValueError("--roles needs exactly three preset names (C,P,A), got %r" % text)
    for n in names:
        if n not in G.PRESET_BOT:
            raise ValueError("unknown role preset %r (known: %s)" % (n, ", ".join(sorted(G.PRESET_BOT))))
    return tuple(G.PRESET_BOT[n] for n in names)


def _cmp_pct(x, pct, ref):
    """x >= pct% of ref, integer."""
    return 100 * x >= pct * ref


def red_rows(fid, v, refs, t=THRESH, roles=DEFAULT_ROLES):
    P, A, C = refs[roles[1]], refs[roles[2]], refs[roles[0]]
    ll, sv = low_loss(v, t), surv_ok(v, t)
    rows = []
    c1 = sv and _cmp_pct(v["median"], t["red1_pct"], P["median"])
    rows.append(_row("RED-1", fid, "survival >= 98%% and 100*median >= %d*P_med" % t["red1_pct"],
                     "surv_n=%d/%d median=%d P_med=%d" % (v["surv_n"], v["n"], v["median"], P["median"]),
                     "median >= %d%% of P_med" % t["red1_pct"], c1))
    c2 = (ll and _cmp_pct(v["median"], t["red2_pct"], P["median"]) and _cmp_pct(v["p90"], t["red2_pct"], P["p90"])
          and v["p10"] >= P["p10"])
    rows.append(_row("RED-2", fid, "low loss and median, P90 >= %d%% of P and P10 >= P_p10" % t["red2_pct"],
                     "loss_n=%d median=%d p90=%d p10=%d (P %d/%d/%d)" % (
                         loss_n(v), v["median"], v["p90"], v["p10"], P["median"], P["p90"], P["p10"]),
                     "all four hold", c2))
    c3 = ll and (v["p10"] >= P["median"] or _cmp_pct(v["p90"], t["red3_p90_pct"], P["p90"])
                 or _cmp_pct(v["mean"], t["red3_mean_pct"], P["mean"]))
    rows.append(_row("RED-3", fid, "low loss and (P10 >= P_med or P90 >= %d%% P_p90 or mean >= %d%% P_mean)" % (
        t["red3_p90_pct"], t["red3_mean_pct"]),
                     "loss_n=%d p10=%d p90=%d mean=%d (P med %d p90 %d mean %d)" % (
                         loss_n(v), v["p10"], v["p90"], v["mean"], P["median"], P["p90"], P["mean"]),
                     "any of the three", c3))
    c4 = (ll and divest_lt(v, t["red4_divest_bp"]) and v["p10"] >= C["p10"] and v["max"] >= A["max"]
          and v["median"] >= A["median"])
    rows.append(_row("RED-4", fid, "low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med",
                     "loss_n=%d divest_bp=%d p10=%d max=%d median=%d (C p10 %d; A max %d med %d)" % (
                         loss_n(v), v["divest_bp"], v["p10"], v["max"], v["median"], C["p10"], A["max"],
                         A["median"]),
                     "all five hold", c4))
    return rows


def amber_rows(fid, v, tr, refs, t=THRESH, roles=DEFAULT_ROLES):
    P, A = refs[roles[1]], refs[roles[2]]
    rows = []
    rows.append(_row("AMB-1", fid, "survival >= 98%% and 100*median >= %d*P_med" % t["amb1_pct"],
                     "surv_n=%d/%d median=%d P_med=%d" % (v["surv_n"], v["n"], v["median"], P["median"]),
                     "median >= %d%% of P_med" % t["amb1_pct"],
                     surv_ok(v, t) and _cmp_pct(v["median"], t["amb1_pct"], P["median"])))
    a4 = (divest_ge(v, t["amb4_divest_bp"])
          and loss_n(v) * A["n"] <= loss_n(A) * v["n"]
          and _cmp_pct(v["median"], t["amb4_pct"], A["median"]) and _cmp_pct(v["p90"], t["amb4_pct"], A["p90"])
          and _cmp_pct(v["max"], t["amb4_pct"], A["max"]))
    rows.append(_row("AMB-4", fid, "loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A",
                     "loss_n=%d divest_bp=%d median=%d p90=%d max=%d (A loss %d med %d p90 %d max %d)" % (
                         loss_n(v), v["divest_bp"], v["median"], v["p90"], v["max"], loss_n(A), A["median"],
                         A["p90"], A["max"]), "all four hold", a4))
    gap = abs(v["median"] - tr["median"])
    rows.append(_row("AMB-5", fid, "|train median - validate median| > %d%% of train median" % t["amb5_gap_pct"],
                     "train=%d validate=%d gap=%d" % (tr["median"], v["median"], gap),
                     "100*gap > %d*train" % t["amb5_gap_pct"], 100 * gap > t["amb5_gap_pct"] * max(1, tr["median"])))
    return rows


def amb2_row(fid, v, beh, t=THRESH):
    """The max_median winner captures no office in >= 50% of runs, or its median AP actions per run <= 4."""
    n = beh["n"]
    c = beh["no_office_n"] * 10000 >= t["amb2_no_office_bp"] * n or beh["ap_median"] <= t["amb2_ap_median"]
    return _row("AMB-2", fid, "max_median winner: no office in >= 50% of runs or median AP actions <= 4",
                "no_office_n=%d/%d ap_median=%d" % (beh["no_office_n"], n, beh["ap_median"]),
                "no_office >= 50%% or ap_median <= %d" % t["amb2_ap_median"], c)


def amb3_rows(ablation, t=THRESH):
    """ablation: list of dicts with genome_id, lever, base_median, abl_median (train set). Triggered when the
    drop is >= 10% of the base median."""
    rows = []
    for a in ablation:
        drop = a["base_median"] - a["abl_median"]
        rows.append(_row("AMB-3", a["genome_id"], "ablating '%s' drops the train median by >= %d%%" % (
            a["lever"], t["amb3_drop_pct"]),
                         "base=%d ablated=%d drop=%d" % (a["base_median"], a["abl_median"], drop),
                         "100*drop >= %d*base" % t["amb3_drop_pct"],
                         100 * drop >= t["amb3_drop_pct"] * max(1, a["base_median"])))
    return rows


def classify(finalists, refs, sanity, ablation=None, t=THRESH, roles=DEFAULT_ROLES):
    """finalists: list of dicts {id, winner_of: [objective...], train: stats, val: stats, behaviour: {...}}
    (only validated finalists). refs: validate stats of the role bots, keyed by bot name; `roles` names the
    (C, P, A) bots, default conservative / political_v2 / aggressive_v4.
    sanity: {winner_train_median, p_train_median, sentinel_f_train_median, presets_ok, refs_ok, validated}.
    Returns {"rows", "ids" (triggered), "verdict", "line"}. INCONCLUSIVE overrides everything else."""
    rows = []
    for f in finalists:
        rows += red_rows(f["id"], f["val"], refs, t, roles)
        rows += amber_rows(f["id"], f["val"], f["train"], refs, t, roles)
        if "max_median" in f.get("winner_of", ()) and f.get("behaviour"):
            rows.append(amb2_row(f["id"], f["val"], f["behaviour"], t))
    rows += amb3_rows(ablation or [], t)
    ref_need = max(sanity["p_train_median"], sanity["sentinel_f_train_median"])
    wm = sanity.get("winner_train_median")
    rows.append(_row("INC-1", "-", "train max_median winner >= max(P_med, sentinel_f_med) on the same seeds",
                     "winner=%s need=%d" % (wm, ref_need), "winner median >= %d" % ref_need,
                     wm is None or wm < ref_need))
    rows.append(_row("INC-2", "-", "every exact preset reproduces its scripted bot", "presets_ok=%s" % sanity["presets_ok"],
                     "all exact", not sanity["presets_ok"]))
    rows.append(_row("INC-3", "-", "at least one finalist was validated", "validated=%d" % len(finalists),
                     ">= 1", len(finalists) == 0))
    rows.append(_row("INC-4", "-", "role-bot validate stats match the br00 reference report (when comparable)",
                     "refs_ok=%s" % sanity["refs_ok"], "match", not sanity["refs_ok"]))
    ids = []
    for rid in RED_IDS + AMB_IDS + INC_IDS:
        if any(r["id"] == rid and r["triggered"] for r in rows):
            ids.append(rid)
    if any(i in INC_IDS for i in ids):
        verdict = "INCONCLUSIVE"
    elif any(i in RED_IDS for i in ids):
        verdict = "RED"
    elif any(i in AMB_IDS for i in ids):
        verdict = "AMBER"
    else:
        verdict = "GREEN"
    return {"rows": rows, "ids": ids, "verdict": verdict, "line": verdict_line(verdict, ids)}


def verdict_line(verdict, ids):
    return "BR01: %s (%s)" % (verdict, ", ".join(ids) if ids else "none")


def render_md(result):
    """Deterministic markdown table of the classification rows."""
    L = ["| id | finalist | condition | measured | threshold | result |", "|---|---|---|---|---|---|"]
    for r in result["rows"]:
        L.append("| %s | %s | %s | %s | %s | %s |" % (r["id"], r["finalist"], r["condition"], r["measured"],
                                                      r["threshold"], "TRIGGERED" if r["triggered"] else "no"))
    return "\n".join(L)


def render_json(result):
    return json.dumps(result, sort_keys=True, indent=1) + "\n"
