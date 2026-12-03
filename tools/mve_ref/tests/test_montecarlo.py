"""Monte Carlo harness tests (plan M5): statistics, A16 ties, verdict rules, determinism, knobs."""
import os
import subprocess
import sys

import pytest

import montecarlo
from config import SPEC_V2
import report as R

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MC = os.path.join(ROOT, "montecarlo.py")


# ---------------------------------------------------------------- statistics

def test_stats_n10():
    s = R.score_stats([50, 10, 90, 30, 70, 20, 80, 40, 60, 100])   # sorted 10..100
    assert s == {"n": 10, "mean": 55, "median": 50, "p10": 10, "p90": 90, "max": 100}


def test_stats_n1_and_n2():
    assert R.score_stats([7]) == {"n": 1, "mean": 7, "median": 7, "p10": 7, "p90": 7, "max": 7}
    s = R.score_stats([4, 9])
    assert (s["median"], s["p10"], s["p90"], s["mean"]) == (4, 4, 9, 6)   # lower median


def test_stats_n1000_hand_computed():
    scores = list(range(1000, 0, -1))        # 1..1000 shuffled order irrelevant
    s = R.score_stats(scores)
    assert s["n"] == 1000
    assert s["mean"] == 500            # 500500 // 1000, truncated
    assert s["median"] == 500          # s[499]
    assert s["p10"] == 100             # s[ceil(10000/100)-1] = s[99]
    assert s["p90"] == 900             # s[899]
    assert s["max"] == 1000


def test_mean_truncates_toward_zero():
    assert R.score_stats([-1, -2])["mean"] == -1     # tdiv(-3, 2)
    assert R.score_stats([1, 2])["mean"] == 1


def test_nearest_rank_non_multiple():
    s = list(range(1, 8))                  # n = 7: P10 -> ceil(0.7) = 1 -> s[0]; P90 -> ceil(6.3) = 7 -> s[6]
    assert R.nearest_rank(s, 10) == 1
    assert R.nearest_rank(s, 90) == 7
    s = list(range(1, 12))                 # n = 11: ceil(1.1) = 2 -> 2 ; ceil(9.9) = 10 -> 10
    assert R.nearest_rank(s, 10) == 2
    assert R.nearest_rank(s, 90) == 10


def test_bot_stats_rates_and_negative_scores():
    recs = []
    for i in range(10):
        st = "indicted" if i == 0 else "bankrupt" if i == 1 else "survived"
        recs.append((i + 1, 0 if i < 2 else 100 * i, st, 1 if i < 3 else 0, 1 if i == 9 else 0, 10, 12))
    b = R.bot_stats(recs)
    assert (b["indicted_bp"], b["bankrupt_bp"], b["surv_bp"]) == (1000, 1000, 8000)
    assert (b["divest_bp"], b["margin_bp"]) == (3000, 1000)
    assert b["p10"] == 0 and b["max"] == 900


# ---------------------------------------------------------------- A16 ties

def test_top_score_share_ties_count_for_all_tied():
    sc = {"conservative": [10, 5, 7, 1], "political": [10, 6, 7, 2], "aggressive": [3, 6, 7, 9]}
    t = R.top_score_share(sc)
    # seed0: C,P tie; seed1: P,A tie; seed2: all three; seed3: A
    assert t == {"conservative": 5000, "political": 7500, "aggressive": 7500}


def test_first_on_ties_count():
    def st(**kw):
        d = {m: 0 for m in R.FIRST_METRICS}
        d.update(kw)
        return d
    stats = {"conservative": st(mean=5, median=9, surv_bp=100), "political": st(mean=5, median=8, surv_bp=100),
             "aggressive": st(mean=1, p90=3, surv_bp=90, p10=0)}
    fo = R.first_on(stats)
    assert R.FIRST_METRICS == ("mean", "median", "p10", "p90", "max", "surv_bp")
    assert fo["conservative"] == ["mean", "median", "p10", "max", "surv_bp"]
    assert fo["political"] == ["mean", "p10", "max", "surv_bp"]
    assert fo["aggressive"] == ["p10", "p90", "max"]


# ---------------------------------------------------------------- percentage formatting

def test_fmt_pct_integer_only():
    assert R.fmt_pct(0) == "0.00%"
    assert R.fmt_pct(5) == "0.05%"
    assert R.fmt_pct(3270) == "32.70%"
    assert R.fmt_pct(10000) == "100.00%"
    assert R.fmt_pct(-250) == "-2.50%"
    assert R.fmt_pp(8) == "+0.08 pp" and R.fmt_pp(-120) == "-1.20 pp" and R.fmt_pp(0) == "+0.00 pp"
    assert R.rate_bp(1, 3) == 3333 and R.rate_bp(2, 3) == 6666


# ---------------------------------------------------------------- verdict rules

def _s(mean=60000, median=60000, p10=50000, p90=70000, mx=80000, surv=10000, ind=0, bk=0, dv=0, mg=0, bd=None):
    # n = 10000 so that every bp value is an exact count (rates are decided on counts)
    # bd = bottom-decile mean (PO decision 16); defaults to p10 - 1000 (always <= p10, as in real data)
    return {"bottom_decile_mean": p10 - 1000 if bd is None else bd, "n": 10000, "mean": mean, "median": median, "p10": p10, "p90": p90, "max": mx, "surv_bp": surv,
            "indicted_bp": ind, "bankrupt_bp": bk, "divest_bp": dv, "margin_bp": mg}


def sync_counts(stats):
    """Recompute the count fields from the bp fields after a test mutated them (n = 10000)."""
    for s in stats.values():
        s.update(surv_n=s["surv_bp"], indicted_n=s["indicted_bp"], bankrupt_n=s["bankrupt_bp"],
                 divest_n=s["divest_bp"], margin_n=s["margin_bp"])


