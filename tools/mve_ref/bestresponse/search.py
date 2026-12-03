"""Search driver, stages A, B, C, C', B2, D (validate), E (ablation) + classification and report
(best-response plan sections 4-7, 10; milestones BR3 and BR4).

  /usr/local/bin/python3 tools/mve_ref/bestresponse/search.py --smoke --out DIR
  /usr/local/bin/python3 tools/mve_ref/bestresponse/search.py --out tools/mve_ref/reports/br01   (full run)

One command produces everything: report.md, report.json, winners.json, trace.jsonl, cache.jsonl, timing.json.
Integers only. Output is deterministic (no timestamps); wall time and c go to timing.json.
Budget accounting: one unit = one seed-game of a UNIQUE (genome, seed set) evaluation; a repeated
(genome, seed set) is answered from memory and costs nothing, so the count never depends on the cache.
"""
import argparse
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import montecarlo  # noqa: E402
import report  # noqa: E402
from arith import tdiv  # noqa: E402
from bestresponse import classify as CL  # noqa: E402
from bestresponse import evaluate as E  # noqa: E402
from bestresponse import genome as G  # noqa: E402
from bestresponse import policy  # noqa: E402
from bots import run_game  # noqa: E402
from config import DEFAULT  # noqa: E402
from rng import SplitMix64  # noqa: E402
from state import state_hash  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_REFS = os.path.join(ROOT, "reports", "br00-ref-validate")

N_FIXED = len(G.PRESETS) + len(G.PROBES)          # 14: presets and probes are always in stage A
TOP_B = 8                                         # per objective into stage B
TOP_FINAL = 3                                     # per objective into the finals
CHILDREN = 8                                      # (1 + 8) hill climb

FULL = {"n_a": 320, "screen": (1, 40), "refine": (1, 100), "train": (1, 200), "gens": 7, "polish_cap": 82,
        "validate": (1001, 1500), "ablation_groups": 8}
SMOKE = {"n_a": 12, "screen": (1, 8), "refine": (1, 8), "train": (1, 16), "gens": 1, "polish_cap": 4,
         "validate": (1001, 1016), "ablation_groups": 2}


def scaled_params(f_permille):
    """Plan section 4 scaling with f in permille (1000 = 1): the seed sets never shrink."""
    p = dict(FULL)
    p["n_a"] = max(120, tdiv(320 * f_permille, 1000))
    p["gens"] = max(4, tdiv(7 * f_permille, 1000))
    p["polish_cap"] = tdiv(82 * f_permille, 1000)
    p["ablation_groups"] = max(4, tdiv(8 * f_permille, 1000))
    return p


def seed_list(rng_pair):
    return list(range(rng_pair[0], rng_pair[1] + 1))


def seed_label(seeds):
    return "%d-%d" % (seeds[0], seeds[-1])


# ------------------------------------------------------------------ pure helpers (unit tested)

def search_rng(search_seed):
    return SplitMix64(search_seed)


def stage_a_genomes(n_a, rng):
    """Presets, then probes, then random genomes up to n_a in total (never fewer than the fixed 14).
    Duplicates are dropped, keeping the first occurrence."""
    out = list(G.PRESETS.values()) + list(G.PROBES.values())
    seen = set(out)
    n_random = max(0, n_a - N_FIXED)
    drawn = 0
    while drawn < n_random:
        g = G.sample(rng)
        drawn += 1
        if g not in seen:
            seen.add(g)
            out.append(g)
    return out


def rank(objective, stats_list):
    """Indices of stats_list best first by the objective fitness; ties keep the earlier position."""
    fit = E.fitness[objective]
    return sorted(range(len(stats_list)), key=lambda i: (tuple(-x for x in fit(stats_list[i])), i))


class Budget(object):
    def __init__(self, cap):
        self.cap = cap
        self.used = 0

    def fits(self, cost):
        return self.used + cost <= self.cap

    def take(self, cost):
        assert self.fits(cost), "budget overrun"
        self.used += cost


def hill_climb(start, objective, ev, rng, generations, children=CHILDREN, should_stop=None):
    """(1+children) climb. `ev(genomes)` returns the stats of a PREFIX of `genomes` (shorter when the budget
    ends). A child replaces the parent only if its fitness is STRICTLY greater; the result is never worse than
    `start`. Stops after 2 consecutive generations without an improvement of >= 0.5% on the primary statistic."""
    fit = E.fitness[objective]
    prim = E.PRIMARY[objective]
    first = ev([start])
    if not first:
        return {"genome": start, "stats": None, "history": [], "stop": "budget"}
    parent, pstats = start, first[0]
    history = []
    streak = 0
    stop = "generations"
    for gen in range(generations):
        if should_stop is not None and should_stop():
            stop = "wall"
            break
        kids = [G.mutate(parent, rng) for _ in range(children)]
        res = ev(kids)
        best = None
        for i, st in enumerate(res):
            if best is None or fit(st) > fit(res[best]):
                best = i
        accepted = False
        enough = False
        before = list(fit(pstats))
        if best is not None and fit(res[best]) > fit(pstats):
            old_p, new_p = pstats[prim], res[best][prim]
            parent, pstats = kids[best], res[best]
            accepted = True
            enough = (new_p - old_p) * 1000 >= 5 * max(1, abs(old_p))
        history.append({"gen": gen + 1, "evaluated": len(res), "accepted": accepted,
                        "before": before, "after": list(fit(pstats))})
        streak = 0 if enough else streak + 1
        if len(res) < len(kids):
            stop = "budget"
            break
        if streak >= 2:
            stop = "streak"
            break
    return {"genome": parent, "stats": pstats, "history": history, "stop": stop}


