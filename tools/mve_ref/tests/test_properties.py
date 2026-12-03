"""Property tests P1-P7 (spec 9.2) over random-play games. P8 (cross-language parity) is out of scope.

Number of games: env MVE_PROP_GAMES (default 10000). Every game is played once (in worker processes);
each test_P* then asserts that no game violated its property.
"""
import json
import multiprocessing
import os

import pytest

import engine
from engine import reduce, replay
from heat import final_score, position_score
from randplay import RandomPlayer
from rng import SplitMix64, shuffle12
from settlement import d_max
from state import state_hash
from spec_v2 import new_game
from config import SPEC_V2

N_GAMES = int(os.environ.get("MVE_PROP_GAMES", "10000"))
STEP_CAP = 1500
MAX_MSGS = 5


def _seeds(n):
    meta = SplitMix64(20240607)
    return [(meta.next(), meta.next()) for _ in range(n)]


def _loop_iters(evs):
    return sum(1 for e in evs if e[0] in ("marginCallSweep", "marginCallSold"))


def play_checked(args):
    """Play one random game, checking P1-P7. Returns (violations dict, stats dict)."""
    idx, game_seed, pseed = args
    viol = {}

    def bad(prop, msg):
        viol.setdefault(prop, []).append("game %d seed %d: %s" % (idx, game_seed, msg))

    s = new_game(game_seed)
    player = RandomPlayer(pseed)
    snap_at = SplitMix64(game_seed ^ pseed).bounded(120)
    snap_hash = None
    actions = []
    per_q = {}
    stats = {"rejected": 0, "divest": 0, "sales": 0, "indicted": 0, "bankrupt": 0, "won": 0,
             "max_loop": 0, "max_q_actions": 0, "steps": 0, "seats3": 0}
    steps = 0
    while s.phase != "runOver":
        if steps >= STEP_CAP:
            bad("P6", "step cap reached (no termination)")
            break
        if steps == snap_at:
            snap_hash = state_hash(s)
        a = player.choose(s)
        actions.append(a)
        steps += 1
        ns, evs = reduce(s, a)
        rejected = any(e[0] == "rejected" for e in evs)
        if rejected:
            stats["rejected"] += 1
            if state_hash(ns) != state_hash(s):
                bad("P7", "rejected action %r changed the state" % (a,))
            if ns.phase != s.phase:
                bad("P7", "rejected action %r changed the phase" % (a,))
        else:
            qcur = max(s.q, 1)
            per_q[qcur] = per_q.get(qcur, 0) + 1
            name = a[0]
            # P5: seats move by at most +1, only through buySeat; they only fall in advance/endActions.
            for i in range(4):
                d = ns.firms[i].seats - s.firms[i].seats
                if name == "buySeat" and i == a[1]:
                    if d != 1:
                        bad("P5", "buySeat %d changed seats by %d" % (i, d))
                elif name in ("advance", "endActions"):
                    if d > 0:
                        bad("P5", "seats rose during auto phases (firm %d)" % i)
                elif d != 0:
                    bad("P5", "action %r changed seats of firm %d" % (a, i))
            if name == "setStance" and s.firms[a[1]].seats < 2:
                bad("P5", "stance set on an uncontrolled firm")
            if name in ("advance", "endActions"):
                shares_ev = [e for e in evs if e[0] == "sharesUpdated"]
                if not shares_ev:
                    bad("P1", "no sharesUpdated event after advance")
                for e in shares_ev:
                    if sum(e[1]) != 10000 or min(e[1]) < 1:
                        bad("P1", "shares %r" % (e[1],))
                # P6: margin loop iterations (settlement loop and post-divestiture loop separately)
                cut = next((i for i, e in enumerate(evs) if e[0] == "heatUpdated"), len(evs))
                for part in (evs[:cut], evs[cut:]):
                    n = _loop_iters(part)
                    stats["max_loop"] = max(stats["max_loop"], n)
                    if n > 25:
                        bad("P6", "margin loop %d iterations" % n)
                stats["divest"] += sum(1 for e in evs if e[0] == "divestiture")
                stats["sales"] += sum(1 for e in evs if e[0] == "marginCallSold")
                if not ns.bankrupt:
                    # P4
                    if ns.debt > d_max(ns):
                        bad("P4", "debt %d > D_max %d" % (ns.debt, d_max(ns)))
                    if ns.cash < 0:
                        bad("P4", "cash %d < 0" % ns.cash)
                # P2: indictment ends the run; otherwise Heat < 100 into the next quarter
                if ns.phase != "runOver" and ns.heat >= 100:
                    bad("P2", "game continued with heat %d" % ns.heat)
                if ns.phase != "runOver" and ns.q != qcur + 1:
                    bad("P6", "quarter did not advance by one (%d -> %d)" % (qcur, ns.q))
            # A14: actions never push cash below zero; debt never negative
            if not ns.bankrupt and ns.cash < 0:
                bad("P4", "cash %d < 0 after %r" % (ns.cash, a))
            if ns.debt < 0:
                bad("P4", "debt %d < 0 after %r" % (ns.debt, a))
        # P2 / P3 invariants after every step (accepted or not)
        if ns.heat < 0:
            bad("P2", "heat %d < 0" % ns.heat)
        if not 0 <= ns.influence <= 100:
            bad("P3", "influence %d after %r" % (ns.influence, a))
        for o, off in enumerate(ns.offices):
            if not 0 <= off.loyalty <= 100:
                bad("P3", "loyalty %d (office %d) after %r" % (off.loyalty, o, a))
        if ns.quash_uses > 3 or ns.subsidy_uses > 2:
            bad("P3", "quash %d subsidy %d" % (ns.quash_uses, ns.subsidy_uses))
        for i, f in enumerate(ns.firms):
            if not 0 <= f.seats <= 3:
                bad("P5", "firm %d seats %d" % (i, f.seats))
        s = ns

    # ---- end of game
    if s.phase != "runOver":
        bad("P6", "game did not reach runOver")
    if s.q > 12:
        bad("P6", "q = %d > 12" % s.q)
    if s.bankrupt:
        stats["bankrupt"] += 1
    if s.indicted:
        stats["indicted"] += 1
    if s.phase == "runOver" and not s.bankrupt and not s.indicted:
        stats["won"] += 1
        if s.q != 12:
            bad("P6", "surviving run ended at q = %d" % s.q)
        if s.score != final_score(s):
            bad("P6", "score mismatch")
    if (s.bankrupt or s.indicted) and s.score != min(0, position_score(s)):
        bad("P6", "lost run with score %d, expected min(0, S) = %d"
            % (s.score, min(0, position_score(s))))
    if s.indicted and s.heat < 100:
        bad("P2", "indicted with heat %d" % s.heat)
    if s.phase == "runOver":
        for extra in (("advance",), ("chooseEvent", "A"), ("borrow", 1)):
            ns, evs = reduce(s, extra)
            if not any(e[0] == "rejected" for e in evs) or state_hash(ns) != state_hash(s):
                bad("P2", "action %r accepted after runOver" % (extra,))
    mq = max(per_q.values()) if per_q else 0
    stats["max_q_actions"] = mq
    if mq > 1 + 16 + 2 + 2:
        bad("P6", "%d accepted actions in one quarter" % mq)
    stats["steps"] = steps
    stats["seats3"] = 1 if any(f.seats == 3 for f in s.firms) else 0
    # RNG accounting (A3): the stream is 11 shuffle draws plus one draw per DOJ roll, nothing else
    # (this also shows the random player never touched the game RNG).
    ref = SplitMix64(game_seed)
    shuffle12(ref)
    for _ in range(s.doj_rolls):
        ref.bounded(10000)
    if ref.state != s.rng_state:
        bad("P6", "rng_state is not 11 + doj_rolls draws (doj_rolls %d)" % s.doj_rolls)
    if s.doj_rolls > 12:
        bad("P6", "doj_rolls %d > 12" % s.doj_rolls)
    # P7: replay the action list (JSON round-tripped), checking the mid-game snapshot and the end.
    acts = json.loads(json.dumps(actions))
    k = min(snap_at, len(acts))
    r = new_game(game_seed)
    for a in acts[:k]:
        r, _ = reduce(r, a)
    if snap_hash is not None and state_hash(r) != snap_hash:
        bad("P7", "mid-game snapshot hash differs on replay (k=%d)" % k)
    for a in acts[k:]:
        r, _ = reduce(r, a)
    if state_hash(r) != state_hash(s):
        bad("P7", "replayed final hash differs")
    if idx % 8 == 0:
        r2, _ = replay(game_seed, acts, SPEC_V2)
        if state_hash(r2) != state_hash(s):
            bad("P7", "engine.replay hash differs")
    return viol, stats