def good_world():
    """A synthetic world that passes M1..M5 (M6 supplied separately)."""
    stats = {
        "conservative": _s(mean=55000, median=56000, p10=45000, p90=58000, mx=60000, surv=9900),
        "political": _s(mean=70000, median=80000, p10=50000, p90=95000, mx=110000, surv=9500),
        "aggressive": _s(mean=65000, median=40000, p10=0, p90=150000, mx=400000, surv=7500, ind=1000, bk=500,
                         dv=3000, mg=2500),
    }
    for b in R.SENTINELS[:4]:          # sentinel_e is added by the tests that need it
        stats[b] = _s(median=50000)
    top = {"conservative": 0, "political": 4000, "aggressive": 3500}   # Conservative role exempt from M4(iii)
    return stats, top


CAL_OK = {"mean": [0] * 3 + [3270] + [0] * 3 + [3870] + [0] * 3 + [4100]}


def verdict(stats, top, calib=CAL_OK):
    sync_counts(stats)
    rows = R.build_verdicts(stats, top, calib)
    out = {}
    for r in rows:
        out.setdefault(r["id"], []).append(r["result"])
    return out, rows


def test_good_world_passes_everything():
    stats, top = good_world()
    out, rows = verdict(stats, top)
    assert all(r == "PASS" for k, rs in out.items() if k != "INFO" for r in rs), [r for r in rows if r["result"] == "FAIL"]
    assert out["INFO"] == ["INFO"]                 # informational row, never PASS/FAIL, outside the M1..M6 totals
    assert set(out) == {"M1", "M2", "M3", "M4", "M5", "M6", "INFO"}


@pytest.mark.parametrize("mutate,mid", [
    (lambda s, t: s["conservative"].update(surv_bp=9799), "M1"),
    (lambda s, t: s["conservative"].update(median=39999), "M1"),                     # < 50% of 80000
    (lambda s, t: s["conservative"].update(median=64001), "M1"),                     # > 80% of 80000
    (lambda s, t: s["conservative"].update(p90=95001), "M1"),                        # not lowest P90
    (lambda s, t: s["conservative"].update(max=110001), "M1"),                       # not lowest max
    (lambda s, t: s["political"].update(median=55999), "M2"),                        # conservative higher
    (lambda s, t: s["political"].update(surv_bp=8999), "M2"),
    (lambda s, t: s["political"].update(p10=44999), "M2"),
    (lambda s, t: s["aggressive"].update(p90=58000), "M3"),                          # A P90 == C P90: strict > fails
    (lambda s, t: s["aggressive"].update(max=100000), "M3"),
    (lambda s, t: s["aggressive"].update(indicted_bp=1501), "M3"),                   # loss 20.01% > 20%
    (lambda s, t: s["aggressive"].update(bottom_decile_mean=44000), "M3"),           # bottom-decile mean not below Conservative's
    (lambda s, t: s["aggressive"].update(indicted_bp=0, bankrupt_bp=999), "M3"),     # frozen aggressive loss < 10%
    (lambda s, t: s["aggressive"].update(divest_bp=1999), "M3"),
    (lambda s, t: s["aggressive"].update(margin_bp=499), "M3"),
    (lambda s, t: s["aggressive"].update(bankrupt_bp=1001), "M3"),
    (lambda s, t: t.update(aggressive=499), "M4"),
    (lambda s, t: t.update(political=0), "M4"),
    (lambda s, t: s["sentinel_c"].update(median=88001), "M5"),
])
def test_each_rule_can_fail(mutate, mid):
    stats, top = good_world()
    mutate(stats, top)
    out, _ = verdict(stats, top)
    assert "FAIL" in out[mid]

def test_rule_boundaries_pass():
    stats, top = good_world()
    stats["conservative"].update(surv_bp=9800, median=64000, p90=95000, max=110000)   # 100*64000 == 80*80000; P90/max ties
    stats["political"].update(surv_bp=9000, p10=45000)
    stats["aggressive"].update(indicted_bp=1000, divest_bp=2000, margin_bp=500, bankrupt_bp=1000)   # loss exactly 20%; divest 20.00%, margin 5.00%
    stats["sentinel_a"].update(median=88000)          # 100*88000 == 110*80000
    top.update(political=500, aggressive=500)          # exactly 5.00% passes, inclusive
    out, rows = verdict(stats, top)
    assert all(r == "PASS" for r in out["M1"] + out["M3"] + out["M5"]), rows
    assert out["M2"].count("FAIL") == 0


def test_m3_new_thresholds_boundaries():
    def m3(**kw):
        stats, top = good_world()
        stats["aggressive"].update(**kw)
        _, rows = verdict(stats, top)
        return [r["result"] for r in rows if r["id"] == "M3"], rows
    base, rows = m3()
    assert base == ["PASS"] * 7
    m3rows = [r for r in rows if r["id"] == "M3"]
    assert m3rows[0]["check"] == "Aggressive P90 > Conservative P90 (PO decision 11)"
    assert m3rows[0]["threshold"] == "A > C (strict)"
    assert m3rows[1]["check"] == "Aggressive max highest of 3 (ties count)"
    # P90 strict
    assert m3(p90=58000)[0][0] == "FAIL" and m3(p90=58001)[0][0] == "PASS"
    # P90 need not exceed Political's (95000)
    assert m3(p90=60000, max=110000)[0][0] == "PASS"
    # max: ties count, highest of 3
    assert m3(max=110000)[0][1] == "PASS" and m3(max=109999)[0][1] == "FAIL"
    # divest >= 20.00%, no upper bound
    assert m3(divest_bp=1999)[0][4] == "FAIL" and m3(divest_bp=2000)[0][4] == "PASS"
    assert m3(divest_bp=5001)[0][4] == "PASS" and m3(divest_bp=10000)[0][4] == "PASS"
    # margin-call sale >= 5.00%, no upper bound
    assert m3(margin_bp=499)[0][5] == "FAIL" and m3(margin_bp=500)[0][5] == "PASS"
    assert m3(margin_bp=9000)[0][5] == "PASS"