def _col(records, name):
    i = E.N_BASE + E.COUNTER_NAMES.index(name)
    return [r[i] for r in records]


def behaviour(records):
    """Per-run behaviour facts needed by the classifier (AMB-2): runs with no office, median AP actions."""
    ap = sorted(_col(records, "ap_actions"))
    return {"n": len(records), "no_office_n": sum(1 for x in _col(records, "offices_captured") if x == 0),
            "ap_median": report.lower_median(ap)}


# An ablation lever is "used" by a winner when its train-set counter is positive (plan section 4, stage E).
def _dec(g):
    return G.decode(g)


LEVER_USED = {
    "extra_takeovers": lambda g, c: len(_dec(g)["targets"]) > 1 and c["act_buySeat"] > 0,
    "seat3": lambda g, c: _dec(g)["seat3_mode"] == 1 and c["act_buySeat"] > 0,
    "borrowing": lambda g, c: c["act_borrow"] > 0,
    "repay": lambda g, c: c["act_repay"] > 0,
    "stance": lambda g, c: c["act_setStance"] > 0,
    "offices": lambda g, c: c["offices_captured"] > 0 or c["act_lobby"] > 0,
    "retainers": lambda g, c: c["act_setRetainer"] > 0,
    "reinforce": lambda g, c: c["act_reinforce"] > 0,
    "audit": lambda g, c: c["audit_uses"] > 0,
    "quash": lambda g, c: c["quash_uses"] > 0,
    "subsidy": lambda g, c: c["subsidy_uses"] > 0,
    "pr": lambda g, c: c["act_prSpin"] > 0,
    "event_rule": lambda g, c: True,          # no counter: the ablated genome differing is the test
}
assert set(LEVER_USED) == set(G.ABLATIONS)

REF_BOTS = ("conservative", "political_v2", "aggressive_v4", "sentinel_e", "sentinel_f")
REF_PRESET = {b: p for p, b in G.PRESET_BOT.items()}


def ref_bots_for(roles):
    """Reference bots measured on every seed set: the three role bots, sentinels e/f, political_v2 and aggressive_v4 (always,
    so the skill gap to the novice Political reference stays visible when P is another bot)."""
    out = []
    for b in tuple(roles) + ("sentinel_e", "sentinel_f", "political_v2", "aggressive_v4"):
        if b not in out:
            out.append(b)
    return tuple(out)


# ------------------------------------------------------------------ the run

