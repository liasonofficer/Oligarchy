"""Best-response harness tests (docs/plutocracy-best-response-plan.md section 8, BR1-BR3)."""
import os
import re

import pytest

from bestresponse import genome as G
from bestresponse import policy
from bots import BOTS, candidates, run_game
from engine import reduce
from rng import SplitMix64
from state import new_game, state_hash
from test_lint import lint_source

BR_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "bestresponse")


def _br_files():
    return sorted(f for f in os.listdir(BR_DIR) if f.endswith(".py"))


# ------------------------------------------------------------------ BR1: genome

GENE_SNAPSHOT = [
    ("targets", 10), ("slot_q0", 12), ("slot_q1", 12), ("slot_q2", 12), ("last_buy_q", 12),
    ("buy_heat_max", 9), ("rebuy", 2), ("seat3_mode", 2), ("minority", 2), ("reserve", 6),
    ("borrow_mode", 3), ("ltv_use_bp", 5), ("repay_from_q", 7),
    ("stance_early0", 3), ("stance_early1", 3), ("stance_early2", 3), ("stance_early3", 3),
    ("stance_late0", 3), ("stance_late1", 3), ("stance_late2", 3), ("stance_late3", 3),
    ("stance_switch_q", 13), ("stance_heat_cap", 6), ("office_plan", 11), ("lobby_mode", 7),
    ("lobby_pre_ctrl_cap", 2), ("lobby_until_q", 6), ("lobby_hold_seat", 2), ("retainer_mask", 8),
    ("reinforce_below", 5), ("audit_mode", 3), ("audit_heat_max", 4), ("quash_heat_min", 6),
    ("subsidy_heat_max", 5), ("subsidy_from_q", 5), ("pr_heat_min", 9), ("pr_heat_proj", 2),
    ("event_rule", 4), ("heat_price", 6), ("inf_price", 4), ("ap_priority", 4),
]


def test_genome_gene_snapshot():
    assert len(GENE_SNAPSHOT) == 41
    assert [(n, len(g)) for n, g in G.GENES] == GENE_SNAPSHOT
    assert G.N_GENES == 41


def test_genome_bounds():
    rng = SplitMix64(12345)
    g = G.sample(rng)
    for _ in range(2000):
        G.validate(g)
        G.decode(g)
        g = G.mutate(g, rng)
        G.validate(g)
        G.validate(G.sample(rng))
    for i in range(G.N_GENES):
        base = list(G.NEUTRAL)
        for bad in (-1, len(G.GRIDS[i])):
            base[i] = bad
            with pytest.raises(ValueError):
                G.validate(tuple(base))
            with pytest.raises(ValueError):
                G.decode(tuple(base))
    with pytest.raises(ValueError):
        G.validate(G.NEUTRAL[:-1])
    with pytest.raises(ValueError):
        G.validate(list(G.NEUTRAL))


def test_genome_presets_probes_ablations_valid():
    for g in list(G.PRESETS.values()) + list(G.PROBES.values()) + [G.NEUTRAL]:
        G.validate(g)
        G.decode(g)
    assert len(G.PROBES) == 9 and len(G.ABLATIONS) == 13
    for g in list(G.PRESETS.values()) + list(G.PROBES.values()):
        for fn in G.ABLATIONS.values():
            G.validate(fn(g))
    assert len({G.genome_id(g) for g in G.PRESETS.values()}) == 5
    for g in G.PRESETS.values():
        for nb in G.neighbours(g):
            G.validate(nb)


def test_genome_search_rng_reproducible():
    a, b = SplitMix64(0x42524F31), SplitMix64(0x42524F31)
    ga, gb = G.sample(a), G.sample(b)
    assert ga == gb
    for _ in range(20):
        ga, gb = G.mutate(ga, a), G.mutate(gb, b)
        assert ga == gb


# ------------------------------------------------------------------ BR1: presets

def test_political_v3_preset_exact():
    """FX3: the POLITICAL_V3 preset reproduces the scripted political_v3 bot bit-exactly (state_hash, seeds 1-20),
    also under the pre-PO-17 reinforce_gain=25 config (the default is now 10)."""
    import montecarlo
    cfg25, _ = montecarlo.build_config(["reinforce_gain=25"])
    bot = policy.make_bot(G.POLITICAL_V3)
    assert G.PRESET_BOT["POLITICAL_V3"] == "political_v3" and G.PRESETS_ALL["POLITICAL_V3"] == G.POLITICAL_V3
    assert "POLITICAL_V3" not in G.PRESETS                  # the frozen stage-A set is unchanged
    for cfg in (None, cfg25):
        for seed in range(1, 21):
            mine = run_game(seed, bot, cfg)[0]
            ref = run_game(seed, "political_v3", cfg)[0]
            assert state_hash(mine) == state_hash(ref), (cfg is not None, seed)


def test_political_v3_preset_is_the_selected_genome():
    d = G.decode(G.POLITICAL_V3)
    assert d["office_plan"] == (2,) and d["lobby_mode"] == 2000 and d["lobby_pre_ctrl_cap"] == 0
    assert (d["subsidy_heat_max"], d["subsidy_from_q"]) == (35, 1) and d["repay_from_q"] == 1
    assert (d["event_rule"], d["heat_price"], d["inf_price"]) == (3, 200, 1000)
    assert d["retainer_mask"] == 7 and d["reinforce_below"] == 60 and d["audit_mode"] == 0
    assert d["stance_early"] == (0, 0, 0, 0) and d["stance_late"] == (0, 0, 0, 0)

def test_aggressive_v5_preset_exact():
    """FX3b: the AGGRESSIVE_V5 preset reproduces the scripted aggressive_v5 bot bit-exactly (state_hash, seeds 1-20),
    under defaults (reinforce_gain=10) and under reinforce_gain=25."""
    import montecarlo
    cfg25, _ = montecarlo.build_config(["reinforce_gain=25"])
    bot = policy.make_bot(G.AGGRESSIVE_V5)
    assert G.PRESET_BOT["AGGRESSIVE_V5"] == "aggressive_v5" and G.PRESETS_ALL["AGGRESSIVE_V5"] == G.AGGRESSIVE_V5
    assert "AGGRESSIVE_V5" not in G.PRESETS                 # the frozen stage-A set is unchanged
    for cfg in (None, cfg25):
        for seed in range(1, 21):
            mine = run_game(seed, bot, cfg)[0]
            ref = run_game(seed, "aggressive_v5", cfg)[0]
            assert state_hash(mine) == state_hash(ref), (cfg is not None, seed)