def test_m4_six_metrics_and_conservative_exempt():
    stats, top = good_world()
    # max alone decides: political first on max too in the good world (110000 vs 400000?) check by metric
    fo = R.first_on(stats)
    assert len(R.FIRST_METRICS) == 6 and "max" in R.FIRST_METRICS
    assert "max" in fo["aggressive"]                      # aggressive max 400000 is highest
    out, rows = verdict(stats, top)
    m4 = [r for r in rows if r["id"] == "M4"]
    assert len(m4) == 4 and out["M4"] == ["PASS"] * 4
    assert m4[0]["check"].startswith("No main bot first on all of mean/median/P10/P90/max/survival")
    assert "of 6" in m4[0]["measured"] and m4[0]["threshold"] == "no bot with 6 of 6"
    assert m4[1]["check"].startswith("Political and Aggressive roles each first on >= 1")
    assert "Conservative role exempt" in m4[1]["check"]
    # Conservative first on nothing: still PASS (exempt)
    for m in R.FIRST_METRICS:
        stats["conservative"][m] = -10 ** 6
    out, rows = verdict(stats, top)
    m4 = [r for r in rows if r["id"] == "M4"]
    assert "conservative=none" in m4[1]["measured"] and m4[1]["result"] == "PASS"
    # Aggressive first on nothing: FAIL
    for m in R.FIRST_METRICS:
        stats["aggressive"][m] = -10 ** 6 - 1
    out, rows = verdict(stats, top)
    assert [r for r in rows if r["id"] == "M4"][1]["result"] == "FAIL"
    # Political first on nothing: FAIL
    stats, top = good_world()
    for m in R.FIRST_METRICS:
        stats["political"][m] = -10 ** 6
    out, rows = verdict(stats, top)
    assert [r for r in rows if r["id"] == "M4"][1]["result"] == "FAIL"
    # first on exactly one metric (max only) suffices; ties count
    stats, top = good_world()
    for m in R.FIRST_METRICS:
        stats["political"][m] = 0
    stats["political"]["max"] = 400000                    # ties aggressive max
    out, rows = verdict(stats, top)
    m4 = [r for r in rows if r["id"] == "M4"]
    assert "political=max" in m4[1]["measured"] and m4[1]["result"] == "PASS"
    # six of six for one bot fails row 1
    stats, top = good_world()
    for m in R.FIRST_METRICS:
        stats["aggressive"][m] = 10 ** 7
    out, rows = verdict(stats, top)
    m4 = [r for r in rows if r["id"] == "M4"]
    assert m4[0]["result"] == "FAIL" and "aggressive=6" in m4[0]["measured"]


def test_old_report_json_rerenders_with_six_metrics():
    """A stored report.json (stats already carry max) re-renders and re-judges under six metrics."""
    import json
    recs = {b: [(k, 1000 * (k + 1) * (1 + i), "survived", False, False, 0, 12) for k in range(10)]
            for i, b in enumerate(R.MAIN + R.SENTINELS[:4])}
    data = {"seeds": "1-10", "bots": list(recs), "cfg": [["lambda_bp", 2500], ["base_share", [2000]]],
            "overrides": [], "hashes": {b: [1, "x"] for b in recs}, "runs": recs, "calib": None,
            "calib_info": None}
    rep = json.loads(R.render_json(R.build_report(data)))
    md = R.render_md(rep)
    assert "mean/median/P10/P90/max/survival" in md and "Conservative role exempt" in md
    m4 = [v for v in rep["verdicts"] if v["id"] == "M4"]
    assert len(m4) == 4 and "of 6" in m4[0]["measured"]


def test_m4_has_four_rows_and_conservative_share_exempt():
    stats, top = good_world()
    out, rows = verdict(stats, top)
    m4 = [r for r in rows if r["id"] == "M4"]
    assert len(m4) == 4 and out["M4"] == ["PASS"] * 4
    labels = [r["label"] if "label" in r else r.get("check", "") for r in m4]
    txt = " ".join(str(v) for r in m4[2:] for v in r.values())
    assert "political top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt)" in txt
    assert "aggressive top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt)" in txt
    assert "conservative top score" not in txt
    top.update(political=499)
    out, _ = verdict(stats, top)
    assert out["M4"][2] == "FAIL" and out["M4"][3] == "PASS"


def test_m4_dominant_bot_fails_and_tie_rescues():
    stats, top = good_world()
    for m in R.FIRST_METRICS:
        stats["conservative"][m] = 10 ** 6
    out, rows = verdict(stats, top)
    assert "FAIL" in out["M4"]
    m4 = [r for r in rows if r["id"] == "M4"]
    assert m4[0]["result"] == "FAIL" and "conservative=6" in m4[0]["measured"]
    assert "sentinels excluded" in m4[0]["check"]
    # A16: political ties conservative on every metric, so conservative is not alone but both are first on
    # all five -> still a dominant (shared) first on all five, and aggressive has none -> fails
    for m in R.FIRST_METRICS:
        stats["political"][m] = 10 ** 6
    fo = R.first_on(stats)
    assert len(fo["conservative"]) == 6 and len(fo["political"]) == 6 and fo["aggressive"] == []
    out, rows = verdict(stats, top)
    m4 = [r for r in rows if r["id"] == "M4"]
    # after the tie step: two bots are first on all five (still dominant), aggressive is first on none
    assert m4[0]["result"] == "FAIL" and "conservative=6; political=6; aggressive=0" in m4[0]["measured"]
    assert m4[1]["result"] == "FAIL" and "aggressive=none" in m4[1]["measured"]
    # ties rescue "first on >= 1": a bot tied for first on one metric counts as first
    for m in R.FIRST_METRICS:
        stats["aggressive"][m] = 10 ** 6
    out, rows = verdict(stats, top)
    m4 = [r for r in rows if r["id"] == "M4"]
    assert m4[1]["result"] == "PASS" and "aggressive=mean,median,p10,p90,max,surv_bp" in m4[1]["measured"]