class Search(object):
    def __init__(self, params, budget=80000, max_wall_min=110, search_seed=E.SEARCH_SEED, jobs=0,
                 cache=None, refs_dir=None, quiet=True, cfg=DEFAULT, roles=CL.DEFAULT_ROLES, warm=(),
                 knob_diff=()):
        self.cfg = cfg
        self.knob_diff = list(knob_diff)
        self.roles = tuple(roles)
        self.ref_bots = ref_bots_for(self.roles)
        self.warm = list(warm)
        self.params = params
        self.budget = Budget(budget)
        self.max_wall_ms = max_wall_min * 60000
        self.search_seed = search_seed
        self.jobs = jobs
        self.cache = cache
        self.refs_dir = refs_dir
        self.rng = search_rng(search_seed)
        self.db = {}                 # (genome id, seed label) -> {"stats", "counters"}
        self.trace = []
        self.stage_notes = []        # section 7 lines
        self.stop_reason = "complete"
        self.t0 = time.monotonic_ns()
        self.stage_ms = {}
        self.seen_seeds = set()
        self.val_seen = set()
        self.ref_games = 0
        self.validated = []
        self.ablation = []
        self.abl_levers = {}
        self.quiet = quiet

    # -- clocks and budget
    def elapsed_ms(self):
        return tdiv(time.monotonic_ns() - self.t0, 1000000)

    def wall_exceeded(self):
        return self.elapsed_ms() >= self.max_wall_ms

    def _stop(self, reason):
        if self.stop_reason == "complete":
            self.stop_reason = reason

    # -- evaluation of a prefix of genomes within the budget
    def ev(self, stage, genomes, seeds, validate=False):
        """Stats of a PREFIX of `genomes` (shorter when the budget ends). Selection stages are guarded to seeds
        <= 200; stage D (validate=True) only accepts seeds >= 1001. Every evaluation fans out over the worker
        pool (E.evaluate_many with jobs; 0 = all CPUs)."""
        seeds = E.check_validation_seeds(seeds) if validate else check_seeds(seeds)
        label = seed_label(seeds)
        todo = []
        take = 0
        cost = 0
        for g in genomes:
            key = (G.genome_id(g), label)
            if key not in self.db and g not in todo:
                if not self.budget.fits(cost + len(seeds)):
                    break
                cost += len(seeds)
                todo.append(g)
            take += 1
        done = genomes[:take]
        if take < len(genomes):
            self._stop("budget")
        if todo:
            fn = E.evaluate_validate if validate else E.evaluate_select
            recs = fn(todo, seeds, self.jobs, self.cache, self.cfg)
            self.budget.take(cost)
            (self.val_seen if validate else self.seen_seeds).update(seeds)
            for g, rs in zip(todo, recs):
                st = E.stats(rs)
                self.db[(G.genome_id(g), label)] = {"stats": st, "counters": E.counter_sums(rs),
                                                    "behaviour": behaviour(rs), "scores": [r[1] for r in rs]}
                self.trace.append({"stage": stage, "genome": G.genome_id(g), "seeds": label,
                                   "fitness": {k: list(f(st)) for k, f in E.fitness.items()}})
        return [self.db[(G.genome_id(g), label)]["stats"] for g in done]

    def get(self, genome, seeds):
        return self.db.get((G.genome_id(genome), seed_label(seeds)))

    # -- stages
    def stage_a(self):
        p = self.params
        screen = seed_list(p["screen"])
        genomes = stage_a_genomes(p["n_a"], self.rng)
        for g in self.warm:                                  # --warm finalists join stage A (after the seeded draws)
            if g not in genomes:
                genomes.append(g)
        stats = self.ev("A", genomes, screen)
        self.a_genomes = genomes[:len(stats)]
        self.a_stats = stats
        self.stage_notes.append({"stage": "A", "genomes": len(self.a_genomes), "seeds": seed_label(screen),
                                 "best": {o: list(E.fitness[o](stats[rank(o, stats)[0]])) for o in E.OBJECTIVES}
                                 if stats else {}})

    def stage_b(self):
        p = self.params
        train = seed_list(p["train"])
        picked = []
        for o in E.OBJECTIVES:
            for i in rank(o, self.a_stats)[:TOP_B]:
                if self.a_genomes[i] not in picked:
                    picked.append(self.a_genomes[i])
        stats = self.ev("B", picked, train)
        self.b_genomes = picked[:len(stats)]
        self.b_stats = stats
        self.b_best = {}
        for o in E.OBJECTIVES:
            if stats:
                self.b_best[o] = self.b_genomes[rank(o, stats)[0]]
        self.stage_notes.append({"stage": "B", "genomes": len(self.b_genomes), "seeds": seed_label(train),
                                 "best": {o: list(E.fitness[o](self.get(g, train)["stats"]))
                                          for o, g in self.b_best.items()}})

    def stage_c(self):
        p = self.params
        refine = seed_list(p["refine"])
        self.c_winner = {}
        self.c_runs = {}
        for o in E.OBJECTIVES:
            if o not in self.b_best:
                break
            if self.wall_exceeded():
                self._stop("wall")
                break
            run = hill_climb(self.b_best[o], o, lambda gs, o=o: self.ev("C:" + o, gs, refine), self.rng,
                             p["gens"], CHILDREN, self.wall_exceeded)
            self.c_runs[o] = run
            if run["stats"] is not None:
                self.c_winner[o] = run["genome"]
            if run["stop"] == "wall":
                self._stop("wall")
            if run["stop"] == "budget":
                break
        for o, run in self.c_runs.items():
            self.stage_notes.append({"stage": "C", "objective": o, "stop": run["stop"],
                                     "generations": run["history"],
                                     "final": list(E.fitness[o](run["stats"])) if run["stats"] else []})

    def stage_cp(self):
        """C': max_median only: every gene +/-1 from the C winner (at most polish_cap, a seeded subset when
        capped), one sweep, accept the best strictly better neighbour."""
        p = self.params
        refine = seed_list(p["refine"])
        o = "max_median"
        if o not in self.c_winner or p["polish_cap"] <= 0:
            self.cp_winner = None
            return
        parent = self.c_winner[o]
        pst = self.get(parent, refine)["stats"]
        nbs = G.neighbours(parent)
        if len(nbs) > p["polish_cap"]:
            for i in range(len(nbs) - 1, 0, -1):          # seeded Fisher-Yates, then take a prefix
                j = self.rng.bounded(i + 1)
                nbs[i], nbs[j] = nbs[j], nbs[i]
            nbs = nbs[:p["polish_cap"]]
        res = self.ev("C'", nbs, refine)
        fit = E.fitness[o]
        best = None
        for i, st in enumerate(res):
            if fit(st) > fit(pst) and (best is None or fit(st) > fit(res[best])):
                best = i
        self.cp_winner = nbs[best] if best is not None else None
        self.stage_notes.append({"stage": "C'", "neighbours": len(res), "improved": best is not None,
                                 "before": list(fit(pst)),
                                 "after": list(fit(res[best])) if best is not None else list(fit(pst))})
        if self.cp_winner is not None:
            self.c_winner["max_median"] = self.cp_winner

    def stage_b2(self):
        p = self.params
        train = seed_list(p["train"])
        pool = list(self.b_genomes)
        for g in self.c_winner.values():
            if g not in pool:
                pool.append(g)
        self.ev("B2", pool, train)                      # B genomes are answered from memory (free)
        pool = [g for g in pool if self.get(g, train) is not None]
        stats = [self.get(g, train)["stats"] for g in pool]
        self.pool = pool
        self.finalists = []                              # list of (genome, [objectives])
        self.finals_by_obj = {}
        for o in E.OBJECTIVES:
            top = [pool[i] for i in rank(o, stats)[:TOP_FINAL]]
            self.finals_by_obj[o] = top
            for g in top:
                for f in self.finalists:
                    if f[0] == g:
                        f[1].append(o)
                        break
                else:
                    self.finalists.append((g, [o]))
        self.stage_notes.append({"stage": "B2", "pool": len(pool), "finalists": len(self.finalists),
                                 "seeds": seed_label(train)})

    def stage_d(self):
        """D: validate every finalist on the held-out seeds (never used by selection)."""
        val = seed_list(self.params["validate"])
        gs = [g for g, _o in self.finalists]
        stats = self.ev("D", gs, val, validate=True)
        self.validated = gs[:len(stats)]
        self.stage_notes.append({"stage": "D", "finalists": len(gs), "validated": len(stats),
                                 "seeds": seed_label(val)})

    def winner_genomes(self):
        """Distinct genomes that are #1 of some objective, in objective order, with those objectives."""
        out = []
        for o in E.OBJECTIVES:
            tops = self.finals_by_obj.get(o)
            if not tops:
                continue
            for item in out:
                if item[0] == tops[0]:
                    item[1].append(o)
                    break
            else:
                out.append((tops[0], [o]))
        return out

    def stage_e(self):
        """E: one-lever-at-a-time ablation of each objective winner on the train seeds. Only levers the winner
        actually uses (counter > 0, ablated genome differs) are ablated, at most ablation_groups per winner."""
        p = self.params
        train = seed_list(p["train"])
        plan = []
        for g, objs in self.winner_genomes():
            d = self.get(g, train)
            if d is None:
                continue
            used = []
            for lever, fn in G.ABLATIONS.items():
                ab = fn(g)
                if ab != g and LEVER_USED[lever](g, d["counters"]):
                    used.append((lever, ab))
            plan += [(g, objs, lever, ab) for lever, ab in used[:p["ablation_groups"]]]
        distinct = []
        for _g, _o, _l, ab in plan:
            if ab not in distinct:
                distinct.append(ab)
        self.ev("E", distinct, train)                # prefix; truncated by the budget in plan order
        rows = []
        for g, objs, lever, ab in plan:
            a, b = self.get(ab, train), self.get(g, train)
            if a is None:
                continue
            A, B = a["stats"], b["stats"]
            rows.append({"genome_id": G.genome_id(g), "objectives": objs, "lever": lever,
                         "ablated_genome_id": G.genome_id(ab),
                         "base_median": B["median"], "abl_median": A["median"],
                         "median_delta": A["median"] - B["median"], "base_p90": B["p90"], "abl_p90": A["p90"],
                         "p90_delta": A["p90"] - B["p90"], "base_loss": CL.loss_n(B), "abl_loss": CL.loss_n(A),
                         "loss_delta": CL.loss_n(A) - CL.loss_n(B)})
        self.ablation = rows
        self.stage_notes.append({"stage": "E", "levers_ablated": len(rows), "seeds": seed_label(train)})

    # -- reference bots (exact presets) on a seed set; not charged to the budget (reported separately)
    def ref_stats(self, seeds):
        genomes = [G.PRESETS_ALL[REF_PRESET[b]] for b in self.ref_bots]
        recs = E.evaluate_many(genomes, seeds, self.jobs, self.cache, self.cfg)
        self.ref_games += len(genomes) * len(seeds)
        return {b: {"stats": E.stats(rs), "scores": [r[1] for r in rs]} for b, rs in zip(self.ref_bots, recs)}

    def run(self):
        self.a_genomes, self.a_stats = [], []
        self.b_genomes, self.b_stats, self.b_best = [], [], {}
        self.c_winner, self.c_runs, self.cp_winner = {}, {}, None
        self.pool, self.finalists, self.finals_by_obj = [], [], {}
        stages = (("A", self.stage_a), ("B", self.stage_b), ("C", self.stage_c), ("C'", self.stage_cp),
                  ("B2", self.stage_b2), ("D", self.stage_d), ("E", self.stage_e))
        for name, fn in stages:
            t = self.elapsed_ms()
            fn()
            self.stage_ms[name] = self.elapsed_ms() - t
            if self.stop_reason == "budget":
                break
            if self.wall_exceeded():
                self._stop("wall")
                break
        if self.stop_reason != "complete" and not self.finalists and self.b_genomes:
            self.stage_b2()                  # still rank whatever exists (free: answered from memory)
        return self

    # -- winners (best available stage per objective)
    def winners(self):
        p = self.params
        train = seed_list(p["train"])
        out = {}
        for o in E.OBJECTIVES:
            if self.finals_by_obj.get(o):
                g = self.finals_by_obj[o][0]
                out[o] = (g, "B2", self.get(g, train)["stats"])
            elif o in self.b_best:
                g = self.b_best[o]
                out[o] = (g, "B", self.get(g, train)["stats"])
            elif self.a_stats:
                i = rank(o, self.a_stats)[0]
                out[o] = (self.a_genomes[i], "A", self.a_stats[i])
        return out