def test_aggressive_v5_preset_is_the_dfbbc_derived_genome():
    d = G.decode(G.AGGRESSIVE_V5)
    assert d["targets"] == (1, 2) and d["rebuy"] == 1 and d["seat3_mode"] == 1 and d["last_buy_q"] == 11
    assert d["borrow_mode"] == 1 and d["repay_from_q"] == 13 and d["reserve"] == 3000
    assert d["stance_early"] == (0, 0, 0, 0) and d["stance_late"] == (2, 2, 2, 2) and d["stance_switch_q"] == 11
    assert d["office_plan"] == () and d["lobby_mode"] == 0 and d["retainer_mask"] == 0 and d["audit_mode"] == 0
    assert d["pr_heat_min"] == 55 and d["pr_heat_proj"] == 0
    assert d["event_rule"] == 1 and d["heat_price"] == 0 and d["inf_price"] == 0


@pytest.mark.parametrize("name", sorted(G.PRESETS))
def test_presets_exact(name):
    bot = policy.make_bot(G.PRESETS[name])
    for seed in range(1, 21):
        mine = run_game(seed, bot)[0]
        ref = run_game(seed, G.PRESET_BOT[name])[0]
        assert state_hash(mine) == state_hash(ref), (name, seed)


# ------------------------------------------------------------------ BR1: lint

def test_observation_lint():
    pat = re.compile(r"rng_state|\.deck\b|deck_pos|\.seed\b")
    for name in ("policy.py", "genome.py"):
        with open(os.path.join(BR_DIR, name)) as f:
            src = f.read()
        assert pat.search(src) is None, (name, pat.search(src))


def test_float_lint():
    for name in _br_files():
        with open(os.path.join(BR_DIR, name)) as f:
            src = f.read()
        assert lint_source(src, False) == [], name


# ------------------------------------------------------------------ BR1: candidate sanity

BANNED = {"malformedAction", "wrongPhase", "badFirm", "badOffice", "badStance", "badTarget"}


def _play_checked(seed, bot):
    s = new_game(seed)
    fin_actions = 0
    steps = 0
    while s.phase != "runOver":
        steps += 1
        assert steps < 3000
        chosen = None
        for a in candidates(s, bot):
            ns, evs = reduce(s, a)
            rej = [e[1] for e in evs if e[0] == "rejected"]
            for r in rej:
                assert r not in BANNED, (seed, bot.name, s.phase, a, r)
            if not rej and chosen is None:
                chosen = (a, ns)
        if chosen is None:
            chosen = ({"event": None, "finance": ("endFinance",), "actions": ("advance",)}[s.phase],)
            ns, evs = reduce(s, chosen[0])
            assert not any(e[0] == "rejected" for e in evs)
            chosen = (chosen[0], ns)
        a, s = chosen
        if a[0] in ("setStance", "setRetainer", "borrow", "repay"):
            fin_actions += 1
            assert fin_actions <= 16, (seed, bot.name)
        elif a[0] == "endFinance":
            fin_actions = 0
    assert s.phase == "runOver"
    return s


def test_candidates_sane():
    rng = SplitMix64(777)
    genomes = [G.sample(rng) for _ in range(50)] + list(G.PROBES.values())
    assert len(genomes) == 59
    for g in genomes:
        bot = policy.make_bot(g)
        for seed in (1, 2, 3):
            _play_checked(seed, bot)


def test_candidates_final_log_has_no_rejection():
    rng = SplitMix64(99)
    for g in [G.sample(rng) for _ in range(6)] + [G.PROBES["H7"], G.PROBES["H8"]]:
        bot = policy.make_bot(g)
        for seed in (1, 2):
            s, log = run_game(seed, bot)
            assert s.phase == "runOver"
            assert not [e for _a, evs in log for e in evs if e[0] == "rejected"]
            assert log[-1][1][-1][0] == "runOver"


def test_policy_has_no_hidden_state_dependence():
    """A game with the card order replaced after the fact is not needed: the policy source must not mention
    hidden fields (lint) and the Bot closure keeps no state across games."""
    bot = policy.make_bot(G.POLITICAL_V2)
    a = state_hash(run_game(5, bot)[0])
    b = state_hash(run_game(6, bot)[0])
    assert a == state_hash(run_game(5, bot)[0])
    assert b == state_hash(run_game(6, bot)[0])
    assert set(G.PRESET_BOT.values()) <= set(BOTS)


# ------------------------------------------------------------------ BR2: evaluator

from bestresponse import evaluate as E  # noqa: E402


def _three_genomes():
    rng = SplitMix64(2024)
    return [G.SENTINEL_F, G.POLITICAL_V2, G.sample(rng)]


def test_evaluate_jobs_identical():
    gs = _three_genomes()
    seeds = list(range(1, 13))
    a = E.evaluate_many(gs, seeds, jobs=1)
    b = E.evaluate_many(gs, seeds, jobs=4)
    assert a == b
    assert all(len(r) == len(E.REC_FIELDS) for rs in a for r in rs)


def test_evaluate_records_match_montecarlo_fields():
    import montecarlo
    montecarlo._CFG, montecarlo._FIRST_SEED = montecarlo.DEFAULT, None
    for seed in (1, 2, 3):
        ref, _h = montecarlo._run_one((seed, "sentinel_f"))
        mine = E.evaluate(G.SENTINEL_F, [seed])[0]
        assert mine[:E.N_BASE] == ref


def test_evaluate_cache_warm_equals_cold(tmp_path):
    gs = _three_genomes()
    seeds = list(range(1, 9))
    plain = E.evaluate_many(gs, seeds, jobs=1)
    path = str(tmp_path / "cache.jsonl")
    cold = E.Cache(path)
    r1 = E.evaluate_many(gs, seeds, jobs=1, cache=cold)
    assert cold.hits == 0 and cold.misses == 24
    warm = E.Cache(path)                       # reloaded from disk
    r2 = E.evaluate_many(gs, seeds, jobs=1, cache=warm)
    assert warm.hits == 24 and warm.misses == 0
    assert plain == r1 == r2
    # a partially warm cache (one new seed) still equals the uncached result
    part = E.Cache(path)
    r3 = E.evaluate_many(gs, seeds + [9], jobs=1, cache=part)
    assert part.hits == 24 and part.misses == 3
    assert r3 == E.evaluate_many(gs, seeds + [9], jobs=1)