def test_m1_new_rules_and_wording():
    stats, top = good_world()
    out, rows = verdict(stats, top)
    m1 = [r for r in rows if r["id"] == "M1"]
    assert out["M1"] == ["PASS"] * 4 and len(m1) == 4
    text = " ".join(r["check"] for r in m1)
    assert "rewritten by PO decision" in text
    assert "52000" not in text + " ".join(r["threshold"] for r in m1) and "mean" not in text
    # old rules no longer decide: low median above 52000 but under 85% fails; mean no longer matters
    stats["conservative"]["mean"] = 10 ** 6
    out, _ = verdict(stats, top)
    assert out["M1"] == ["PASS"] * 4


def test_m1_p90_and_max_ties_count():
    stats, top = good_world()
    stats["conservative"].update(p90=95000, max=110000)       # equals political, below aggressive
    out, _ = verdict(stats, top)
    assert out["M1"] == ["PASS"] * 4


def test_main_selection_and_roles():
    """Roles are by position: with --main conservative,political_v2,aggressive_v2 the verdicts use those."""
    stats, top = good_world()
    stats["political_v2"] = dict(stats.pop("political"))
    stats["aggressive_v2"] = dict(stats.pop("aggressive"))
    stats["aggressive"] = _s(median=50000, ind=1000)          # frozen aggressive present (loss exactly 10%)
    top = {"conservative": 3000, "political_v2": 4000, "aggressive_v2": 3500}
    sync_counts(stats)
    main = ("conservative", "political_v2", "aggressive_v2")
    rows = R.build_verdicts(stats, top, CAL_OK, main=main)
    assert all(r["result"] == "PASS" for r in rows if r["id"] != "INFO"), [r for r in rows if r["result"] == "FAIL"]
    assert any("political_v2" in r["check"] or "political_v2" in r["measured"] for r in rows)
    # swapping roles changes the outcome (political-role bot now the aggressive_v2 one)
    rows2 = R.build_verdicts(stats, top, CAL_OK, main=("conservative", "aggressive_v2", "political_v2"))
    assert any(r["result"] == "FAIL" for r in rows2)


def test_m5_includes_sentinel_e_when_present():
    stats, top = good_world()
    stats["sentinel_e"] = _s(median=50000)
    out, rows = verdict(stats, top)
    m5 = [r for r in rows if r["id"] == "M5"]
    assert len(m5) == 5 and any(r["check"].startswith("sentinel_e") for r in m5)
    assert all(r == "PASS" for r in out["M5"])
    stats["sentinel_e"]["median"] = 88001
    out, _ = verdict(stats, top)
    assert "FAIL" in out["M5"]
    stats, top = good_world()
    _, rows = verdict(stats, top)
    assert len([r for r in rows if r["id"] == "M5"]) == 4       # absent -> not checked


def test_parse_main_and_header():
    import montecarlo
    bots = montecarlo.parse_bots("full")
    assert montecarlo.parse_main("conservative,political_v2,aggressive_v2", bots) == \
        ("conservative", "political_v2", "aggressive_v2")
    with pytest.raises(montecarlo.UsageError):
        montecarlo.parse_main("conservative,political", bots)
    with pytest.raises(montecarlo.UsageError):
        montecarlo.parse_main("conservative,political_v2,aggressive", montecarlo.parse_bots("all"))
    rep = montecarlo.run([1, 2, 3, 4, 5], bots, montecarlo.DEFAULT, [], 1,
                         ("conservative", "political_v2", "aggressive_v2"))
    assert rep["provenance"]["main_bots"] == ["conservative", "political_v2", "aggressive_v2"]
    assert "main bots (roles safe, political, aggressive): conservative, political_v2, aggressive_v2" in R.render_md(rep)
    assert rep["verdicts"] is not None
    assert len([v for v in rep["verdicts"] if v["id"] == "M5"]) == 6


@pytest.mark.parametrize("q,val,ok", [(4, 3370, True), (4, 3371, False), (8, 3770, True), (8, 3769, False),
                                      (12, 4000, True), (12, 4201, False)])
def test_m6_tolerance(q, val, ok):
    cal = {"mean": list(CAL_OK["mean"])}
    cal["mean"][q - 1] = val
    stats, top = good_world()
    sync_counts(stats)
    rows = [r for r in R.build_verdicts(stats, top, cal) if r["id"] == "M6"]
    got = {4: rows[0], 8: rows[1], 12: rows[2]}[q]["result"]
    assert got == ("PASS" if ok else "FAIL")


def test_calibration_summary():
    paths = [[10, 20] + [0] * 10, [10, 22] + [0] * 10]
    c = R.calibration_summary(paths)
    assert c["mean"][1] == 21 and c["min"][1] == 20 and c["max"][1] == 22
    assert c["seed_independent"] is False
    assert R.calibration_summary([[1] * 12, [1] * 12])["seed_independent"] is True


# ---------------------------------------------------------------- CLI: knobs, determinism

def run_cli(*args):
    return subprocess.run([sys.executable, MC] + list(args), capture_output=True, text=True)


def read(d):
    return {n: open(os.path.join(d, n), "rb").read() for n in ("report.md", "report.json")}


def test_unknown_knob_exits_nonzero(tmp_path):
    r = run_cli("--seeds", "1-2", "--bots", "conservative", "--knob", "nope_bp=1", "--out", str(tmp_path / "o"))
    assert r.returncode != 0
    assert "unknown knob" in r.stderr and "nope_bp" in r.stderr
    assert not (tmp_path / "o" / "report.md").exists()