def check_seeds(seeds):
    return E.check_selection_seeds(seeds)


# ------------------------------------------------------------------ preset reproduction check

def preset_check(seeds=(1, 2, 3), cfg=DEFAULT, extra=()):
    """Exact-reproduction check of the five frozen presets (plus any `extra` preset names, e.g. a role preset)."""
    rows = []
    items = list(G.PRESETS.items()) + [(n, G.PRESETS_ALL[n]) for n in extra if n not in G.PRESETS]
    for name, g in items:
        ok = True
        for seed in seeds:
            a = state_hash(run_game(seed, policy.make_bot(g), cfg)[0])
            b = state_hash(run_game(seed, G.PRESET_BOT[name], cfg)[0])
            ok = ok and a == b
        rows.append({"preset": name, "bot": G.PRESET_BOT[name], "seeds": "%d-%d" % (seeds[0], seeds[-1]),
                     "exact": ok})
    return rows


# ------------------------------------------------------------------ report

SHOW = ("n", "mean", "median", "p10", "p90", "max", "surv_bp", "indicted_n", "bankrupt_n", "divest_bp", "margin_bp")


def _stat_row(st):
    return {k: st[k] for k in SHOW}


def load_refs(refs_dir):
    path = os.path.join(refs_dir, "report.json") if refs_dir else None
    if not path or not os.path.exists(path):
        return None
    with open(path) as f:
        rep = json.load(f)
    return {"seeds": rep["provenance"]["seeds"],
            "stats": {b: _stat_row(rep["stats"][b]) for b in ("conservative", "political_v2", "aggressive_v4",
                                                               "sentinel_e", "sentinel_f") if b in rep["stats"]}}


