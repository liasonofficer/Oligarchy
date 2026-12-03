"""Evaluator, objectives, cache and timing probe (best-response plan sections 4, 5; milestone BR2).

  /usr/local/bin/python3 tools/mve_ref/bestresponse/evaluate.py --preset SENTINEL_F --seeds 1-200 --jobs 0
  /usr/local/bin/python3 tools/mve_ref/bestresponse/evaluate.py --genome reports/br01-search/winners.json#max_median --seeds 1001-1500
  /usr/local/bin/python3 tools/mve_ref/bestresponse/evaluate.py --probe [--out DIR]

Records are deterministic and identical for any --jobs. Integers only (times in ns / us / ms).
"""
import argparse
import hashlib
import json
import multiprocessing
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import montecarlo  # noqa: E402
import report  # noqa: E402
from arith import tdiv  # noqa: E402
from bestresponse import genome as G  # noqa: E402
from bestresponse import policy  # noqa: E402
from bots import run_game  # noqa: E402
from config import DEFAULT  # noqa: E402
from rng import SplitMix64  # noqa: E402
from state import state_hash  # noqa: E402

SELECT_MAX_SEED = 200          # D6: every selection decision uses seeds <= 200
VALIDATE_MIN_SEED = 1001       # validate seeds never enter selection
SEARCH_SEED = 0x42524F31       # "BRO1"
PLAN_C_US = 72000              # the plan's cost assumption: 0.072 s per seed-game

BASE_FIELDS = ("seed", "score", "status", "divest", "margin", "heat", "q")
ACT_NAMES = ("setStance", "setRetainer", "borrow", "repay", "lobby", "buySeat", "captureOffice",
             "reinforce", "usePower", "prSpin")
AP_NAMES = ("lobby", "buySeat", "captureOffice", "reinforce", "usePower", "prSpin")
COUNTER_NAMES = tuple("act_" + n for n in ACT_NAMES) + (
    "audit_uses", "quash_uses", "subsidy_uses", "offices_captured", "ctrl_end", "max_heat", "final_debt",
    "ap_actions")
REC_FIELDS = BASE_FIELDS + COUNTER_NAMES
N_BASE = len(BASE_FIELDS)


# ------------------------------------------------------------------ one game

def run_record(genome_bot, seed, cfg=DEFAULT):
    """Play one game; return the record tuple (7 montecarlo fields + behaviour counters)."""
    acts = {n: 0 for n in ACT_NAMES}
    st = {"audit": 0, "captured": 0, "max_heat": 0}

    def on_step(s, a, evs):
        if a[0] in acts:
            acts[a[0]] += 1
        if a[0] == "usePower" and a[1] == 0:
            st["audit"] += 1
        st["captured"] += sum(1 for e in evs if e[0] == "officeCaptured")
        if s.heat > st["max_heat"]:
            st["max_heat"] = s.heat

    s, log = run_game(seed, genome_bot, cfg, on_step)
    names = {e[0] for _a, evs in log for e in evs}
    assert "rejected" not in names, "rejected event in the final log (seed %d)" % seed
    status = "indicted" if s.indicted else "bankrupt" if s.bankrupt else "survived"
    base = (seed, s.score, status, 1 if "divestiture" in names else 0,
            1 if "marginCallSold" in names else 0, s.heat, s.q)
    extra = tuple(acts[n] for n in ACT_NAMES) + (
        st["audit"], s.quash_uses, s.subsidy_uses, st["captured"],
        sum(1 for f in s.firms if f.seats >= 2), st["max_heat"], s.debt,
        sum(acts[n] for n in AP_NAMES))
    return base + extra


def final_hash(genome, seed, cfg=DEFAULT):
    return state_hash(run_game(seed, policy.make_bot(genome), cfg)[0])


# ------------------------------------------------------------------ cache

def cfg_hash(cfg):
    return hashlib.sha256(json.dumps(montecarlo.cfg_dump(cfg), sort_keys=True).encode()).hexdigest()[:16]


class Cache(object):
    """Append-only jsonl cache keyed by genome id + cfg hash + seed. Never changes a result."""

    def __init__(self, path):
        self.path = path
        self.data = {}
        if path and os.path.exists(path):
            with open(path) as f:
                for line in f:
                    try:
                        o = json.loads(line)
                        self.data[o["k"]] = tuple(o["r"])
                    except (ValueError, KeyError):
                        continue
        self.hits = 0
        self.misses = 0

    @staticmethod
    def key(gid, chash, seed):
        return "%s:%s:%d" % (gid, chash, seed)

    def get(self, k):
        r = self.data.get(k)
        if r is None:
            self.misses += 1
        else:
            self.hits += 1
        return r

    def put_many(self, items):
        if not items:
            return
        for k, r in items:
            self.data[k] = r
        if self.path:
            with open(self.path, "a", newline="\n") as f:
                for k, r in items:
                    f.write(json.dumps({"k": k, "r": list(r)}, sort_keys=True) + "\n")