def test_bad_knob_value_exits_nonzero(tmp_path):
    for bad in ("lambda_bp=abc", "lambda_bp", "calibration=1", "retainer=1,2"):
        r = run_cli("--seeds", "1-2", "--bots", "conservative", "--knob", bad, "--out", str(tmp_path / "o"))
        assert r.returncode != 0, bad


def test_build_config_unit():
    cfg, diff = montecarlo.build_config(["lambda_bp=2500", "ltv_bp=4000", "retainer=1,2,3"])
    assert cfg.ltv_bp == 4000 and cfg.retainer == (1, 2, 3) and cfg.lambda_bp == 2500
    assert diff == [("ltv_bp", "4000"), ("retainer", "1,2,3")]      # default-valued knob not listed
    with pytest.raises(montecarlo.UsageError):
        montecarlo.build_config(["bogus=1"])


def test_default_knob_is_byte_identical_and_rerun_deterministic(tmp_path):
    a, b, c = (str(tmp_path / n) for n in "abc")
    assert run_cli("--seeds", "1-20", "--bots", "all", "--out", a).returncode == 0
    assert run_cli("--seeds", "1-20", "--bots", "all", "--knob", "lambda_bp=2500", "--out", b).returncode == 0
    assert run_cli("--seeds", "1-20", "--bots", "all", "--jobs", "1", "--out", c).returncode == 0
    ra, rb, rc = read(a), read(b), read(c)
    assert ra == rb == rc
    assert b"/Users" not in ra["report.md"] and b"/Users" not in ra["report.json"]


def test_non_default_knob_changes_report(tmp_path):
    a, b = str(tmp_path / "a"), str(tmp_path / "b")
    assert run_cli("--seeds", "1-6", "--bots", "conservative,political", "--out", a).returncode == 0
    assert run_cli("--seeds", "1-6", "--bots", "conservative,political", "--knob", "ltv_bp=4000", "--out", b).returncode == 0
    assert read(a)["report.md"] != read(b)["report.md"]
    assert b"ltv_bp=4000" in read(b)["report.md"]
    import json
    ja, jb = json.loads(read(a)["report.json"]), json.loads(read(b)["report.json"])
    assert ja["stats"] != jb["stats"], "knob change must change the statistics, not only the header"
    assert any(ja["stats"][k]["mean"] != jb["stats"][k]["mean"] or ja["stats"][k]["median"] != jb["stats"][k]["median"]
               for k in ("conservative", "political"))


def test_seed_parsing():
    assert montecarlo.parse_seeds("1-3,7") == [1, 2, 3, 7]
    with pytest.raises(montecarlo.UsageError):
        montecarlo.parse_seeds("5-1")


# ---------------------------------------------------------------- Gate B review additions

def test_m6_targets_default_and_other_lambda():
    assert R.m6_targets(2500, 2000) == ((4, 3270), (8, 3870), (12, 4100))
    t = R.m6_targets(1000, 2000)
    assert t[0][1] > 3270 and t[2][1] > 4100            # less reversion: higher than the lambda 0.25 numbers
    assert all(v % 10 == 0 for _q, v in t)


def test_m6_uses_recomputed_targets_and_integrity_row():
    stats, top = good_world()
    sync_counts(stats)
    tg = R.m6_targets(1000, 2000)
    cal = {"mean": [0] * 3 + [tg[0][1]] + [0] * 3 + [tg[1][1]] + [0] * 3 + [tg[2][1]], "seed_independent": True}
    rows = [r for r in R.build_verdicts(stats, top, cal, tg, {"lost_control_runs": 0}) if r["id"] == "M6"]
    assert [r["result"] for r in rows] == ["PASS"] * 4
    # the same numbers against the fixed lambda 0.25 targets would fail
    old = [r for r in R.build_verdicts(stats, top, cal) if r["id"] == "M6"]
    assert "FAIL" in [r["result"] for r in old]
    # integrity: lost control or seed dependence fails M6
    bad = [r for r in R.build_verdicts(stats, top, cal, tg, {"lost_control_runs": 1}) if r["id"] == "M6"]
    assert bad[-1]["result"] == "FAIL"
    cal["seed_independent"] = False
    bad = [r for r in R.build_verdicts(stats, top, cal, tg, {"lost_control_runs": 0}) if r["id"] == "M6"]
    assert bad[-1]["result"] == "FAIL"


def test_rate_bounds_use_counts_not_truncated_pct():
    stats, top = good_world()
    sync_counts(stats)
    a = stats["aggressive"]
    # 2001 of 10000 is above 20.00% loss; a stale (truncated) bp field of 2000 must not decide the verdict
    a.update(indicted_n=1501, indicted_bp=1000, bankrupt_n=500, bankrupt_bp=500)
    rows = {r["check"]: r["result"] for r in R.build_verdicts(stats, top, CAL_OK)}
    rows = {r["check"][:27]: r["result"] for r in R.build_verdicts(stats, top, CAL_OK)}
    assert rows["Aggressive-role loss rate ("] == "FAIL"
    # 2 of 10 is exactly 20%: PASS (2 * 10000 <= 2000 * 10)
    a.update(n=10, indicted_n=1, bankrupt_n=1, divest_n=5, margin_n=4)
    rows = {r["check"][:27]: r["result"] for r in R.build_verdicts(stats, top, CAL_OK)}
    assert rows["Aggressive-role loss rate ("] == "PASS" and rows["Aggressive bankrupt rate"] == "PASS"
    assert rows["Aggressive runs with >= 1 d"] == "PASS"


def test_survivor_stats():
    recs = [(1, -50, "survived", 0, 0, 0, 12), (2, 100, "survived", 0, 0, 0, 12), (3, 300, "survived", 0, 0, 0, 12),
            (4, 0, "indicted", 0, 0, 0, 5), (5, 0, "bankrupt", 0, 0, 0, 5)]
    b = R.bot_stats(recs)
    assert b["surv_n"] == 3 and b["surv_neg_n"] == 1 and b["surv_neg_bp"] == 3333
    assert b["surv_median"] == 100 and b["surv_p90"] == 300
    assert b["median"] == 0                      # the all-run median counts lost runs as 0
    assert R.bot_stats([(1, 0, "indicted", 0, 0, 0, 3)])["surv_median"] is None