STANCE = ("Standard", "Predatory", "Gouge")
OFFICE = ("Regulator", "AG", "Senate")
BORROW = ("never", "shortfall", "max room")
EVENT = ("lowest-heat", "political", "aggressive", "priced")
PRIORITY = ("P0 (conservative order)", "P1 (political order)", "P2 (seat first)", "P3 (heat first)")


def describe(g):
    """The genome in plain words (section 7, item 3)."""
    d = G.decode(g)
    out = []
    t = d["targets"]
    if t:
        out.append("takeovers " + ", ".join("C%d from Q%d" % (f + 1, d["slot_q"][k]) for k, f in enumerate(t)) +
                   "; no buys after Q%d" % d["last_buy_q"] + ("; seat-2 heat cap %d" % d["buy_heat_max"]
                                                              if d["buy_heat_max"] < 99 else "") +
                   ("; re-buy divested firms" if d["rebuy"] else ""))
    else:
        out.append("no takeovers")
    if d["seat3_mode"]:
        out.append("seat 3 of controlled firms")
    if d["minority"]:
        out.append("minority seat")
    out.append("reserve %d" % d["reserve"])
    out.append("borrow %s (LTV use %d bp)" % (BORROW[d["borrow_mode"]], d["ltv_use_bp"]) if d["borrow_mode"]
               else "no borrowing")
    if d["repay_from_q"] < 13:
        out.append("repay from Q%d" % d["repay_from_q"])
    if any(d["stance_early"]) or any(d["stance_late"]):
        out.append("stance early %s, late %s from Q%d" % (
            "/".join(STANCE[x][:4] for x in d["stance_early"]), "/".join(STANCE[x][:4] for x in d["stance_late"]),
            d["stance_switch_q"]) + ("; Standard while heat >= %d" % d["stance_heat_cap"]
                                     if d["stance_heat_cap"] < 100 else ""))
    plan = d["office_plan"]
    if plan == "V2":
        out.append("offices: political_v2 plan (Regulator, Senate, AG when heat >= 55)")
    elif plan:
        out.append("offices: " + ", ".join(OFFICE[x] for x in plan))
    if d["lobby_mode"]:
        out.append("lobby %s until Q%d%s%s" % (d["lobby_mode"], d["lobby_until_q"],
                                               ", pre-control cap %d" % d["lobby_pre_ctrl_cap"]
                                               if d["lobby_pre_ctrl_cap"] else "",
                                               ", holding next seat cost" if d["lobby_hold_seat"] else ""))
    if d["retainer_mask"]:
        out.append("retainers on offices mask %d" % d["retainer_mask"])
    if d["reinforce_below"]:
        out.append("reinforce below loyalty %d" % d["reinforce_below"])
    if d["audit_mode"]:
        out.append("audit %s while heat <= %d" % (("next target", "highest-share")[d["audit_mode"] - 1],
                                                  d["audit_heat_max"]))
    if d["quash_heat_min"] < 101:
        out.append("quash at heat >= %d" % d["quash_heat_min"])
    if d["subsidy_heat_max"] >= 0:
        out.append("subsidy at heat <= %d from Q%d" % (d["subsidy_heat_max"], d["subsidy_from_q"]))
    if d["pr_heat_min"] < 101:
        out.append("PR at %s heat >= %d" % ("projected" if d["pr_heat_proj"] else "current", d["pr_heat_min"]))
    ev = "events %s" % EVENT[d["event_rule"]]
    if d["event_rule"] == 3:
        ev += " (heat price %d, influence price %d)" % (d["heat_price"], d["inf_price"])
    out.append(ev)
    out.append("action order " + PRIORITY[d["ap_priority"]])
    return "; ".join(out)


def _paired(scores, ref_scores):
    wins = sum(1 for a, b in zip(scores, ref_scores) if a > b)
    ties = sum(1 for a, b in zip(scores, ref_scores) if a == b)
    return {"n": len(scores), "wins": wins, "ties": ties, "losses": len(scores) - wins - ties}


