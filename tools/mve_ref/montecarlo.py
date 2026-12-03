"""Monte Carlo harness (plan M5). Integers only in the statistics; output is deterministic.

  /usr/local/bin/python3 tools/mve_ref/montecarlo.py --seeds 1-1000 \
      [--bots full|all|name,...] [--main safe,political,aggressive] [--knob lambda_bp=2500 ...] --out tools/mve_ref/reports/r00-baseline

Defaults (PO decisions 12 and 17): `--bots full` (15 bots; `--bots all` = the original seven) and
`--main conservative,political_v3,aggressive_v5` (`--main conservative,political_v2,aggressive_v4` is the PO-12 trio and
`--main conservative,political,aggressive` the original trio; when --main is omitted and the default
trio is not within --bots, e.g. `--bots all`, the original trio is used).
Writes DIR/report.md and DIR/report.json (no timestamps, no absolute paths). Knob overrides are
whitelisted to the spec 9.4 tuning knobs (--allow-nonlist for others) and range-checked; integers (tuple-valued knobs take comma-separated integers, same length as the default).
"""
import argparse
import dataclasses
import multiprocessing
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import report  # noqa: E402
from bots import BOTS, run_game  # noqa: E402
from config import DEFAULT, Config  # noqa: E402
from engine import reduce  # noqa: E402
from state import PREDATORY, new_game, state_hash  # noqa: E402

_CFG = DEFAULT          # set in the parent before the pool forks
_FIRST_SEED = None


class UsageError(Exception):
    pass


# ------------------------------------------------------------------ argument parsing

def parse_seeds(text):
    seeds = []
    for part in text.split(","):
        part = part.strip()
        try:
            if "-" in part:
                lo, hi = part.split("-", 1)
                lo, hi = int(lo), int(hi)
            else:
                lo = hi = int(part)
        except ValueError:
            raise UsageError("bad --seeds %r (use e.g. 1-1000 or 1-5,9)" % text)
        if lo > hi or lo < 0:
            raise UsageError("bad --seeds range %r" % part)
        seeds.extend(range(lo, hi + 1))
    if not seeds:
        raise UsageError("empty --seeds")
    if len(set(seeds)) != len(seeds):
        raise UsageError("duplicate seeds in --seeds %r" % text)
    return seeds


def parse_bots(text):
    if text == "all":
        return list(report.BOT_ORDER)
    if text == "full":
        return list(report.FULL_ORDER)
    names = [t.strip() for t in text.split(",") if t.strip()]
    for n in names:
        if n not in BOTS:
            raise UsageError("unknown bot %r (known: %s)" % (n, ", ".join(report.DISPLAY_ORDER)))
    return [b for b in report.DISPLAY_ORDER if b in names]


# Spec 9.4 tuning knobs (the "tune these knobs" list) with allowed ranges (inclusive; per integer, or per
# tuple entry). interest_bp / interest_hot_bp are added from spec section 10 risk 3 ("raise interest or
# lower LTV"). Spec 9.4/10 list no other Heat/DOJ knob than doj_slope_bp and heat_score_weight; the
# product owner then approved the Heat-structure knobs monopoly_slope, seat2_heat and cooling_base for
# tuning (docs/plutocracy-engine-plan.md section 8, decision 6).
KNOB_RANGES = {
    "monopoly_slope": (0, 200),
    "seat2_heat": (0, 50),
    "cooling_base": (0, 20),
    "lambda_bp": (0, 10000),
    "ltv_bp": (0, 10000),
    "seat1_mult_bp": (0, 20000),
    "seat2_mult_bp": (0, 20000),
    "seat3_mult_bp": (0, 20000),
    "seat2_mult_hot_bp": (0, 20000),
    "synergy_bp": (0, 3000),
    "conglomerate_bp": (0, 3000),
    "retainer": (0, 10 ** 6),
    "doj_slope_bp": (0, 10000),
    "heat_score_weight": (0, 100000),
    "mod_predatory_bp": (-3000, 3000),
    "interest_bp": (0, 10000),
    "interest_hot_bp": (0, 10000),
    # PO decision 14 (docs/plutocracy-engine-plan.md section 18): the BR01 fix candidate. The plan text said
    # reinforce_gain 5-25; 0-50 is the PO-approved whitelist range so the knob can be probed both ways.
    "reinforce_gain": (0, 50),
    "reinforce_cost": (1000, 20000),
}