# ------------------------------------------------------------------ evaluation

_CTX = {"genomes": [], "cfg": DEFAULT, "bots": {}}      # set in the parent before the pool forks


def _work(task):
    gi, seed = task
    bot = _CTX["bots"].get(gi)
    if bot is None:
        bot = _CTX["bots"][gi] = policy.make_bot(_CTX["genomes"][gi])
    return run_record(bot, seed, _CTX["cfg"])


def _map(fn, items, jobs):
    if jobs <= 1 or len(items) < 4:
        return [fn(x) for x in items]
    ctx = multiprocessing.get_context("fork")
    with ctx.Pool(jobs) as pool:
        return pool.map(fn, items, chunksize=max(1, tdiv(len(items), jobs * 8)))     # map keeps input order


def resolve_jobs(jobs):
    return jobs if jobs and jobs > 0 else (os.cpu_count() or 1)


def evaluate_many(genomes, seeds, jobs=1, cache=None, cfg=DEFAULT):
    """Records for every (genome, seed): list (per genome) of lists (per seed, in `seeds` order)."""
    genomes = [G.validate(tuple(g)) for g in genomes]
    seeds = list(seeds)
    chash = cfg_hash(cfg)
    gids = [G.genome_id(g) for g in genomes]
    out = [[None] * len(seeds) for _ in genomes]
    todo = []
    for gi in range(len(genomes)):
        for si, seed in enumerate(seeds):
            r = cache.get(Cache.key(gids[gi], chash, seed)) if cache is not None else None
            if r is None:
                todo.append((gi, si))
            else:
                out[gi][si] = r
    if todo:
        _CTX["genomes"], _CTX["cfg"], _CTX["bots"] = genomes, cfg, {}
        res = _map(_work, [(gi, seeds[si]) for gi, si in todo], resolve_jobs(jobs))
        new = []
        for (gi, si), r in zip(todo, res):
            out[gi][si] = r
            new.append((Cache.key(gids[gi], chash, seeds[si]), r))
        if cache is not None:
            cache.put_many(new)
    return out


def evaluate(genome, seeds, jobs=1, cache=None, cfg=DEFAULT):
    return evaluate_many([genome], seeds, jobs, cache, cfg)[0]


def stats(records):
    """report.bot_stats on the records (extra counter fields are ignored by it)."""
    return report.bot_stats(records)


def counter_sums(records):
    """Sum of every behaviour counter over the records (ints), plus run counts for the behaviour summary."""
    return {n: sum(r[N_BASE + i] for r in records) for i, n in enumerate(COUNTER_NAMES)}


# ------------------------------------------------------------------ seed-set guards (D6)

def check_selection_seeds(seeds):
    """Selection (screen, confirm, refine, polish, ablation) may only use seeds 1..SELECT_MAX_SEED."""
    seeds = list(seeds)
    if not seeds or min(seeds) < 1 or max(seeds) > SELECT_MAX_SEED:
        raise ValueError("selection seeds must lie in 1..%d, got %d..%d" % (SELECT_MAX_SEED, min(seeds), max(seeds)))
    return seeds


def check_validation_seeds(seeds):
    seeds = list(seeds)
    if not seeds or min(seeds) < VALIDATE_MIN_SEED:
        raise ValueError("validation seeds must be >= %d" % VALIDATE_MIN_SEED)
    return seeds


def evaluate_select(genomes, seeds, jobs=1, cache=None, cfg=DEFAULT):
    return evaluate_many(genomes, check_selection_seeds(seeds), jobs, cache, cfg)


def evaluate_validate(genomes, seeds, jobs=1, cache=None, cfg=DEFAULT):
    return evaluate_many(genomes, check_validation_seeds(seeds), jobs, cache, cfg)


# ------------------------------------------------------------------ objectives (plan section 5)

def _loss_n(st):
    return st["indicted_n"] + st["bankrupt_n"]


def _fit_max_median(st):
    return (st["median"], st["p10"], st["mean"])


def _fit_max_p90(st):
    return (st["p90"], st["median"])


def _fit_max_mean(st):
    return (st["mean"], st["median"])


def _fit_max_p10_safe(st):
    return (1 if st["surv_n"] * 10000 >= 9800 * st["n"] else 0, st["p10"], st["median"])


def _fit_max_lowloss(st):
    return (1 if _loss_n(st) * 10000 <= 100 * st["n"] else 0, st["median"], st["p10"])


fitness = {
    "max_median": _fit_max_median,
    "max_p90": _fit_max_p90,
    "max_mean": _fit_max_mean,
    "max_p10_safe": _fit_max_p10_safe,
    "max_lowloss": _fit_max_lowloss,
}
OBJECTIVES = tuple(fitness)
# primary statistic of each objective (for the 0.5% early-stop rule of stage C)
PRIMARY = {"max_median": "median", "max_p90": "p90", "max_mean": "mean", "max_p10_safe": "p10",
           "max_lowloss": "median"}