def build_report(s, f_permille, smoke):
    p = s.params
    train, val = seed_list(p["train"]), seed_list(p["validate"])
    tl, vl = seed_label(train), seed_label(val)
    wins = s.winners()
    first_seed = train[0]
    train_refs = s.ref_stats(train)
    have_val = bool(s.validated)
    val_refs = s.ref_stats(val) if have_val else None

    cC, cP, cA = s.roles
    default_roles = s.roles == CL.DEFAULT_ROLES
    knobs = [list(x) for x in s.knob_diff]
    file_refs = load_refs(s.refs_dir)
    refs_ok, refs_src = True, "not needed (no validated finalist)"
    if have_val:
        if knobs:
            refs_src = "exact presets re-run on the validate seeds under the knob config (br00 report is defaults only)"
        elif file_refs and file_refs["seeds"] == vl:
            refs_ok = all(file_refs["stats"][b] == _stat_row(val_refs[b]["stats"]) for b in file_refs["stats"])
            refs_src = "br00 reference report (verified equal to the presets re-run on the same seeds)"
        else:
            refs_src = "exact presets re-run on the validate seeds (br00 report covers %s)" % (
                file_refs["seeds"] if file_refs else "nothing")

    def vget(g):
        return s.get(g, val) if have_val and g in s.validated else None

    objectives = {}
    for o, (g, stage, st) in wins.items():
        ent = {"genome_id": G.genome_id(g), "stage": stage, "train_stats": _stat_row(st),
               "decoded": json.loads(json.dumps(G.decode(g))), "words": describe(g)}
        v = vget(g)
        if v is not None:
            ent["validate_stats"] = _stat_row(v["stats"])
            for pb in dict.fromkeys(("political_v2", "aggressive_v4", cP, cA)):
                ent["paired_vs_" + pb] = _paired(v["scores"], val_refs[pb]["scores"])
            if cP != "political_v2":
                ent["skill_gap_vs_political_v2_median_permille"] = tdiv(
                    1000 * v["stats"]["median"], max(1, val_refs["political_v2"]["stats"]["median"]))
            ent["behaviour_validate"] = v["counters"]
        objectives[o] = ent
    finalists, cls_in = [], []
    top_of = {}
    for o in E.OBJECTIVES:
        if s.finals_by_obj.get(o):
            top_of.setdefault(s.finals_by_obj[o][0], []).append(o)
    for g, objs in s.finalists:
        d = s.get(g, train)
        ent = {"genome_id": G.genome_id(g), "objectives": objs, "train_stats": _stat_row(d["stats"]),
               "counters": d["counters"], "state_hash_first_seed": E.final_hash(g, first_seed, s.cfg)}
        v = vget(g)
        if v is not None:
            ent["validate_stats"] = _stat_row(v["stats"])
            cls_in.append({"id": G.genome_id(g), "winner_of": top_of.get(g, []), "train": d["stats"],
                           "val": v["stats"], "behaviour": v["behaviour"]})
        finalists.append(ent)

    presets = preset_check(cfg=s.cfg, extra=[n for n, b in G.PRESET_BOT.items() if b in s.roles])
    mm = s.finals_by_obj.get("max_median")
    sanity = {"winner_train_median": s.get(mm[0], train)["stats"]["median"] if mm else None,
              "p_train_median": train_refs[cP]["stats"]["median"],
              "sentinel_f_train_median": train_refs["sentinel_f"]["stats"]["median"],
              "presets_ok": all(r["exact"] for r in presets), "refs_ok": refs_ok}
    cls_refs = {b: val_refs[b]["stats"] for b in s.roles} if have_val \
        else {b: train_refs[b]["stats"] for b in s.roles}
    result = CL.classify(cls_in, cls_refs, sanity, s.ablation, roles=s.roles)

    swap = None
    if have_val and mm and vget(mm[0]) is not None:
        mmv = vget(mm[0])
        a_slot = cA
        a_entry = val_refs[cA]
        mp90 = s.finals_by_obj.get("max_p90")
        if mp90 and vget(mp90[0]) is not None and CL.loss_n(vget(mp90[0])["stats"]) * 100 > vget(mp90[0])["stats"]["n"]:
            a_slot, a_entry = "BR:max_p90", vget(mp90[0])
        names = (cC, "BR:max_median", a_slot)
        stats = {cC: val_refs[cC]["stats"], "BR:max_median": mmv["stats"],
                 a_slot: a_entry["stats"], "sentinel_e": val_refs["sentinel_e"]["stats"],
                 "sentinel_f": val_refs["sentinel_f"]["stats"]}
        scores = {cC: val_refs[cC]["scores"], "BR:max_median": mmv["scores"],
                  a_slot: a_entry["scores"]}
        top = report.top_score_share(scores, names)
        swap = {"slots": list(names), "top_score_share_bp": top,
                "rows": report.build_verdicts(stats, top, None, main=names)}
    extra_prov = {}
    if knobs:
        extra_prov["knobs"] = knobs
    if not default_roles:
        extra_prov["roles"] = list(s.roles)
    if s.warm:
        extra_prov["warm_genomes"] = [G.genome_id(g) for g in s.warm]
    out = {
        "provenance": {"search_seed": s.search_seed, "smoke": 1 if smoke else 0, "f_permille": f_permille,
                       "params": {k: (list(v) if isinstance(v, tuple) else v) for k, v in sorted(p.items())},
                       "budget_cap": s.budget.cap, "seed_games_used": s.budget.used,
                       "reference_seed_games": s.ref_games,
                       "stop_reason": s.stop_reason,
                       "max_selection_seed": max(s.seen_seeds) if s.seen_seeds else 0,
                       "validate_seeds": vl, "min_validation_seed": min(s.val_seen) if s.val_seen else 0,
                       "train_seeds": tl, "refs_source": refs_src, "refs_ok": refs_ok,
                       "cfg_hash": E.cfg_hash(s.cfg)},
        "refs": {"train": {"seeds": tl, "stats": {b: _stat_row(v["stats"]) for b, v in train_refs.items()}},
                 "validate": {"seeds": vl, "stats": {b: _stat_row(v["stats"]) for b, v in val_refs.items()}}
                 if val_refs else None},
        "objectives": objectives,
        "finalists": finalists,
        "classification": result,
        "ablation": s.ablation,
        "trace_summary": s.stage_notes,
        "preset_reproduction": presets,
        "role_swap": swap,
        "verdict": result["line"],
    }
    out["provenance"].update(extra_prov)
    return out


def _fmt_stat(st):
    return "n=%d mean=%d median=%d p10=%d p90=%d max=%d surv_bp=%d loss_n=%d divest_bp=%d margin_bp=%d" % (
        st["n"], st["mean"], st["median"], st["p10"], st["p90"], st["max"], st["surv_bp"],
        st["indicted_n"] + st["bankrupt_n"], st["divest_bp"], st["margin_bp"])


def _pct1(x, ref):
    """x as a percentage of ref with one decimal (integer arithmetic)."""
    if ref <= 0:
        return "n/a"
    v = tdiv(1000 * x, ref)
    return "%d.%d%%" % (tdiv(v, 10), abs(v) % 10)