def build_config(knobs, allow_nonlist=False):
    """Config from the defaults plus 'name=value' overrides. Returns (cfg, [(name, value-string)]).
    Only KNOB_RANGES names are accepted (range-checked) unless allow_nonlist, which admits any other
    Config field except `calibration` (no range check for those)."""
    fields = {f.name: f for f in dataclasses.fields(Config)}
    changes = {}
    for k in knobs:
        if "=" not in k:
            raise UsageError("bad --knob %r (expected name=value)" % k)
        name, val = k.split("=", 1)
        if name not in fields or name == "calibration":
            raise UsageError("unknown knob %r (spec 9.4 knobs: %s)" % (name, ", ".join(sorted(KNOB_RANGES))))
        if name not in KNOB_RANGES and not allow_nonlist:
            raise UsageError("knob %r is not a spec 9.4 tuning knob (allowed: %s); pass --allow-nonlist to "
                             "override" % (name, ", ".join(sorted(KNOB_RANGES))))
        default = getattr(DEFAULT, name)
        try:
            if isinstance(default, tuple):
                parsed = tuple(int(x) for x in val.split(","))
                if len(parsed) != len(default):
                    raise UsageError("knob %s needs %d comma-separated integers" % (name, len(default)))
            else:
                parsed = int(val)
        except ValueError:
            raise UsageError("knob %s needs an integer value, got %r" % (name, val))
        if name in KNOB_RANGES:
            lo, hi = KNOB_RANGES[name]
            for x in (parsed if isinstance(parsed, tuple) else (parsed,)):
                if not lo <= x <= hi:
                    raise UsageError("knob %s value %d out of range %d..%d" % (name, x, lo, hi))
        changes[name] = parsed
    cfg = dataclasses.replace(DEFAULT, **changes) if changes else DEFAULT
    diff = [(n, ",".join(str(x) for x in v) if isinstance(v, tuple) else str(v))
            for n, v in sorted(changes.items()) if v != getattr(DEFAULT, n)]
    return cfg, diff


def cfg_dump(cfg):
    out = []
    for f in dataclasses.fields(Config):
        v = getattr(cfg, f.name)
        out.append([f.name, list(v) if isinstance(v, tuple) else (int(v) if isinstance(v, bool) else v)])
    return out


# ------------------------------------------------------------------ workers

def _run_one(task):
    seed, bot = task
    s, log = run_game(seed, bot, _CFG)
    names = {e[0] for _a, evs in log for e in evs}
    status = "indicted" if s.indicted else "bankrupt" if s.bankrupt else "survived"
    h = state_hash(s) if seed == _FIRST_SEED else ""
    return ((seed, s.score, status, 1 if "divestiture" in names else 0,
             1 if "marginCallSold" in names else 0, s.heat, s.q), h)


def calibration_run(seed, cfg):
    """Scripted player: C1 Predatory, nothing else, event choice A. Returns
    (shares after settlement of Q1.., lost_control, status)."""
    ccfg = dataclasses.replace(cfg, calibration=True)
    s = new_game(seed, ccfg)
    shares = []
    lost = 0
    while s.phase != "runOver":
        if s.phase == "event":
            act = ("chooseEvent", "A")
        elif s.phase == "finance":
            act = ("setStance", 0, PREDATORY) if (s.firms[0].seats >= 2 and s.firms[0].stance != PREDATORY) else ("endFinance",)
        else:
            act = ("advance",)
        ns, evs = reduce(s, act)
        assert not any(e[0] == "rejected" for e in evs), (seed, act, evs)
        s = ns
        if act[0] == "advance":
            shares.append(s.firms[0].share)
            if s.firms[0].seats < 2:
                lost = 1
    status = "indicted" if s.indicted else "bankrupt" if s.bankrupt else "survived"
    return shares, lost, status


def _calib_one(seed):
    return calibration_run(seed, _CFG)