def test_parse_seeds_rejects_duplicates():
    with pytest.raises(montecarlo.UsageError):
        montecarlo.parse_seeds("1-5,3")
    with pytest.raises(montecarlo.UsageError):
        montecarlo.parse_seeds("2,2")


def test_knob_whitelist_and_ranges():
    for bad in ("quarters=8", "base_share=1,2,3,4", "r0=5", "forced_sale_bp=100", "calibration=1"):
        with pytest.raises(montecarlo.UsageError):
            montecarlo.build_config([bad])
    for bad in ("ltv_bp=-5000", "ltv_bp=10001", "seat1_mult_bp=20001", "mod_predatory_bp=-3001",
                "mod_predatory_bp=3001", "retainer=1,-2,3", "lambda_bp=-1", "heat_score_weight=-1"):
        with pytest.raises(montecarlo.UsageError):
            montecarlo.build_config([bad])
    cfg, diff = montecarlo.build_config(["quarters=8"], allow_nonlist=True)
    assert cfg.quarters == 8 and diff == [("quarters", "8")]
    cfg, _ = montecarlo.build_config(["mod_predatory_bp=-3000", "retainer=0,0,0"])
    assert cfg.mod_predatory_bp == -3000


def test_cli_exit_2_cases(tmp_path):
    for args in (["--knob", "quarters=8"], ["--knob", "ltv_bp=-5000"], ["--seeds", "1-5,3"]):
        a = list(args)
        if "--seeds" not in a:
            a += ["--seeds", "1-2"]
        r = run_cli("--bots", "conservative", "--out", str(tmp_path / "o"), *a)
        assert r.returncode == 2, (args, r.stderr)
        assert not (tmp_path / "o" / "report.md").exists()


def test_allow_nonlist_marks_report(tmp_path):
    o = str(tmp_path / "o")
    r = run_cli("--seeds", "1-2", "--bots", "conservative", "--knob", "audit_heat=9", "--allow-nonlist", "--out", o)
    assert r.returncode == 0, r.stderr
    md = read(o)["report.md"]
    assert b"NON-LIST KNOB" in md and b"audit_heat" in md.split(b"## Provenance")[0]
    # without the flag it is rejected; a normal run has no marker
    assert run_cli("--seeds", "1-2", "--bots", "conservative", "--knob", "audit_heat=9",
                   "--out", str(tmp_path / "p")).returncode == 2
    n = str(tmp_path / "n")
    assert run_cli("--seeds", "1-2", "--bots", "conservative", "--knob", "ltv_bp=4000", "--out", n).returncode == 0
    assert b"NON-LIST" not in read(n)["report.md"]


def test_report_sections_and_notes(tmp_path):
    o = str(tmp_path / "o")
    assert run_cli("--seeds", "1-20", "--bots", "all", "--out", o).returncode == 0
    md = read(o)["report.md"].decode()
    assert "scores and money in $k" in md
    assert "Survivor-only statistics" in md and "never outscores the same position kept alive" in md
    assert "rewritten by PO decision" in md and "sentinels excluded" in md and "52000" not in md
    assert "M6 targets used: lambda_bp=2500, base_share[0]=2000" in md
    assert "| Q4 | 32.70% |" in md and "| Q8 | 38.70% |" in md and "| Q12 | 41.00% |" in md


def test_lambda_1000_m6_judged_against_recomputed_targets(tmp_path):
    o = str(tmp_path / "o")
    # spec v2 values restored by knobs (the claim "not failed by fixed numbers" was recorded under them)
    spec = ["synergy_bp=200", "seat1_mult_bp=11000", "seat2_mult_bp=14000", "seat3_mult_bp=10000",
            "retainer=1500,2500,3000", "heat_score_weight=1000", "doj_slope_bp=200", "monopoly_slope=50",
            "seat2_heat=12", "cooling_base=3", "ltv_bp=5000", "conglomerate_bp=0"]
    knobs = [x for k in spec for x in ("--knob", k)]
    assert run_cli("--seeds", "1-20", "--bots", "all", "--knob", "lambda_bp=1000", *knobs, "--out", o).returncode == 0
    md = read(o)["report.md"].decode()
    tg = R.m6_targets(1000, 2000)
    assert "M6 targets used: lambda_bp=1000" in md
    for q, v in tg:
        assert "| Q%d | %s |" % (q, R.fmt_pct(v)) in md
    assert "| Q4 | 32.70% |" not in md
    rows = [ln for ln in md.splitlines() if ln.startswith("| M6 | C1 share")]
    assert len(rows) == 3 and all(ln.endswith("| PASS |") for ln in rows), rows   # not failed by fixed numbers
    # integrity row is judged separately (a lost-control run at this lambda makes M6 FAIL by design, rule d)
    assert any(ln.startswith("| M6 | Calibration integrity") for ln in md.splitlines())


def test_run_one_detects_divestiture_and_margin_sale():
    # pinned: aggressive seeds from 1-20 (record = seed, score, status, divest, margin, heat, quarters)
    montecarlo._CFG, montecarlo._FIRST_SEED = SPEC_V2, None   # outcomes pinned under spec v2 values
    got = {s: montecarlo._run_one((s, "aggressive"))[0] for s in (1, 2, 4, 16)}
    assert got[1][3:5] == (1, 0)          # divestiture only
    assert got[2][3:5] == (0, 1)          # margin-call sale only
    assert got[4][3:5] == (1, 1)          # both
    assert got[16][3:5] == (0, 1) and got[16][1] > 0
    assert got[1][1] < 0 and got[1][2] == "survived"   # a surviving run with a negative score exists