def _avg2(total, n):
    v = tdiv(100 * total, max(1, n))
    return "%d.%02d" % (tdiv(v, 100), v % 100)


def render_md(rep):
    pv = rep["provenance"]
    L = ["# BR01 best-response search", "", "## 1. Provenance", ""]
    L.append("- search seed: %d; smoke: %d; f (permille): %d" % (pv["search_seed"], pv["smoke"], pv["f_permille"]))
    L.append("- params: %s" % ", ".join("%s=%s" % kv for kv in sorted(pv["params"].items())))
    L.append("- seed-games used: %d of %d (reference re-runs, not charged: %d); stop reason: %s" % (
        pv["seed_games_used"], pv["budget_cap"], pv["reference_seed_games"], pv["stop_reason"]))
    L.append("- selection seeds: max seen %d (train %s); validate seeds %s (min seen %d)" % (
        pv["max_selection_seed"], pv["train_seeds"], pv["validate_seeds"], pv["min_validation_seed"]))
    L.append("- cfg hash: %s; reference source: %s" % (pv["cfg_hash"], pv["refs_source"]))
    if "knobs" in pv:
        L.append("- knobs: %s" % ", ".join("%s=%s" % (k, v) for k, v in pv["knobs"]))
    if "roles" in pv:
        L.append("- role bots (C, P, A): %s" % ", ".join(pv["roles"]))
    if "warm_genomes" in pv:
        L.append("- warm genomes added to stage A: %s" % ", ".join(pv["warm_genomes"]))
    for fl in rep["finalists"]:
        L.append("- finalist %s (%s) state_hash (first train seed): %s" % (
            fl["genome_id"], ",".join(fl["objectives"]), fl["state_hash_first_seed"]))
    L += ["", "## 2. Reference table (role bots and sentinels e/f)", ""]
    for key in ("train", "validate"):
        r = rep["refs"][key]
        if r is None:
            L.append("- %s: not run" % key)
            continue
        for b, st in r["stats"].items():
            L.append("- %s %s: %s" % (key, r["seeds"], b) + " " + _fmt_stat(st))
    L += ["", "## 3. Objective winners", ""]
    ref = rep["refs"]["validate"]
    for o, d in rep["objectives"].items():
        L.append("### %s (genome %s, stage %s)" % (o, d["genome_id"], d["stage"]))
        L.append("")
        L.append("- plan: %s" % d["words"])
        L.append("- train: %s" % _fmt_stat(d["train_stats"]))
        if "validate_stats" in d and ref:
            v = d["validate_stats"]
            L.append("- validate: %s" % _fmt_stat(v))
            roles = pv.get("roles", list(CL.DEFAULT_ROLES))
            P, A, C = (ref["stats"][b] for b in (roles[1], roles[2], roles[0]))
            L.append("- ratios of validate median / P90 / mean: vs %s %s %s %s; vs %s %s %s %s; "
                     "vs %s %s %s %s" % tuple(
                         [x for b, r in ((roles[1], P), (roles[2], A), (roles[0], C))
                          for x in (b,) + tuple(_pct1(v[k], r[k]) for k in ("median", "p90", "mean"))]))
            if roles[1] != "political_v2":
                L.append("- skill gap (informational): validate median is %s of political_v2" % _pct1(
                    v["median"], ref["stats"]["political_v2"]["median"]))
            for name in dict.fromkeys(("political_v2", "aggressive_v4", roles[1], roles[2])):
                w = d["paired_vs_" + name]
                L.append("- paired vs %s on %d seeds: wins %d, ties %d, losses %d" % (
                    name, w["n"], w["wins"], w["ties"], w["losses"]))
        else:
            L.append("- validate: not run")
        L.append("")
    L += ["## 4. Classification (validate seeds; thresholds in classify.THRESH)", "", CL.render_md(rep["classification"]),
          "", "## 5. Ablation (train seeds, one lever neutralised at a time)", ""]
    if rep["ablation"]:
        L += ["| winner | objectives | lever | median delta | P90 delta | loss delta | base median |",
              "|---|---|---|---:|---:|---:|---:|"]
        for a in rep["ablation"]:
            L.append("| %s | %s | %s | %d | %d | %d | %d |" % (
                a["genome_id"], ",".join(a["objectives"]), a["lever"], a["median_delta"], a["p90_delta"],
                a["loss_delta"], a["base_median"]))
    else:
        L.append("Not run.")
    L += ["", "## 6. Behaviour summary per winner (validate seeds when run, else n/a; per-run averages)", ""]
    for o, d in rep["objectives"].items():
        if "behaviour_validate" not in d:
            L.append("- %s: n/a" % o)
            continue
        c, n = d["behaviour_validate"], d["validate_stats"]["n"]
        L.append("- %s: controlled firms at end %s; offices captured %s; PR %s, Quash %s, Subsidy %s, Reinforce %s "
                 "uses; divest %d bp; margin-call %d bp; max heat %s; final debt %s" % (
                     o, _avg2(c["ctrl_end"], n), _avg2(c["offices_captured"], n), _avg2(c["act_prSpin"], n),
                     _avg2(c["quash_uses"], n), _avg2(c["subsidy_uses"], n), _avg2(c["act_reinforce"], n),
                     d["validate_stats"]["divest_bp"], d["validate_stats"]["margin_bp"],
                     _avg2(c["max_heat"], n), _avg2(c["final_debt"], n)))
    L += ["", "## 7. Search trace summary", ""]
    for n in rep["trace_summary"]:
        L.append("- %s" % json.dumps(n, sort_keys=True))
    L += ["", "## 8. Preset reproduction check", ""]
    for r in rep["preset_reproduction"]:
        L.append("- %s vs %s on seeds %s: %s" % (r["preset"], r["bot"], r["seeds"], "exact" if r["exact"] else "DIFFERS"))
    L += ["", "## 9. Role-swap verdicts (informational; M6 not run)", ""]
    sw = rep["role_swap"]
    if sw is None:
        L.append("Not run.")
    else:
        L.append("Slots (safe, political, aggressive): %s" % ", ".join(sw["slots"]))
        L += ["", "| id | check | measured | threshold | result |", "|---|---|---|---|---|"]
        for r in sw["rows"]:
            L.append("| %s | %s | %s | %s | %s |" % (r["id"], r["check"], r["measured"], r["threshold"], r["result"]))
    L += ["", "## 10. Verdict", "", rep["verdict"], ""]
    return "\n".join(L)