def _hand(n, surv_n, indicted, bankrupt, median, p10, p90, mean):
    return {"n": n, "surv_n": surv_n, "indicted_n": indicted, "bankrupt_n": bankrupt, "median": median,
            "p10": p10, "p90": p90, "mean": mean, "max": p90}


def test_evaluate_fitness_integer_and_ordering():
    base = _hand(100, 100, 0, 0, 100, 50, 150, 90)
    for key, fn in E.fitness.items():
        t = fn(base)
        assert isinstance(t, tuple) and all(type(x) is int for x in t), key
    f = E.fitness
    # lexicographic ties
    assert f["max_median"](_hand(100, 100, 0, 0, 101, 0, 0, 0)) > f["max_median"](_hand(100, 100, 0, 0, 100, 999, 999, 999))
    assert f["max_median"](_hand(100, 100, 0, 0, 100, 51, 0, 0)) > f["max_median"](_hand(100, 100, 0, 0, 100, 50, 0, 0))
    assert f["max_p90"](_hand(100, 100, 0, 0, 5, 0, 11, 0)) > f["max_p90"](_hand(100, 100, 0, 0, 500, 0, 10, 0))
    assert f["max_mean"](_hand(100, 100, 0, 0, 5, 0, 0, 11)) > f["max_mean"](_hand(100, 100, 0, 0, 500, 0, 0, 10))
    # max_p10_safe: 2 of 100 losses feasible, 3 not; infeasible ranks below feasible whatever P10
    ok2 = _hand(100, 98, 1, 1, 100, 10, 0, 0)
    bad3 = _hand(100, 97, 2, 1, 100, 99999, 0, 0)
    assert f["max_p10_safe"](ok2)[0] == 1 and f["max_p10_safe"](bad3)[0] == 0
    assert f["max_p10_safe"](ok2) > f["max_p10_safe"](bad3)
    # max_lowloss: 1 of 100 feasible, 2 not
    ok1 = _hand(100, 99, 1, 0, 100, 0, 0, 0)
    bad2 = _hand(100, 98, 1, 1, 10 ** 6, 0, 0, 0)
    assert f["max_lowloss"](ok1)[0] == 1 and f["max_lowloss"](bad2)[0] == 0
    assert f["max_lowloss"](ok1) > f["max_lowloss"](bad2)
    # boundary counts scale with n (500 validate seeds: 5 losses ok, 6 not)
    assert f["max_lowloss"](_hand(500, 495, 5, 0, 1, 0, 0, 0))[0] == 1
    assert f["max_lowloss"](_hand(500, 494, 6, 0, 1, 0, 0, 0))[0] == 0
    assert f["max_p10_safe"](_hand(500, 490, 10, 0, 1, 0, 0, 0))[0] == 1
    assert f["max_p10_safe"](_hand(500, 489, 11, 0, 1, 0, 0, 0))[0] == 0


def test_evaluate_selection_seed_guards():
    for bad in ([201], [1, 2, 300], [0, 1], [1001, 1002], []):
        with pytest.raises(ValueError):
            E.check_selection_seeds(bad)
        with pytest.raises(ValueError):
            E.evaluate_select([G.SENTINEL_F], bad)
    assert E.check_selection_seeds(range(1, 201)) == list(range(1, 201))
    for bad in ([1000], [1, 1001], []):
        with pytest.raises(ValueError):
            E.check_validation_seeds(bad)
    assert E.evaluate_validate([G.SENTINEL_F], [1001])[0][0][0] == 1001


def test_evaluate_asserts_no_rejected_event(monkeypatch):
    def fake_run_game(seed, bot, cfg=None, on_step=None):
        s, log = run_game(seed, "sentinel_f")
        return s, log + [(("noop",), [("rejected", "wrongPhase")])]
    monkeypatch.setattr(E, "run_game", fake_run_game)
    with pytest.raises(AssertionError):
        E.evaluate(G.SENTINEL_F, [1])


def test_evaluate_behaviour_counters():
    recs = E.evaluate(G.POLITICAL_V2, list(range(1, 6)))
    sums = E.counter_sums(recs)
    assert sums["offices_captured"] > 0 and sums["act_lobby"] > 0
    assert sums["ap_actions"] == sum(sums["act_" + n] for n in E.AP_NAMES)
    cons = E.counter_sums(E.evaluate(G.SENTINEL_F, list(range(1, 6))))
    assert cons["act_lobby"] == 0 and cons["offices_captured"] == 0


def test_evaluate_timing_probe_shape():
    res = E.timing_probe(seeds=[1, 2])
    assert set(res["per_genome_us"]) == {"SENTINEL_F", "random0", "random1", "random2"}
    assert 0 < res["f_permille"] <= 1000 and res["c_us"] > 0


# ------------------------------------------------------------------ BR3: search driver

import json  # noqa: E402

from bestresponse import search as S  # noqa: E402


def _read(path):
    with open(path) as f:
        return f.read()


def test_search_rng_sequence_reproducible():
    a = S.stage_a_genomes(40, S.search_rng(E.SEARCH_SEED))
    b = S.stage_a_genomes(40, S.search_rng(E.SEARCH_SEED))
    assert a == b and len(a) == 40
    c = S.stage_a_genomes(40, S.search_rng(E.SEARCH_SEED + 1))
    assert a[:14] == c[:14] and a[14:] != c[14:]
    r1, r2 = S.search_rng(E.SEARCH_SEED), S.search_rng(E.SEARCH_SEED)
    g = G.POLITICAL_V2
    for _ in range(25):
        assert G.mutate(g, r1) == G.mutate(g, r2)


def test_search_stage_a_always_has_presets_and_probes():
    for n_a in (0, 5, 12, 14, 20):
        gs = S.stage_a_genomes(n_a, S.search_rng(1))
        assert gs[:5] == list(G.PRESETS.values()) and gs[5:14] == list(G.PROBES.values())
        assert len(gs) == max(14, n_a)
    assert len(set(S.stage_a_genomes(320, S.search_rng(1)))) == 320
    full = S.scaled_params(1000)
    assert (full["n_a"], full["gens"], full["polish_cap"], full["ablation_groups"]) == (320, 7, 82, 8)
    low = S.scaled_params(100)
    assert (low["n_a"], low["gens"], low["polish_cap"], low["ablation_groups"]) == (120, 4, 8, 4)