def test_calibration_q1_share_2393():
    shares, lost, status = montecarlo.calibration_run(1, montecarlo.DEFAULT)
    assert shares[0] == 2393 and lost == 0 and status == "survived"
    assert (shares[3], shares[7], shares[11]) == (3278, 3878, 4112)     # baseline +0.08/+0.08/+0.12 pp


def test_diagnostic_bots_accepted_by_explicit_name_only():
    import montecarlo
    import pytest as _pt
    assert montecarlo.parse_bots("sentinel_e,political_noaudit,aggressive_lean") == \
        ["sentinel_e", "political_noaudit", "aggressive_lean"]
    assert "sentinel_e" not in montecarlo.parse_bots("all")
    assert len(montecarlo.parse_bots("all")) == 7
    with _pt.raises(montecarlo.UsageError):
        montecarlo.parse_bots("nonexistent_bot")


def test_report_handles_diagnostic_bots_subset():
    import montecarlo
    rep = montecarlo.run(range(1, 4), ["sentinel_e", "political_noaudit", "aggressive_lean", "conservative",
                                       "political", "aggressive"], montecarlo.DEFAULT, [], 1)
    assert rep["provenance"]["bots"] == ["conservative", "political", "aggressive",
                                         "sentinel_e", "political_noaudit", "aggressive_lean"]
    assert rep["verdicts"] is None


def test_m3_frozen_aggressive_row():
    stats, top = good_world()
    sync_counts(stats)
    # exactly 10.00% loss for the frozen bot passes (counts, inclusive); 9.99% fails
    stats["aggressive"].update(indicted_n=1000, bankrupt_n=0)
    rows = [r for r in R.build_verdicts(stats, top, CAL_OK) if r["check"].startswith("Frozen aggressive")]
    assert len(rows) == 1 and rows[0]["result"] == "PASS"
    stats["aggressive"].update(indicted_n=999)
    rows = [r for r in R.build_verdicts(stats, top, CAL_OK) if r["check"].startswith("Frozen aggressive")]
    assert rows[0]["result"] == "FAIL"
    # 7 M3 rows in total
    assert len([r for r in R.build_verdicts(stats, top, CAL_OK) if r["id"] == "M3"]) == 7


def test_m3_frozen_aggressive_absent_is_na_fail():
    stats, top = good_world()
    stats["aggressive_v2"] = dict(stats.pop("aggressive"))
    stats["political_v2"] = dict(stats.pop("political"))
    top = {"conservative": 3000, "political_v2": 4000, "aggressive_v2": 3500}
    sync_counts(stats)
    rows = R.build_verdicts(stats, top, CAL_OK, main=("conservative", "political_v2", "aggressive_v2"))
    fz = [r for r in rows if r["check"].startswith("Frozen aggressive")]
    assert len(fz) == 1 and fz[0]["result"] == "FAIL"
    assert fz[0]["measured"] == "n/a (frozen aggressive not in run)"


def test_cli_defaults_full_bots_and_v2_v4_main(tmp_path):
    """PO decisions 12 and 17: no --bots/--main means the full preset with conservative,political_v3,aggressive_v5."""
    import json
    o = str(tmp_path / "o")
    assert run_cli("--seeds", "1-2", "--out", o).returncode == 0
    j = json.loads(read(o)["report.json"])["provenance"]
    assert j["bots"] == list(R.FULL_ORDER) and len(j["bots"]) == 15
    assert j["main_bots"] == ["conservative", "political_v3", "aggressive_v5"]
    # the PO-12 trio stays reachable via --main
    o3 = str(tmp_path / "o3")
    assert run_cli("--seeds", "1-2", "--main", "conservative,political_v2,aggressive_v4", "--out", o3).returncode == 0
    assert json.loads(read(o3)["report.json"])["provenance"]["main_bots"] == ["conservative", "political_v2", "aggressive_v4"]
    # `--bots all` stays the original seven; the original trio stays selectable
    o2 = str(tmp_path / "o2")
    assert run_cli("--seeds", "1-2", "--bots", "all", "--main", "conservative,political,aggressive", "--out", o2).returncode == 0
    j2 = json.loads(read(o2)["report.json"])["provenance"]
    assert j2["bots"] == list(R.BOT_ORDER) and len(j2["bots"]) == 7
    assert j2["main_bots"] == ["conservative", "political", "aggressive"]


# ---------------------------------------------------------------- FX2: reinforce knobs (PO decision 14)

def test_reinforce_knobs_whitelisted_with_ranges():
    assert montecarlo.KNOB_RANGES["reinforce_gain"] == (0, 50)
    assert montecarlo.KNOB_RANGES["reinforce_cost"] == (1000, 20000)
    cfg, diff = montecarlo.build_config(["reinforce_gain=25", "reinforce_cost=12000"])     # no --allow-nonlist needed
    assert (cfg.reinforce_gain, cfg.reinforce_cost) == (25, 12000)
    assert diff == [("reinforce_cost", "12000"), ("reinforce_gain", "25")]
    for bad in ("reinforce_gain=51", "reinforce_gain=-1", "reinforce_cost=999", "reinforce_cost=20001"):
        with pytest.raises(montecarlo.UsageError):
            montecarlo.build_config([bad])


def test_reinforce_defaults_adopted():
    """PO decision 17 (FX6): default reinforce_gain is 10; SPEC_V2 pins the original 25."""
    cfg, diff = montecarlo.build_config(["reinforce_gain=10"])
    assert cfg == montecarlo.DEFAULT and diff == []
    assert montecarlo.DEFAULT.reinforce_gain == 10
    from config import SPEC_V2
    assert SPEC_V2.reinforce_gain == 25
    cfg25, diff25 = montecarlo.build_config(["reinforce_gain=25"])
    assert cfg25.reinforce_gain == 25 and diff25 == [("reinforce_gain", "25")]