def write_outputs(s, out, f_permille, smoke, probe=None):
    os.makedirs(out, exist_ok=True)
    rep = build_report(s, f_permille, smoke)
    train = seed_list(s.params["train"])
    wins = s.winners()
    winners = {o: {"genome": list(g), "genome_id": G.genome_id(g), "stage": stage,
                   "decoded": json.loads(json.dumps(G.decode(g)))} for o, (g, stage, _st) in wins.items()}
    winners["finalists"] = [{"genome": list(g), "genome_id": G.genome_id(g), "objectives": objs}
                            for g, objs in s.finalists]
    with open(os.path.join(out, "report.json"), "w", newline="\n") as f:
        f.write(json.dumps(rep, sort_keys=True, indent=1) + "\n")
    with open(os.path.join(out, "report.md"), "w", newline="\n") as f:
        f.write(render_md(rep))
    with open(os.path.join(out, "winners.json"), "w", newline="\n") as f:
        f.write(json.dumps(winners, sort_keys=True, indent=1) + "\n")
    with open(os.path.join(out, "trace.jsonl"), "w", newline="\n") as f:
        for t in s.trace:
            f.write(json.dumps(t, sort_keys=True) + "\n")
    timing = {"wall_ms": s.elapsed_ms(), "stage_wall_ms": s.stage_ms, "seed_games": s.budget.used,
              "jobs": E.resolve_jobs(s.jobs), "probe": probe, "train_seeds": seed_label(train)}
    with open(os.path.join(out, "timing.json"), "w", newline="\n") as f:
        f.write(json.dumps(timing, sort_keys=True, indent=1) + "\n")
    return rep


def load_warm(path):
    """Finalist genomes of a winners.json (the 'finalists' list), in file order, deduplicated."""
    with open(path) as f:
        obj = json.load(f)
    out = []
    for item in obj["finalists"]:
        g = G.validate(tuple(item["genome"]))
        if g not in out:
            out.append(g)
    return out


def run_search(out, smoke=False, budget=80000, max_wall_min=110, f_permille=None, search_seed=E.SEARCH_SEED,
               jobs=0, refs=DEFAULT_REFS, use_cache=True, cfg=DEFAULT, knob_diff=(), roles=CL.DEFAULT_ROLES,
               warm=()):
    probe = None
    if smoke:
        params, f_pm = dict(SMOKE), 1000
    else:
        if f_permille is None:
            probe = E.timing_probe(cfg=cfg)
            f_pm = probe["f_permille"]
        else:
            f_pm = f_permille
        params = scaled_params(f_pm)
    os.makedirs(out, exist_ok=True)
    cache = E.Cache(os.path.join(out, "cache.jsonl")) if use_cache else None
    s = Search(params, budget, max_wall_min, search_seed, jobs, cache, refs, cfg=cfg, roles=roles, warm=warm,
               knob_diff=knob_diff)
    s.run()
    return s, write_outputs(s, out, f_pm, smoke, probe)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", required=True)
    ap.add_argument("--budget", type=int, default=80000, help="seed-games (default 80000)")
    ap.add_argument("--max-wall-min", type=int, default=110)
    ap.add_argument("--scale", type=int, default=None, help="f in permille (1000 = 1); default from the timing probe")
    ap.add_argument("--search-seed", type=lambda x: int(x, 0), default=E.SEARCH_SEED)
    ap.add_argument("--smoke", action="store_true")
    ap.add_argument("--refs", default=DEFAULT_REFS)
    ap.add_argument("--jobs", type=int, default=0)
    ap.add_argument("--knob", action="append", default=[], metavar="name=value",
                    help="Config override (repeatable), built by montecarlo.build_config")
    ap.add_argument("--allow-nonlist", action="store_true", help="permit Config fields outside the 9.4 knob list")
    ap.add_argument("--warm", default=None, metavar="FILE",
                    help="winners.json whose finalists are added to stage A")
    ap.add_argument("--roles", default=",".join(CL.DEFAULT_ROLE_PRESETS), metavar="C,P,A",
                    help="role preset names (default %s)" % ",".join(CL.DEFAULT_ROLE_PRESETS))
    args = ap.parse_args(argv)
    try:
        cfg, diff = montecarlo.build_config(args.knob, args.allow_nonlist)
        roles = CL.parse_roles(args.roles)
    except (montecarlo.UsageError, ValueError) as e:
        ap.error(str(e))
    warm = load_warm(args.warm) if args.warm else ()
    s, rep = run_search(args.out, args.smoke, args.budget, args.max_wall_min, args.scale, args.search_seed,
                        args.jobs, args.refs, cfg=cfg, knob_diff=diff, roles=roles, warm=warm)
    print("seed-games used %d of %d; stop reason %s; wall %d ms" % (s.budget.used, s.budget.cap, s.stop_reason,
                                                                  s.elapsed_ms()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