# ------------------------------------------------------------------ timing probe

def _us_text(us):
    return "%d.%06d" % (tdiv(us, 1000000), us % 1000000)


def timing_probe(jobs=1, seeds=None, cfg=DEFAULT):
    """Serial cost c (seconds per seed-game, here in microseconds) on SENTINEL_F plus 3 random genomes
    (search-seed SplitMix64) over `seeds` (default 1-40). f = min(1, 0.072 / c) in permille."""
    seeds = list(range(1, 41)) if seeds is None else list(seeds)
    rng = SplitMix64(SEARCH_SEED)
    genomes = [("SENTINEL_F", G.SENTINEL_F)] + [("random%d" % k, G.sample(rng)) for k in range(3)]
    per = {}
    total_ns, total_games = 0, 0
    for name, g in genomes:
        t0 = time.monotonic_ns()
        evaluate(g, seeds, jobs=1, cache=None, cfg=cfg)
        dt = time.monotonic_ns() - t0
        per[name] = tdiv(dt, 1000 * len(seeds))
        total_ns += dt
        total_games += len(seeds)
    c_us = tdiv(total_ns, 1000 * total_games)
    f_pm = min(1000, tdiv(PLAN_C_US * 1000, max(1, c_us)))
    return {"c_us": c_us, "c_seconds": _us_text(c_us), "per_genome_us": per, "games": total_games,
            "f_permille": f_pm, "plan_c_us": PLAN_C_US, "seeds": "%d-%d" % (seeds[0], seeds[-1]),
            "cpus": os.cpu_count() or 1}


# ------------------------------------------------------------------ CLI

def load_genome(spec):
    """'FILE#KEY' -> genome tuple (the KEY entry is a list of indices or a dict with a 'genome' list)."""
    path, _, key = spec.partition("#")
    with open(path) as f:
        obj = json.load(f)
    if key:
        obj = obj[key]
    if isinstance(obj, dict):
        obj = obj["genome"]
    return G.validate(tuple(obj))


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--preset", help="one of %s" % ", ".join(sorted(G.PRESETS)))
    ap.add_argument("--genome", help="FILE#KEY (winners.json style)")
    ap.add_argument("--seeds", default="1-200")
    ap.add_argument("--jobs", type=int, default=0, help="worker processes (0 = all CPUs); never affects results")
    ap.add_argument("--cache", default=None, help="optional cache.jsonl path")
    ap.add_argument("--knob", action="append", default=[], metavar="name=value",
                    help="Config override (repeatable), built by montecarlo.build_config; the cfg hash is printed")
    ap.add_argument("--allow-nonlist", action="store_true", help="permit Config fields outside the 9.4 knob list")
    ap.add_argument("--probe", action="store_true", help="run the timing probe (SENTINEL_F + 3 random genomes, seeds 1-40)")
    ap.add_argument("--out", default=None, help="with --probe: directory for timing.json")
    args = ap.parse_args(argv)
    if args.probe:
        res = timing_probe()
        if args.out:
            os.makedirs(args.out, exist_ok=True)
            with open(os.path.join(args.out, "timing.json"), "w", newline="\n") as f:
                f.write(json.dumps(res, sort_keys=True, indent=1) + "\n")
        print(json.dumps(res, sort_keys=True, indent=1))
        return 0
    if bool(args.preset) == bool(args.genome):
        ap.error("give exactly one of --preset / --genome")
    if args.preset:
        if args.preset not in G.PRESETS:
            ap.error("unknown preset %r" % args.preset)
        genome = G.PRESETS[args.preset]
    else:
        genome = load_genome(args.genome)
    seeds = montecarlo.parse_seeds(args.seeds)
    try:
        cfg, diff = montecarlo.build_config(args.knob, args.allow_nonlist)
    except montecarlo.UsageError as e:
        ap.error(str(e))
    cache = Cache(args.cache) if args.cache else None
    t0 = time.monotonic_ns()
    recs = evaluate(genome, seeds, jobs=args.jobs, cache=cache, cfg=cfg)
    dt = time.monotonic_ns() - t0
    st = stats(recs)
    out = {k: st[k] for k in ("median", "p10", "p90", "mean", "max", "surv_bp")}
    out["n"] = len(seeds)
    out["genome_id"] = G.genome_id(genome)
    out["cfg_hash"] = cfg_hash(cfg)
    out["knobs"] = [list(x) for x in diff]
    out["stats"] = st
    out["elapsed_ms"] = tdiv(dt, 1000000)
    out["sec_per_game"] = _us_text(tdiv(dt, 1000 * len(seeds)))
    print(json.dumps(out, sort_keys=True, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