# ---------------------------------------------------------------- PO decision 16: bottom-decile mean M3 clause

def test_bottom_decile_mean_n_divisible_and_not():
    assert R.bottom_decile_mean(list(range(10, 110, 10))) == 10                  # n=10: k=1, the minimum
    assert R.bottom_decile_mean(list(range(1, 21))) == 1                         # n=20: k=2, (1+2)//2 truncs to 1
    assert R.bottom_decile_mean([5, 1, 9, 3, 7, 2, 8, 4, 6, 10, 11]) == 1       # n=11: k=2 -> (1+2)/2 = 1
    assert R.bottom_decile_mean(list(range(1, 22))) == 2                         # n=21: k=3 -> (1+2+3)/3 = 2
    assert R.bottom_decile_mean([7]) == 7                                        # n=1: k=1
    assert R.bottom_decile_mean([4, 9]) == 4                                     # n=2: k=1
    s = list(range(1000, 0, -1))                                                 # n=1000: k=100 -> mean(1..100)=50 (5050/100)
    assert R.bottom_decile_mean(s) == 50
    assert R.bottom_decile_mean(list(range(1, 1002))) == 51                      # n=1001: k=101 -> 5151/101 = 51


def test_bottom_decile_mean_negative_truncates_toward_zero():
    assert R.bottom_decile_mean([-3, -2, 5, 6, 7, 8, 9, 10, 11, 12, 13]) == -2   # n=11,k=2: -5/2 -> -2 (not -3)
    assert R.bottom_decile_mean([-5, -4, 1, 2, 3, 4, 5, 6, 7, 8]) == -5          # n=10: single lowest
    assert R.bottom_decile_mean([-7, 0, 5, 6, 7, 8, 9, 10, 11, 12, 13]) == -3    # -7/2 -> -3
    assert R.bottom_decile_mean([-100] * 20) == -100


def test_bottom_decile_mean_ties_and_order():
    assert R.bottom_decile_mean([4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4]) == 4
    # ties straddling the cut: n=20, k=2 -> two lowest (1,1) regardless of the other 1s
    assert R.bottom_decile_mean([1, 1, 1, 9] + [50] * 16) == 1
    assert R.bottom_decile_mean([50] * 5 + [2, 9, 2] + [50] * 12) == 2
    a = [9, 3, 7, 1, 5, 8, 2, 6, 4, 10, 11]
    assert R.bottom_decile_mean(a) == R.bottom_decile_mean(sorted(a)) == R.bottom_decile_mean(sorted(a, reverse=True))


def _records(scores):
    return [(k + 1, s, "survived", False, False, 0, 12) for k, s in enumerate(scores)]


def _data(recs):
    return {"seeds": "1-10", "bots": list(recs), "cfg": [["lambda_bp", 2500], ["base_share", [2000]]],
            "overrides": [], "hashes": {b: [1, "x"] for b in recs}, "runs": recs, "calib": None, "calib_info": None}


def test_bot_stats_has_bottom_decile_mean():
    assert "bottom_decile_mean" in R.bot_stats(_records([-6, -1, 3, 4, 5, 6, 7, 8, 9, 10, 11]))
    assert R.bot_stats(_records([-6, -1, 3, 4, 5, 6, 7, 8, 9, 10, 11]))["bottom_decile_mean"] == -3   # -7/2 trunc


def test_m3_bottom_decile_clause_and_informational_p10_row():
    def m3(**kw):
        stats, top = good_world()
        stats["aggressive"].update(**kw)
        out, rows = verdict(stats, top)
        return out, rows
    out, rows = m3()
    assert len(out["M3"]) == 7 and out["M3"] == ["PASS"] * 7
    row = [r for r in rows if r["id"] == "M3"][2]
    assert row["check"].startswith("Aggressive-role loss rate (indicted + bankrupt) <= 20% AND Aggressive-role mean of the bottom decile")
    assert "bottom-decile mean A=-1000 C=44000" in row["measured"]
    info = [r for r in rows if r["id"] == "INFO"]
    assert len(info) == 1 and info[0]["result"] == "INFO" and info[0]["measured"] == "A P10=0 C P10=45000"
    # strict: equal bottom-decile means fail; one below passes
    assert m3(bottom_decile_mean=44000)[0]["M3"][2] == "FAIL" and m3(bottom_decile_mean=43999)[0]["M3"][2] == "PASS"
    # P10 no longer decides M3: A P10 above C P10 with a lower bottom-decile mean still passes the M3 row
    o, r = m3(p10=46000, bottom_decile_mean=40000)
    assert o["M3"][2] == "PASS" and [x for x in r if x["id"] == "INFO"][0]["measured"] == "A P10=46000 C P10=45000"
    # loss limb still binds
    assert m3(indicted_bp=1501)[0]["M3"][2] == "FAIL"
    # totals per target: INFO is not a verdict row
    assert "INFO" not in [k for k in out if k.startswith("M")]


def test_report_md_json_bottom_decile_and_info_row():
    import json
    recs = {b: _records([100 + i for i in range(10)]) for b in R.MAIN + R.SENTINELS[:4]}
    rep = R.build_report(_data(recs))
    assert rep["stats"]["conservative"]["bottom_decile_mean"] == 100
    md = R.render_md(rep)
    assert "bottom-decile mean" in md and "Aggressive P10 vs Conservative P10" in md
    summary = [ln for ln in md.splitlines() if ln.startswith("- M3:")]
    assert len(summary) == 1 and summary[0].endswith("sub-criteria pass)") and "of 7 " in summary[0]
    assert json.loads(R.render_json(rep))["stats"]["aggressive"]["bottom_decile_mean"] == 100
    assert R.render_md(rep) == md and R.render_json(rep) == R.render_json(R.build_report(_data(recs)))