@pytest.fixture(scope="module")
def results():
    jobs = [(i,) + sp for i, sp in enumerate(_seeds(N_GAMES))]
    if N_GAMES <= 8:
        out = [play_checked(j) for j in jobs]
    else:
        ctx = multiprocessing.get_context("fork")
        with ctx.Pool(min(os.cpu_count() or 1, 8)) as pool:
            out = pool.map(play_checked, jobs, chunksize=25)
    viol = {}
    totals = {}
    for v, st in out:
        for p, msgs in v.items():
            viol.setdefault(p, []).extend(msgs)
        for k, x in st.items():
            totals[k] = max(totals.get(k, 0), x) if k.startswith("max") else totals.get(k, 0) + x
    return viol, totals


def _check(results, prop):
    msgs = results[0].get(prop, [])
    assert not msgs, "%s: %d violations, first: %s" % (prop, len(msgs), msgs[:MAX_MSGS])


def test_P1_shares_sum_and_floor(results):
    _check(results, "P1")


def test_P2_heat_and_indictment(results):
    _check(results, "P2")


def test_P3_influence_loyalty_caps(results):
    _check(results, "P3")


def test_P4_debt_cash_after_settlement(results):
    _check(results, "P4")


def test_P5_seat_prefix_and_control(results):
    _check(results, "P5")


def test_P6_termination_and_bounds(results):
    _check(results, "P6")
    assert results[1]["max_loop"] <= 25
    assert results[1]["max_q_actions"] <= 21


def test_P7_determinism_and_replay(results):
    _check(results, "P7")


def test_random_play_coverage(results):
    """Sanity: the random player actually reaches the interesting branches (only for big runs)."""
    if N_GAMES < 300:
        pytest.skip("coverage needs >= 300 games")
    t = results[1]
    assert t["rejected"] > 0
    assert t["won"] > 0 and t["indicted"] > 0
    assert t["divest"] > 0 and t["sales"] > 0


def test_P3_card3_option_a_respects_influence_cap():
    """Minimal repro: card 3 A gives +12 Influence; Influence must stay <= 100 (P3)."""
    s = new_game(1, deck=[3, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12])
    s.influence = 95
    ns, evs = reduce(s, ("chooseEvent", "A"))
    assert not any(e[0] == "rejected" for e in evs)
    assert 0 <= ns.influence <= 100, "influence %d" % ns.influence