def _map(fn, items, jobs):
    if jobs <= 1 or len(items) < 4:
        return [fn(x) for x in items]
    ctx = multiprocessing.get_context("fork")
    with ctx.Pool(jobs) as pool:
        return pool.map(fn, items, chunksize=max(1, len(items) // (jobs * 8)))  # map keeps input order


# ------------------------------------------------------------------ main

def parse_main(text, bots):
    names = [t.strip() for t in text.split(",") if t.strip()]
    if len(names) != 3 or len(set(names)) != 3:
        raise UsageError("--main needs exactly three distinct bot names (safe, political, aggressive)")
    for n in names:
        if n not in BOTS:
            raise UsageError("unknown main bot %r" % n)
        if n not in bots:
            raise UsageError("main bot %r is not in --bots" % n)
    return tuple(names)


def run(seeds, bots, cfg, knob_diff, jobs, main=report.MAIN):
    nonlist = [n for n, _v in knob_diff if n not in KNOB_RANGES]
    global _CFG, _FIRST_SEED
    _CFG, _FIRST_SEED = cfg, seeds[0]
    tasks = [(seed, bot) for bot in bots for seed in seeds]   # fixed order
    res = _map(_run_one, tasks, jobs)
    runs = {b: [] for b in bots}
    hashes = {}
    for (seed, bot), (rec, h) in zip(tasks, res):
        runs[bot].append(rec)
        if h:
            hashes[bot] = [seed, h]
    cal = _map(_calib_one, list(seeds), jobs)
    paths = [c[0] for c in cal]
    calib = report.calibration_summary(paths)
    info = {"runs": len(cal), "lost_control_runs": sum(c[1] for c in cal),
            "early_end_runs": sum(1 for c in cal if c[2] != "survived")}
    if len(seeds) == 1000 and seeds == list(range(1, 1001)):
        seed_text = "1-1000"
    elif seeds == list(range(seeds[0], seeds[-1] + 1)):
        seed_text = "%d-%d" % (seeds[0], seeds[-1])
    else:
        seed_text = ",".join(str(x) for x in seeds)
    data = {"seeds": seed_text, "bots": bots, "cfg": cfg_dump(cfg), "overrides": [list(x) for x in knob_diff],
            "hashes": hashes, "main": list(main), "nonlist": nonlist, "runs": runs, "calib": calib, "calib_info": info}
    return report.build_report(data)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--seeds", default="1-1000")
    ap.add_argument("--bots", default="full",
                    help="all = original seven; full = 15 bots (default); or comma-separated names")
    ap.add_argument("--main", default=None,
                    help="three main bots by role: safe,political,aggressive (default conservative,political_v3,aggressive_v5; verdicts M1-M6; the old trios stay reachable, e.g. conservative,political_v2,aggressive_v4)")
    ap.add_argument("--knob", action="append", default=[], metavar="name=value")
    ap.add_argument("--allow-nonlist", action="store_true",
                    help="permit Config fields outside the spec 9.4 tuning list (marked NON-LIST KNOB in the report)")
    ap.add_argument("--out", required=True)
    ap.add_argument("--jobs", type=int, default=0, help="worker processes (0 = all CPUs); never affects output")
    args = ap.parse_args(argv)
    try:
        seeds = parse_seeds(args.seeds)
        bots = parse_bots(args.bots)
        cfg, diff = build_config(args.knob, args.allow_nonlist)
        if args.main:
            main = parse_main(args.main, bots)
        elif all(n in bots for n in report.DEFAULT_MAIN):
            main = report.DEFAULT_MAIN
        else:                        # e.g. `--bots all` (the original seven): the original trio
            main = report.MAIN
    except UsageError as e:
        ap.error(str(e))
    jobs = args.jobs if args.jobs > 0 else (os.cpu_count() or 1)
    rep = run(seeds, bots, cfg, diff, jobs, main)
    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, "report.md"), "w", newline="\n") as f:
        f.write(report.render_md(rep))
    with open(os.path.join(args.out, "report.json"), "w", newline="\n") as f:
        f.write(report.render_json(rep))
    return 0


if __name__ == "__main__":
    sys.exit(main())