def _fake_stats(genome):
    """Deterministic synthetic stats: median depends on the genome sum, with plateaus (equal fitness)."""
    m = 1000 + (sum(genome) // 3) * 10        # // is fine in a test (the lint covers bestresponse/ only)
    return {"n": 100, "median": m, "p10": m // 2, "p90": m * 2, "mean": m, "max": m * 3, "surv_n": 100,
            "indicted_n": 0, "bankrupt_n": 0, "surv_bp": 10000}


def test_search_hill_climb_strict_and_never_worse():
    rng = S.search_rng(5)
    start = G.POLITICAL_V2
    calls = []

    def ev(gs):
        calls.append(len(gs))
        return [_fake_stats(g) for g in gs]

    res = S.hill_climb(start, "max_median", ev, rng, 6)
    fit = E.fitness["max_median"]
    assert fit(res["stats"]) >= fit(_fake_stats(start))
    prev = fit(_fake_stats(start))
    for h in res["history"]:
        assert tuple(h["before"]) == prev
        if h["accepted"]:
            assert tuple(h["after"]) > tuple(h["before"])
        else:
            assert h["after"] == h["before"]
        prev = tuple(h["after"])
    assert calls[0] == 1 and all(c == 8 for c in calls[1:])
    # nothing improves: the start comes back unchanged and the climb stops after 2 flat generations
    flat = S.hill_climb(start, "max_median", lambda gs: [_fake_stats(start) for _ in gs], S.search_rng(5), 6)
    assert flat["genome"] == start and flat["stop"] == "streak" and len(flat["history"]) == 2
    # a truncated evaluation (budget) ends the climb
    cut = S.hill_climb(start, "max_median", lambda gs: [_fake_stats(g) for g in gs[:3]] if len(gs) > 1 else
                       [_fake_stats(g) for g in gs], S.search_rng(5), 6)
    assert cut["stop"] == "budget"


def test_search_budget_class():
    b = S.Budget(10)
    assert b.fits(10) and not b.fits(11)
    b.take(7)
    assert not b.fits(4)
    with pytest.raises(AssertionError):
        b.take(4)


def test_search_budget_never_exceeded_and_truncates_in_order(tmp_path):
    cache = str(tmp_path / "shared_cache.jsonl")
    for cap in (0, 20, 24, 112, 300, 610):
        out = tmp_path / ("b%d" % cap)
        out.mkdir()
        s = S.Search(dict(S.SMOKE), budget=cap, max_wall_min=110, jobs=4, cache=E.Cache(cache))
        s.run()
        rep = S.write_outputs(s, str(out), 1000, True)
        assert s.budget.used <= cap, cap
        assert rep["provenance"]["seed_games_used"] == s.budget.used
        assert (out / "report.json").exists() and (out / "winners.json").exists()
        if cap < 608:
            assert s.stop_reason == "budget", cap
        ids = [t["genome"] for t in s.trace if t["stage"] == "A"]
        order = [G.genome_id(g) for g in list(G.PRESETS.values()) + list(G.PROBES.values())]
        assert ids == order[:len(ids)]
        if cap in (20, 24):
            assert len(ids) == tmp_cap_games(cap)


def tmp_cap_games(cap):
    return cap // 8        # 8 screen seeds per genome, fixed-order prefix


def test_search_wall_zero_stops_at_first_boundary_and_writes_report(tmp_path):
    s, rep = S.run_search(str(tmp_path), smoke=True, max_wall_min=0, jobs=4)
    assert s.stop_reason == "wall"
    assert rep["provenance"]["stop_reason"] == "wall"
    assert [n["stage"] for n in s.stage_notes] == ["A"]
    for name in ("report.json", "report.md", "winners.json", "trace.jsonl", "timing.json", "cache.jsonl"):
        assert (tmp_path / name).exists(), name
    assert json.loads(_read(str(tmp_path / "report.json")))["provenance"]["stop_reason"] == "wall"
    assert set(json.loads(_read(str(tmp_path / "winners.json")))) >= set(E.OBJECTIVES)


def test_search_seeds_above_200_never_evaluated(tmp_path, monkeypatch):
    seen = []
    real = E.evaluate_many

    def spy(genomes, seeds, jobs=1, cache=None, cfg=E.DEFAULT):
        seen.extend(seeds)
        return real(genomes, seeds, jobs, cache, cfg)

    monkeypatch.setattr(E, "evaluate_many", spy)
    s, rep = S.run_search(str(tmp_path), smoke=True, jobs=4)
    # every seed is a selection seed (<= 200) or a held-out validation seed (>= 1001): nothing in between
    assert seen and all(x <= 200 or x >= 1001 for x in seen)
    assert rep["provenance"]["max_selection_seed"] <= 200 and rep["provenance"]["min_validation_seed"] >= 1001
    for t in s.trace:                      # only stage D evaluates validation seeds; every other stage <= 200
        hi = int(t["seeds"].split("-")[1])
        assert (hi >= 1001) == (t["stage"] == "D"), t
    for f in (1000, 500, 100):
        p = S.scaled_params(f)
        for key in ("screen", "refine", "train"):
            assert p[key][1] <= 200
    with pytest.raises(ValueError):
        S.Search(dict(S.SMOKE, train=(1, 201))).ev("B", [G.SENTINEL_F], S.seed_list((1, 201)))


def test_search_smoke_is_reproducible(tmp_path):
    a, b = tmp_path / "a", tmp_path / "b"
    S.run_search(str(a), smoke=True, jobs=4)
    S.run_search(str(b), smoke=True, jobs=4)
    for name in ("report.json", "winners.json", "report.md", "trace.jsonl"):
        assert _read(str(a / name)) == _read(str(b / name)), name
    rep = json.loads(_read(str(a / "report.json")))
    assert all(r["exact"] for r in rep["preset_reproduction"])
    assert rep["provenance"]["seed_games_used"] <= 80000


# ------------------------------------------------------------------ BR4: classifier

from bestresponse import classify as CL  # noqa: E402


def mk(n=1000, loss=0, **kw):
    """Hand-built bot_stats-shaped dict: a tame default that triggers nothing against REFS."""
    st = {"n": n, "mean": 90000, "median": 90000, "p10": 60000, "p90": 100000, "max": 110000,
          "surv_n": n - loss, "indicted_n": loss, "bankrupt_n": 0, "divest_bp": 0, "margin_bp": 0,
          "surv_bp": (n - loss) * 10000 // n}
    st.update(kw)
    return st


OLD_ROLES = ("conservative", "political_v2", "aggressive_v4")     # fixtures below are keyed by the PO-12 trio; the
                                                               # classifier default is now political_v3/aggressive_v5 (PO decision 17)


def refs_fixture():
    return {"political_v2": mk(median=100000, p90=120000, p10=90000, mean=110000, max=140000),
            "aggressive_v4": mk(loss=50, median=80000, p90=100000, p10=50000, mean=80000, max=150000,
                                divest_bp=8000),
            "conservative": mk(median=70000, p90=75000, p10=70000, mean=70000, max=80000)}


SANE = {"winner_train_median": 200000, "p_train_median": 100000, "sentinel_f_train_median": 110000,
        "presets_ok": True, "refs_ok": True}
BEH_OK = {"n": 1000, "no_office_n": 0, "ap_median": 10}


def run_cls(val, train=None, beh=BEH_OK, winner_of=("max_median",), sanity=SANE, ablation=None, refs=None,
            thresholds=CL.THRESH):
    f = {"id": "g", "winner_of": list(winner_of), "train": train or val, "val": val, "behaviour": beh}
    return CL.classify([f], refs or refs_fixture(), sanity, ablation, thresholds, roles=OLD_ROLES)


def fired(res, rid):
    return any(r["id"] == rid and r["triggered"] for r in res["rows"])


def test_classify_tame_finalist_is_green():
    res = run_cls(mk())
    assert res["verdict"] == "GREEN" and res["ids"] == [] and res["line"] == "BR01: GREEN (none)"


def test_classify_r09_sentinel_f_calibration():
    # r09 rows (spec 9.5), n = 1000, survival 99.7% (3 losses). Section 6 asks for AMBER (AMB-1); the
    # shipped threshold (AMB-1 at 103%) does NOT fire because sentinel_f is only +1.47% above Political.
    # Not RED is what holds; AMB-1 would need amb1_pct <= 101. Flagged to the planner in the BR4 report.
    refs = {"political_v2": mk(mean=127633, median=129223, p10=116430, p90=137453, max=146542),
            "aggressive_v4": mk(loss=50, mean=94376, median=98074, p10=76181, p90=115412, max=167169,
                                divest_bp=8460),
            "conservative": mk(mean=94409, median=95027, p10=90794, p90=97080, max=99020)}
    sf = mk(loss=3, mean=122079, median=131129, p10=75979, p90=150823, max=160506, divest_bp=5140)
    res = run_cls(sf, refs=refs)
    assert not any(i.startswith("RED") for i in res["ids"]) and res["verdict"] != "RED"
    assert not fired(res, "AMB-1") and res["verdict"] == "GREEN"
    loose = dict(CL.THRESH, amb1_pct=101)
    res = run_cls(sf, refs=refs, thresholds=loose)
    assert res["verdict"] == "AMBER" and res["ids"] == ["AMB-1"]


def test_classify_red1_boundaries():
    assert fired(run_cls(mk(surv_n=980, indicted_n=20, median=110000)), "RED-1")
    assert not fired(run_cls(mk(surv_n=980, indicted_n=20, median=109999)), "RED-1")
    assert not fired(run_cls(mk(surv_n=979, indicted_n=21, median=110000)), "RED-1")


def test_classify_red2_boundaries():
    ok = dict(median=105000, p90=126000, p10=90000)
    assert fired(run_cls(mk(loss=10, **ok)), "RED-2")
    assert not fired(run_cls(mk(loss=11, **ok)), "RED-2")
    for k, v in (("median", 104999), ("p90", 125999), ("p10", 89999)):
        assert not fired(run_cls(mk(loss=10, **dict(ok, **{k: v}))), "RED-2"), k


def test_classify_red3_boundaries():
    for k, edge in (("p10", 100000), ("p90", 138000), ("mean", 126500)):
        assert fired(run_cls(mk(loss=10, **{k: edge})), "RED-3"), k
        assert not fired(run_cls(mk(loss=10, **{k: edge - 1})), "RED-3"), k
        assert not fired(run_cls(mk(loss=11, **{k: edge})), "RED-3"), k


def test_classify_red4_boundaries():
    ok = dict(p10=70000, max=150000, median=80000, divest_bp=1999)
    assert fired(run_cls(mk(loss=10, **ok)), "RED-4")
    assert not fired(run_cls(mk(loss=11, **ok)), "RED-4")
    for k, v in (("p10", 69999), ("max", 149999), ("median", 79999), ("divest_bp", 2000)):
        assert not fired(run_cls(mk(loss=10, **dict(ok, **{k: v}))), "RED-4"), k


def test_classify_amb1_boundaries():
    assert fired(run_cls(mk(surv_n=980, indicted_n=20, median=103000)), "AMB-1")
    assert not fired(run_cls(mk(surv_n=980, indicted_n=20, median=102999)), "AMB-1")
    assert not fired(run_cls(mk(surv_n=979, indicted_n=21, median=103000)), "AMB-1")


def test_classify_amb2_boundaries():
    assert fired(run_cls(mk(), beh={"n": 1000, "no_office_n": 500, "ap_median": 10}), "AMB-2")
    assert not fired(run_cls(mk(), beh={"n": 1000, "no_office_n": 499, "ap_median": 10}), "AMB-2")
    assert fired(run_cls(mk(), beh={"n": 1000, "no_office_n": 0, "ap_median": 4}), "AMB-2")
    assert not fired(run_cls(mk(), beh={"n": 1000, "no_office_n": 0, "ap_median": 5}), "AMB-2")
    # only the max_median winner is judged
    assert not fired(run_cls(mk(), beh={"n": 1000, "no_office_n": 900, "ap_median": 1}, winner_of=("max_p90",)),
                     "AMB-2")


def test_classify_amb3_boundaries():
    def ab(base, abl):
        return [{"genome_id": "g", "lever": "pr", "base_median": base, "abl_median": abl}]
    assert fired(run_cls(mk(), ablation=ab(100000, 90000)), "AMB-3")
    assert not fired(run_cls(mk(), ablation=ab(100000, 90001)), "AMB-3")
    assert not fired(run_cls(mk(), ablation=ab(100000, 120000)), "AMB-3")      # an ablation that helps is no drop


def test_classify_amb4_boundaries():
    ok = dict(median=84000, p90=105000, max=157500, divest_bp=2000)
    assert fired(run_cls(mk(loss=50, **ok)), "AMB-4")
    assert not fired(run_cls(mk(loss=51, **ok)), "AMB-4")
    for k, v in (("median", 83999), ("p90", 104999), ("max", 157499), ("divest_bp", 1999)):
        assert not fired(run_cls(mk(loss=50, **dict(ok, **{k: v}))), "AMB-4"), k


def test_classify_amb5_boundaries():
    train = mk(median=100000)
    assert not fired(run_cls(mk(median=105000), train=train), "AMB-5")     # exactly 5%: not "> 5%"
    assert fired(run_cls(mk(median=105001), train=train), "AMB-5")
    assert not fired(run_cls(mk(median=95000), train=train), "AMB-5")
    assert fired(run_cls(mk(median=94999), train=train), "AMB-5")


def test_classify_inconclusive_overrides():
    red = mk(median=150000, p90=160000, p10=120000, mean=140000, max=160000)
    assert run_cls(red)["verdict"] == "RED"
    low = run_cls(red, sanity=dict(SANE, winner_train_median=109999))      # below max(P, sentinel_f) = 110000
    assert low["verdict"] == "INCONCLUSIVE" and "INC-1" in low["ids"] and "RED-1" in low["ids"]
    assert run_cls(red, sanity=dict(SANE, winner_train_median=110000))["verdict"] == "RED"
    assert fired(run_cls(mk(), sanity=dict(SANE, presets_ok=False)), "INC-2")
    assert fired(run_cls(mk(), sanity=dict(SANE, refs_ok=False)), "INC-4")
    assert fired(run_cls(mk(), sanity=dict(SANE, winner_train_median=None)), "INC-1")
    none = CL.classify([], refs_fixture(), SANE, [], roles=OLD_ROLES)
    assert none["verdict"] == "INCONCLUSIVE" and none["ids"] == ["INC-3"]
    assert none["line"] == "BR01: INCONCLUSIVE (INC-3)"


def test_classify_verdict_priority_and_line():
    amber = run_cls(mk(surv_n=980, indicted_n=20, median=103000, p10=50000, p90=100000, mean=90000))
    assert amber["verdict"] == "AMBER" and amber["line"] == "BR01: AMBER (AMB-1)"
    red = run_cls(mk(median=110000))
    assert red["verdict"] == "RED" and red["line"].startswith("BR01: RED (RED-1")
    assert red["ids"] == [i for i in CL.RED_IDS + CL.AMB_IDS + CL.INC_IDS if i in red["ids"]]


def test_classify_rendering_deterministic():
    a = run_cls(mk(median=120000, p10=95000, p90=130000, mean=120000), ablation=[
        {"genome_id": "g", "lever": "pr", "base_median": 100, "abl_median": 80}])
    b = run_cls(mk(median=120000, p10=95000, p90=130000, mean=120000), ablation=[
        {"genome_id": "g", "lever": "pr", "base_median": 100, "abl_median": 80}])
    assert CL.render_md(a) == CL.render_md(b) and CL.render_json(a) == CL.render_json(b)
    assert json.loads(CL.render_json(a))["line"] == a["line"]
    assert CL.render_md(a).count("\n") == len(a["rows"]) + 1


def test_classify_float_free_thresholds():
    assert all(isinstance(v, int) for v in CL.THRESH.values())


# ------------------------------------------------------------------ BR4: stages D/E, report, ablation

OUT_FILES = ("report.json", "report.md", "winners.json", "trace.jsonl", "cache.jsonl")     # timing.json has wall time


def test_br4_smoke_all_outputs_byte_identical(tmp_path):
    a, b = tmp_path / "a", tmp_path / "b"
    sa, ra = S.run_search(str(a), smoke=True, jobs=4)
    S.run_search(str(b), smoke=True, jobs=4)
    for name in OUT_FILES:
        assert _read(str(a / name)) == _read(str(b / name)), name
    assert [n["stage"] for n in sa.stage_notes][-3:] == ["B2", "D", "E"]
    md = _read(str(a / "report.md"))
    for k in range(1, 11):
        assert re.search(r"^## %d[.-]" % k, md, re.M) or ("## 4-6" in md), k
    assert md.rstrip("\n").endswith(ra["verdict"]) and ra["verdict"].startswith("BR01: ")
    assert ra["classification"]["verdict"] in ("RED", "AMBER", "GREEN", "INCONCLUSIVE")
    assert ra["role_swap"] is not None and ra["ablation"]
    assert ra["provenance"]["min_validation_seed"] >= 1001 and ra["provenance"]["max_selection_seed"] <= 200
    assert all(f["validate_stats"]["n"] == 16 for f in ra["finalists"])


def test_br4_replay_reproduces_validate_stats(tmp_path):
    s, rep = S.run_search(str(tmp_path), smoke=True, jobs=4)
    seeds = list(range(1001, 1017))
    for o in ("max_median", "max_p90"):
        g = E.load_genome("%s#%s" % (tmp_path / "winners.json", o))
        assert E.final_hash(g, 1001)                       # replays through the same policy
        st = E.stats(E.evaluate(g, seeds, jobs=2))
        want = rep["objectives"][o]["validate_stats"]
        assert {k: st[k] for k in S.SHOW} == want


def test_br4_validation_uses_parallel_workers(tmp_path, monkeypatch):
    import multiprocessing
    cpus = multiprocessing.cpu_count()
    calls = []
    real = E._map

    def spy(fn, items, jobs):
        calls.append((len(items), jobs))
        return real(fn, items, jobs)

    monkeypatch.setattr(E, "_map", spy)
    seen = []
    real_val = E.evaluate_validate

    def spy_val(genomes, seeds, jobs=1, cache=None, cfg=E.DEFAULT):
        seen.append((len(genomes), len(seeds), jobs))
        return real_val(genomes, seeds, jobs, cache, cfg)

    monkeypatch.setattr(E, "evaluate_validate", spy_val)
    S.run_search(str(tmp_path), smoke=True, jobs=0)       # jobs=0 means every CPU
    assert seen and all(j == 0 for _g, _n, j in seen)
    assert all(j == cpus for n, j in calls if n >= 4)
    assert any(j == cpus for n, j in calls if n >= 4) and (cpus == 1 or max(j for _n, j in calls) > 1)


def test_br4_budget_covers_validate_and_ablation(tmp_path):
    s, rep = S.run_search(str(tmp_path / "full"), smoke=True, jobs=4)
    used = s.budget.used
    for cap in (used - 1, used):
        s2, rep2 = S.run_search(str(tmp_path / ("c%d" % cap)), smoke=True, jobs=4, budget=cap)
        assert s2.budget.used <= cap
        assert rep2["verdict"].startswith("BR01: ")
    s3, rep3 = S.run_search(str(tmp_path / "tiny"), smoke=True, jobs=4, budget=100)
    assert rep3["classification"]["verdict"] == "INCONCLUSIVE" and "INC-3" in rep3["classification"]["ids"]


def test_br4_wall_zero_reports_inconclusive(tmp_path):
    s, rep = S.run_search(str(tmp_path), smoke=True, max_wall_min=0, jobs=4)
    assert rep["verdict"].startswith("BR01: INCONCLUSIVE") and "## 10. Verdict" in _read(str(tmp_path / "report.md"))


RICH = G.from_values(G.POLITICAL_V2, borrow_mode=2, ltv_use_bp=7000, seat3_mode=1, targets=(1, 2), slot_q=(1, 2, 3), repay_from_q=4,
                     stance_late=(1, 1, 1, 1), stance_switch_q=6, audit_mode=1, audit_heat_max=50,
                     quash_heat_min=40, subsidy_heat_max=65, subsidy_from_q=6, pr_heat_min=30, event_rule=1)
LEVER_GENES = {
    "extra_takeovers": {"targets"}, "seat3": {"seat3_mode"}, "borrowing": {"borrow_mode"},
    "repay": {"repay_from_q"},
    "stance": {"stance_early0", "stance_early1", "stance_early2", "stance_early3", "stance_late0", "stance_late1",
               "stance_late2", "stance_late3"},
    "offices": {"office_plan", "lobby_mode", "retainer_mask", "reinforce_below", "audit_mode", "quash_heat_min",
                "subsidy_heat_max"},
    "retainers": {"retainer_mask"}, "reinforce": {"reinforce_below"}, "audit": {"audit_mode"},
    "quash": {"quash_heat_min"}, "subsidy": {"subsidy_heat_max"}, "pr": {"pr_heat_min"},
    "event_rule": {"event_rule"},
}
LEVER_ZERO = {   # the behaviour counter that must vanish when the lever is neutralised
    "borrowing": "act_borrow", "repay": "act_repay", "stance": "act_setStance", "retainers": "act_setRetainer",
    "reinforce": "act_reinforce", "audit": "audit_uses", "quash": "quash_uses", "subsidy": "subsidy_uses",
    "pr": "act_prSpin", "offices": "offices_captured",
}


LEVER_BASE = {     # a genome that actually exercises the lever (counter > 0 on seeds 1-8)
    "borrowing": G.SENTINEL_F,
    "repay": G.from_values(G.SENTINEL_F, repay_from_q=1),
    "stance": G.from_values(G.SENTINEL_F, stance_late=(1, 1, 1, 1), stance_switch_q=6),
    "retainers": G.POLITICAL_V2, "reinforce": G.POLITICAL_V2, "offices": G.POLITICAL_V2,
    "subsidy": G.POLITICAL_V2,
    "audit": G.from_values(G.POLITICAL_V2, audit_mode=2, audit_heat_max=50, ap_priority=3, pr_heat_min=101,
                           quash_heat_min=101),
    "pr": G.from_values(G.POLITICAL_V2, pr_heat_min=30, ap_priority=3, stance_late=(2, 2, 2, 2), stance_switch_q=3),
}


def test_br4_ablation_changes_only_its_lever_and_removes_behaviour():
    assert set(LEVER_GENES) == set(G.ABLATIONS) == set(S.LEVER_USED)
    seeds = list(range(1, 9))
    for lever, fn in G.ABLATIONS.items():            # gene-level: only the lever's own genes, and idempotent
        ab = fn(RICH)
        changed = {G.NAMES[i] for i in range(G.N_GENES) if ab[i] != RICH[i]}
        assert changed <= LEVER_GENES[lever], (lever, changed)
        assert fn(ab) == ab, lever
    # behaviour-level: the lever's counter is positive before and zero after
    for lever, g in LEVER_BASE.items():
        c = LEVER_ZERO[lever]
        before = E.counter_sums(E.evaluate(g, seeds, jobs=4))
        assert before[c] > 0, "base genome must exercise %s (otherwise the test is vacuous)" % lever
        assert S.LEVER_USED[lever](g, before), lever
        ab = G.ABLATIONS[lever](g)
        assert ab != g, lever
        after = E.counter_sums(E.evaluate(ab, seeds, jobs=4))
        assert after[c] == 0, (lever, after[c])
        assert not S.LEVER_USED[lever](ab, after) or lever == "event_rule", lever
    # quash never fires in these seeds (the base games end in indictment first); only the gene effect is checked
    quash = G.from_values(G.POLITICAL_V2, quash_heat_min=40)
    assert G.decode(G.ABLATIONS["quash"](quash))["quash_heat_min"] == 101
    assert G.decode(G.ABLATIONS["extra_takeovers"](RICH))["targets"] == (1,)
    assert G.decode(G.ABLATIONS["seat3"](RICH))["seat3_mode"] == 0
    assert G.decode(G.ABLATIONS["event_rule"](RICH))["event_rule"] == 0
    assert G.decode(G.ABLATIONS["stance"](RICH))["stance_late"] == (0, 0, 0, 0)


def test_br4_stage_e_only_ablates_used_levers(tmp_path):
    s, rep = S.run_search(str(tmp_path), smoke=True, jobs=4)
    winners = {G.genome_id(g): g for g, _o in s.winner_genomes()}
    per = {}
    for row in rep["ablation"]:
        g = winners[row["genome_id"]]
        assert row["ablated_genome_id"] == G.genome_id(G.ABLATIONS[row["lever"]](g))
        assert row["ablated_genome_id"] != row["genome_id"]
        counters = s.get(g, S.seed_list(S.SMOKE["train"]))["counters"]
        assert S.LEVER_USED[row["lever"]](g, counters), row["lever"]
        assert row["median_delta"] == row["abl_median"] - row["base_median"]
        per[row["genome_id"]] = per.get(row["genome_id"], 0) + 1
        for key in ("train",):
            assert S.seed_list(S.SMOKE[key])[-1] <= 200
    assert per and max(per.values()) <= S.SMOKE["ablation_groups"]
    # every ablation evaluation used the train seeds only
    assert all(t["seeds"] == "1-16" for t in s.trace if t["stage"] == "E")


# ---------------------------------------------------------------- FX2: knobs, --warm, --roles

import montecarlo  # noqa: E402


def test_fx2_evaluate_cfg_is_applied_and_hashed():
    g = G.POLITICAL_V2
    cfg25, _ = montecarlo.build_config(["reinforce_gain=25"])           # non-default since PO decision 17 (default is 10)
    assert E.cfg_hash(cfg25) != E.cfg_hash(E.DEFAULT)
    gx = G.from_values(G.POLITICAL_V2, retainer_mask=7, reinforce_below=60)
    seeds = list(range(1, 9))
    d0 = [r[1] for r in E.evaluate(gx, seeds, jobs=1, cfg=E.DEFAULT)]
    d10, _ = montecarlo.build_config(["reinforce_gain=10"])
    assert [r[1] for r in E.evaluate(gx, seeds, jobs=1, cfg=d10)] == d0       # explicit default == default
    # POLITICAL_V2 only reinforces when Loyalty < 60: unchanged by the knob
    assert [r[1] for r in E.evaluate(g, seeds, jobs=1, cfg=cfg25)] == [r[1] for r in E.evaluate(g, seeds, jobs=1)]


def test_fx2_evaluate_cli_knob_flag(capsys):
    argv = ["--preset", "CONSERVATIVE", "--seeds", "1-4", "--jobs", "1"]
    assert E.main(argv) == 0
    base = json.loads(capsys.readouterr().out)
    assert E.main(argv + ["--knob", "reinforce_gain=10"]) == 0
    same = json.loads(capsys.readouterr().out)
    assert same["stats"] == base["stats"] and same["cfg_hash"] == base["cfg_hash"] and same["knobs"] == []
    assert E.main(argv + ["--knob", "reinforce_gain=25", "--knob", "reinforce_cost=12000"]) == 0
    k = json.loads(capsys.readouterr().out)
    assert k["cfg_hash"] != base["cfg_hash"] and len(k["knobs"]) == 2
    assert k["stats"] == base["stats"]            # CONSERVATIVE never reinforces: records identical
    with pytest.raises(SystemExit):
        E.main(argv + ["--knob", "reinforce_gain=99"])


def test_fx2_parse_roles():
    assert CL.parse_roles("CONSERVATIVE,POLITICAL_V3,AGGRESSIVE_V5") == CL.DEFAULT_ROLES
    assert CL.DEFAULT_ROLES == ("conservative", "political_v3", "aggressive_v5")
    assert CL.parse_roles("CONSERVATIVE,POLITICAL_V2,AGGRESSIVE_V4") == ("conservative", "political_v2", "aggressive_v4")
    assert CL.parse_roles("conservative, sentinel_f ,AGGRESSIVE_V4") == ("conservative", "sentinel_f", "aggressive_v4")
    for bad in ("CONSERVATIVE,POLITICAL_V2", "A,B,C", ""):
        with pytest.raises(ValueError):
            CL.parse_roles(bad)


def test_fx2_classify_roles_pick_the_right_reference():
    refs = refs_fixture()
    refs["sentinel_f"] = mk(median=104000, p90=125000, p10=95000, mean=112000, max=145000)
    val = mk(median=111000, p90=130000, p10=95000, mean=115000, max=150000)
    default = run_cls(val, refs=refs)
    assert fired(default, "RED-1")                       # 111000 >= 110% of political_v2 (100000)
    role = CL.classify([{"id": "g", "winner_of": [], "train": val, "val": val}], refs, SANE,
                       roles=("conservative", "sentinel_f", "aggressive_v4"))
    assert not fired(role, "RED-1") and fired(role, "AMB-1")          # 106.7% of the new P: AMBER (>= 103%), not RED
    assert role["rows"][0]["measured"].endswith("P_med=104000")


def test_fx2_search_warm_and_knob_smoke(tmp_path):
    warm_file = tmp_path / "w.json"
    g1, g2 = G.from_values(G.SENTINEL_F, reserve=1000), G.from_values(G.SENTINEL_F, reserve=5000)
    warm_file.write_text(json.dumps({"finalists": [{"genome": list(g1)}, {"genome": list(g2)}, {"genome": list(g1)}]}))
    warm = S.load_warm(str(warm_file))
    assert warm == [g1, g2]
    cfg, diff = montecarlo.build_config(["reinforce_gain=25"])
    s, rep = S.run_search(str(tmp_path / "o"), smoke=True, jobs=1, cfg=cfg, knob_diff=diff, warm=warm)
    ids = [t["genome"] for t in s.trace if t["stage"] == "A"]
    assert G.genome_id(g1) in ids and G.genome_id(g2) in ids
    assert ids.index(G.genome_id(g1)) >= S.N_FIXED
    pv = rep["provenance"]
    assert pv["knobs"] == [["reinforce_gain", "25"]] and pv["cfg_hash"] == E.cfg_hash(cfg)
    assert pv["warm_genomes"] == [G.genome_id(g1), G.genome_id(g2)]
    assert "roles" not in pv


def test_fx2_search_defaults_add_no_provenance_keys(tmp_path):
    s, rep = S.run_search(str(tmp_path), smoke=True, jobs=1)
    assert not ({"knobs", "roles", "warm_genomes"} & set(rep["provenance"]))
    assert rep["provenance"]["cfg_hash"] == E.cfg_hash(E.DEFAULT)
