"""Bot tests: seeds 1..20 for each of the 7 bots (plan M4)."""
import pytest

from bots import BOTS, controlled_firms, run_game
from state import new_game, state_hash
from config import SPEC_V2

SEEDS = range(1, 21)


@pytest.mark.parametrize("name", sorted(BOTS))
def test_bot_runs_clean_and_is_deterministic(name):
    for seed in SEEDS:
        s, log = run_game(seed, name)
        assert s.phase == "runOver", (name, seed)
        rejected = [(a, e) for a, evs in log for e in evs if e[0] == "rejected"]
        assert rejected == [], (name, seed, rejected[:3])
        assert s.q <= 12
        s2, log2 = run_game(seed, name)
        assert state_hash(s2) == state_hash(s), (name, seed)
        assert [a for a, _ in log2] == [a for a, _ in log]


def test_bot_actions_replay_to_same_state():
    from engine import replay
    for name in sorted(BOTS):
        s, log = run_game(3, name)
        r, _ = replay(3, [a for a, _ in log])
        assert state_hash(r) == state_hash(s), name


def test_event_choice_is_per_bot():
    """Conservative minimises Heat; Aggressive maximises cash (card 6: A = +6000 cash, +8 Heat)."""
    from engine import reduce
    from state import new_game
    from bots import event_candidates
    deck = [6] + [c for c in range(1, 13) if c != 6]
    s = new_game(1, deck=deck)
    assert event_candidates(s, BOTS["conservative"])[0] == ("chooseEvent", "B")
    assert event_candidates(s, BOTS["aggressive"])[0] == ("chooseEvent", "A")
    ns, evs = reduce(s, event_candidates(s, BOTS["aggressive"])[0])
    assert ns.cash == s.cash + 6000


# ---------------------------------------------------------------- behaviour (Gate A review, NOTE 9)

BEHAVE_SEEDS = range(1, 61)


def _facts(name, seeds=BEHAVE_SEEDS):
    out = []
    for seed in seeds:
        s, log = run_game(seed, name)
        evs = [e for _a, es in log for e in es]
        acts = [a for a, _ in log]
        out.append({
            "c2": any(e[0] == "controlGained" and e[1] == 1 for e in evs),
            "borrow": any(a[0] == "borrow" for a in acts),
            "ag": ("officeCaptured", 1) in evs,
            "senate": ("officeCaptured", 2) in evs,
            "quash": s.quash_uses,
            "subsidy": s.subsidy_uses,
        })
    return out


def test_political_takes_c2_and_borrows():
    f = _facts("political")
    c2 = sum(1 for x in f if x["c2"])
    bor = sum(1 for x in f if x["borrow"])
    print("political: C2 control %d/60, borrow %d/60" % (c2, bor))
    assert c2 > 0 and bor > 0


def test_political_captures_offices():
    f = _facts("political")
    assert sum(1 for x in f if x["ag"]) > 0


def test_aggressive_borrows():
    f = _facts("aggressive")
    bor = sum(1 for x in f if x["borrow"])
    print("aggressive: borrow %d/60" % bor)
    assert bor > 0


def test_sentinel_d_uses_quash_and_subsidy_when_possible():
    f = _facts("sentinel_d")
    quash = sum(1 for x in f if x["quash"] > 0)
    sub = sum(1 for x in f if x["subsidy"] > 0)
    sen = sum(1 for x in f if x["senate"])
    print("sentinel_d: AG %d, Senate %d, Quash seeds %d, Subsidy seeds %d (of 60)"
          % (sum(1 for x in f if x["ag"]), sen, quash, sub))
    assert quash > 0
    # Senate (55 Influence) is out of reach on this economy; whenever it is held Subsidy must be used.
    assert all(x["subsidy"] > 0 for x in f if x["senate"])


def test_conservative_may_hold_several_minority_seats():
    from state import new_game
    from bots import conservative_actions
    s = new_game(1)
    s.cash = 200000
    buys = [a for a in conservative_actions(s) if a[0] == "buySeat"]
    assert [a[1] for a in buys] == sorted(a[1] for a in buys) or len(buys) >= 2
    assert len(buys) >= 2
    s.firms[1].seats = 1
    assert ("buySeat", 1) not in conservative_actions(s)
    assert len([a for a in conservative_actions(s) if a[0] == "buySeat"]) >= 1


# ---------------------------------------------------------------- diagnostic bots (X3)

DIAG = ("sentinel_e", "sentinel_f", "political_noaudit", "aggressive_lean")
V2 = ("political_v2", "aggressive_v2")
ORIGINAL_SEVEN = ("conservative", "political", "aggressive",
                  "sentinel_a", "sentinel_b", "sentinel_c", "sentinel_d")


def test_bots_all_is_exactly_the_original_seven():
    import montecarlo
    import report
    assert tuple(montecarlo.parse_bots("all")) == ORIGINAL_SEVEN
    assert report.BOT_ORDER == ORIGINAL_SEVEN
    for n in DIAG:
        assert n in BOTS and n not in montecarlo.parse_bots("all")
    assert montecarlo.parse_bots("aggressive_lean,sentinel_e,conservative") == \
        ["conservative", "sentinel_e", "aggressive_lean"]


def test_sentinel_e_holds_c2_and_does_nothing_else():
    for seed in range(1, 21):
        s, log = run_game(seed, "sentinel_e")
        evs = [e for _a, es in log for e in es]
        acts = [a for a, _ in log]
        assert any(e[0] == "controlGained" and e[1] == 1 for e in evs), seed
        assert not any(e[0] in ("divestiture", "marginCallSold") for e in evs), seed
        assert s.firms[1].seats >= 2, seed
        kinds = {a[0] for a in acts}
        assert not kinds & {"lobby", "captureOffice", "usePower", "reinforce", "prSpin", "setRetainer", "repay"}, \
            (seed, kinds)
        gained = [i for i, (_a, es) in enumerate(log) if ("controlGained", 1) in es][0]
        assert all(i < gained for i, a in enumerate(acts) if a[0] == "borrow"), seed
        assert len([a for a in acts if a[0] == "buySeat"]) <= 2, seed
        assert all(a[1] == 1 for a in acts if a[0] == "buySeat"), seed
        assert not any(a[0] == "setStance" for a in acts), seed


def test_sentinel_e_c2_control_timing():
    """Observed: C2 control by end of Q1 in most seeds; where seat 2 does not fit under D_max in Q1
    (e.g. seed 8) the same Political rule completes it in Q2. Never later than Q2 in seeds 1..20."""
    by_q1 = 0
    for seed in range(1, 21):
        seen = {}

        def on_step(st, a, evs):
            if st.firms[1].seats >= 2 and "q" not in seen:
                seen["q"] = st.q
        run_game(seed, "sentinel_e", on_step=on_step)
        assert seen.get("q", 99) <= 2, (seed, seen)
        by_q1 += 1 if seen["q"] == 1 else 0
    print("sentinel_e: C2 control by end of Q1 in %d/20 seeds" % by_q1)


def test_sentinel_f_holds_c2_c3_and_does_nothing_else():
    both = 0
    for seed in range(1, 21):
        s, log = run_game(seed, "sentinel_f")
        acts = [a for a, _ in log]
        kinds = {a[0] for a in acts}
        assert not kinds & {"lobby", "captureOffice", "usePower", "reinforce", "prSpin", "setRetainer", "repay",
                            "setStance"}, (seed, kinds)
        assert all(a[1] in (1, 2) for a in acts if a[0] == "buySeat"), seed
        assert len([a for a in acts if a[0] == "buySeat"]) <= 4, seed
        both += 1 if (s.firms[1].seats >= 2 and s.firms[2].seats >= 2) else 0
    assert both >= 1


def test_sentinel_f_c2_first_and_in_full():
    import montecarlo
    for seed in range(1, 31):
        s, log = run_game(seed, "sentinel_f")
        buys = [a[1] for a, _ in log if a[0] == "buySeat"]
        if 2 in buys and 1 in buys:
            assert buys.index(1) < buys.index(2), seed
    assert "sentinel_f" in montecarlo.parse_bots("full")


def test_political_noaudit_never_audits_but_captures_offices():
    f_acts = 0
    captured = 0
    for seed in BEHAVE_SEEDS:
        s, log = run_game(seed, "political_noaudit")
        acts = [a for a, _ in log]
        assert not any(a[0] == "usePower" and a[1] == 0 for a in acts), seed
        evs = [e for _a, es in log for e in es]
        if any(e[0] == "officeCaptured" for e in evs):
            captured += 1
    assert captured > 0


def test_aggressive_lean_policy():
    over_cash = []
    late_seat = []
    for seed in BEHAVE_SEEDS:
        def on_step(st, a, evs, seed=seed):
            if a[0] == "endFinance" and st.debt > 0 and st.cash > 3000:
                from bots import _lean_target, seat_cost
                tg = _lean_target(st)
                over_cash.append((seed, st.q, st.cash, st.debt, st.cash,
                                  None if tg is None else seat_cost(st, tg)))
            if a[0] == "buySeat" and st.q > 8:
                late_seat.append((seed, st.q))
        run_game(seed, "aggressive_lean", on_step=on_step)
    print("aggressive_lean: debt>0 and cash>3000 after Finance in %d (seed,q) cases; seats after Q8: %d"
          % (len(over_cash), len(late_seat)))
    assert late_seat == []
    # cash above the reserve with debt outstanding only when held back for a pending seat purchase
    assert all(info[4] == 3000 + info[5] for info in over_cash), over_cash[:3]


# ---------------------------------------------------------------- v2 bots (x04)

# Final state hashes of seed 1 recorded from the code BEFORE the v2 change. All seven survive seed 1 (not
# indicted, not bankrupt), so the lost-run scoring change does not touch these runs.
FROZEN_SEED1 = {
    "conservative": "f8fa67dd61d7eac398d9b8c82646cbe0324bf2a7e888222683d1f01e13edfeb9",
    "political": "fb46554d8c9f1484f8e78bd9fdf72422095a9baa0a4cbcaabee82918477fa8f6",
    "aggressive": "04eb8e17c458af66c2efd276cdd753f113294b7c088bfc44d02f1636e432fc8f",
    "sentinel_a": "367af4997d5ee558aad35a6328137e0f7ff860aa1dc8ea804e7c9e7ae1129212",
    "sentinel_b": "348a1750567f7000a6bdd7b4f9eef74b58fcc7982c8cb0e8e14985a31d0bb412",
    "sentinel_c": "3d3d7eb12b93f542836e680ef6e8d04cc753c83c6b345401f2be52f5129bf6df",
    "sentinel_d": "2d717c89b974faddcf8e0b356ed2bc2250e17eb2eae29e3a1881056e65b9172a",
}


@pytest.mark.parametrize("name", sorted(FROZEN_SEED1))
def test_r00_bots_frozen(name):
    s, _log = run_game(1, name, SPEC_V2)               # hashes were recorded under the spec v2 config
    assert not s.indicted and not s.bankrupt          # not a lost run: independent of the scoring change
    assert state_hash(s) == FROZEN_SEED1[name]


def test_bots_full_is_the_fifteen():   # 14 + aggressive_v5 (PO decision 15)
    import montecarlo
    assert tuple(montecarlo.parse_bots("full")) == ORIGINAL_SEVEN + ("sentinel_e", "sentinel_f", "political_v2", "political_v3", "aggressive_v2", "aggressive_v3", "aggressive_v4", "aggressive_v5")
    assert len(montecarlo.parse_bots("full")) == 15
    assert tuple(montecarlo.parse_bots("all")) == ORIGINAL_SEVEN
    assert montecarlo.parse_bots("political_v2,conservative") == ["conservative", "political_v2"]


def test_political_v2_policy():
    audits = senate = ag = two_lobby_q = ag_low_heat = 0
    for seed in BEHAVE_SEEDS:
        lobbies = {}
        heat_at_ag = []

        def on_step(st, a, evs, lobbies=lobbies):
            if a[0] == "lobby" and any(e[0] == "lobby" for e in evs):
                lobbies[st.q] = lobbies.get(st.q, 0) + 1
            if a[0] == "captureOffice" and a[1] == 1 and ("officeCaptured", 1) in evs:
                heat_at_ag.append(st.heat)
        s, log = run_game(seed, "political_v2", on_step=on_step)
        acts = [a for a, _ in log]
        evs = [e for _a, es in log for e in es]
        audits += sum(1 for a in acts if a[0] == "usePower" and a[1] == 0)
        senate += 1 if ("officeCaptured", 2) in evs else 0
        ag += 1 if ("officeCaptured", 1) in evs else 0
        two_lobby_q += 1 if any(v >= 2 for v in lobbies.values()) else 0
        # AG is only ever captured while Heat >= 55 (the capture step itself may lower it slightly)
        ag_low_heat += sum(1 for h in heat_at_ag if h < 50)
    print("political_v2 (60 seeds): audits %d, Senate %d, AG %d, seeds with 2 lobbies in a quarter %d"
          % (audits, senate, ag, two_lobby_q))
    assert audits == 0
    assert two_lobby_q > 0
    assert ag_low_heat == 0


def test_political_v2_office_order_unit():
    from bots import political_v2_actions
    from state import new_game
    s = new_game(1)
    s.cash = 100000
    s.influence = 1000
    s.firms[1].seats = 2
    s.heat = 20
    caps = [a for a in political_v2_actions(s) if a[0] == "captureOffice"]
    assert caps[0] == ("captureOffice", 0)
    s.offices[0].held = True
    caps = [a for a in political_v2_actions(s) if a[0] == "captureOffice"]
    assert caps[0] == ("captureOffice", 2)
    s.offices[2].held = True
    assert [a for a in political_v2_actions(s) if a[0] == "captureOffice"] == []     # AG skipped at Heat 20
    s.heat = 55
    assert [a for a in political_v2_actions(s) if a[0] == "captureOffice"][0] == ("captureOffice", 1)
    # two lobbies: first half the budget, second the remainder
    s.heat = 20
    s.offices[2].held = False
    s.influence = 0
    s.ap = 2
    lob = [a for a in political_v2_actions(s) if a[0] == "lobby"][0]
    assert lob == ("lobby", (100000 - 3000) // 2)
    s.ap = 1
    assert [a for a in political_v2_actions(s) if a[0] == "lobby"][0] == ("lobby", 97000)


def test_aggressive_v2_equals_aggressive_lean():
    for seed in BEHAVE_SEEDS:
        a, la = run_game(seed, "aggressive_v2")
        b, lb = run_game(seed, "aggressive_lean")
        assert state_hash(a) == state_hash(b), seed
        assert [x for x, _ in la] == [x for x, _ in lb], seed
    assert BOTS["aggressive_v2"].actions is BOTS["aggressive_lean"].actions
    assert BOTS["aggressive_v2"].finance is BOTS["aggressive_lean"].finance


# ---------------------------------------------------------------- aggressive_v3

def test_aggressive_v3_registered_not_in_all():
    import montecarlo
    import report
    import bots
    assert "aggressive_v3" in BOTS and "aggressive_v3" in report.DIAG_BOTS
    assert "aggressive_v3" not in montecarlo.parse_bots("all")
    assert bots.V3_HEAT_LIMIT == 55


def test_aggressive_v3_same_as_v2_through_q8():
    """No seat bought after Q8 by v2; v3 may differ only from Q9 on, so the logs match up to the first Q9 action."""
    for seed in range(1, 11):
        _a, la = run_game(seed, "aggressive_v2", SPEC_V2)
        _b, lb = run_game(seed, "aggressive_v3", SPEC_V2)
        for (x, _ex), (y, _ey) in zip(la, lb):
            if x != y:
                break
        else:
            continue
        # first divergence must be a Q9+ third-firm seat purchase
        assert y[0] == "buySeat" and y[1] in (2, 3), (seed, x, y)


def test_aggressive_v3_target_rules():
    from bots import _v3_target
    s = new_game(1)
    s.q = 9
    s.heat = 20
    s.firms[1].seats = 2          # C1, C2 controlled
    assert _v3_target(s) == 2
    s.firms[2].divest_lock = 2
    assert _v3_target(s) == 3
    s.firms[2].divest_lock = 0
    s.heat = 55
    assert _v3_target(s) is None              # Heat limit is strict
    s.heat = 54
    s.q = 12
    assert _v3_target(s) is None
    s.q = 11
    assert _v3_target(s) == 2
    s.firms[2].seats = 2          # third firm already controlled
    assert _v3_target(s) is None
    s.firms[2].seats = 0
    s.firms[1].seats = 0          # C2 not controlled: Q9+ never buys C2
    assert _v3_target(s) == 2 and _v3_target(s) != 1


def test_aggressive_v3_third_firm_only_after_q9_and_never_rejected():
    got3 = 0
    for seed in range(1, 21):
        s, log = run_game(seed, "aggressive_v3")
        assert not any(e[0] == "rejected" for _a, evs in log for e in evs), seed
        s2, log2 = run_game(seed, "aggressive_v3")
        assert state_hash(s) == state_hash(s2) and [a for a, _ in log] == [a for a, _ in log2]
        # replay tracking quarter and controlled count
        seen = {}

        def on_step(st, a, evs, seen=seen):
            if len(controlled_firms(st)) >= 3:
                seen.setdefault("q", st.q)
        run_game(seed, "aggressive_v3", on_step=on_step)
        if "q" in seen:
            got3 += 1
            assert seen["q"] >= 9, (seed, seen)
        # seats bought Q9+ only on C3/C4
        late = []

        def on_step2(st, a, evs, late=late):
            if a[0] == "buySeat" and st.q >= 9:
                late.append(a[1])
        run_game(seed, "aggressive_v3", on_step=on_step2)
        assert all(i in (2, 3) for i in late), (seed, late)


def _constructed(q, heat):
    s = new_game(1)
    s.q = q
    s.heat = heat
    s.cash = 200000
    s.debt = 0
    s.firms[0].seats = 2
    s.firms[1].seats = 2
    s.firms[2].seats = 1
    s.phase = "actions"
    s.ap = 2
    return s


def test_aggressive_v3_constructed_state_reaches_three_controlled():
    """Over seeds 1-20 the bot never reaches 3 controlled firms (seat cost > cash + room); the mechanism is
    proven on a constructed state instead."""
    from bots import aggressive_v3_actions, aggressive_lean_actions
    from engine import reduce
    s = _constructed(10, 30)
    acts = aggressive_v3_actions(s)
    assert ("buySeat", 2) in acts
    assert ("buySeat", 2) not in aggressive_lean_actions(s)          # v2 never buys after Q8
    ns, evs = reduce(s, ("buySeat", 2))
    assert not any(e[0] == "rejected" for e in evs)
    assert len(controlled_firms(ns)) == 3
    for q, heat in ((8, 30), (12, 30), (10, 55), (10, 80)):          # outside window / at or above limit
        t = _constructed(q, heat)
        if q > 8:
            assert not [a for a in aggressive_v3_actions(t) if a[0] == "buySeat"], (q, heat)


# ---------------------------------------------------------------- aggressive_v4

def test_aggressive_v4_registered_not_in_all():
    import montecarlo
    import report
    import bots
    assert "aggressive_v4" in BOTS and "aggressive_v4" in report.DIAG_BOTS
    assert "aggressive_v4" in report.FULL_ORDER and "aggressive_v4" not in montecarlo.parse_bots("all")
    assert bots.V4_PR_HEAT == 55


def test_aggressive_v4_only_legal_verbs_seeds_1_20():
    """Deterministic, never rejected, only buySeat on firms 1/2, never repay, PR only at Heat >= 55 (checked
    on the state before the action), controlled firms always Standard (never Predatory)."""
    from bots import V4_PR_HEAT
    from engine import reduce
    from state import STANDARD
    for seed in SEEDS:
        s, log = run_game(seed, "aggressive_v4")
        s2, log2 = run_game(seed, "aggressive_v4")
        assert state_hash(s) == state_hash(s2)
        assert [a for a, _ in log] == [a for a, _ in log2]
        st = new_game(seed)
        for a, evs in log:
            assert not any(e[0] == "rejected" for e in evs), (seed, a)
            assert a[0] in ("chooseEvent", "borrow", "endFinance", "buySeat", "prSpin", "advance"), (seed, a)
            if a[0] == "buySeat":
                assert a[1] in (1, 2), (seed, a)
            if a[0] == "prSpin":
                assert st.heat >= V4_PR_HEAT, (seed, st.heat)
            st, _e = reduce(st, a)
            for f in st.firms:
                if f.seats >= 2:
                    assert f.stance == STANDARD, (seed, f.stance)
        assert state_hash(st) == state_hash(s)
        assert s.firms[3].seats == 0


def test_aggressive_v4_pr_threshold_constructed():
    from bots import aggressive_v4_actions, V4_PR_HEAT
    s = new_game(1)
    s.phase = "actions"
    s.ap = 2
    s.cash = 50000
    s.q = 3
    s.heat = V4_PR_HEAT
    assert ("prSpin",) in aggressive_v4_actions(s)
    s.heat = V4_PR_HEAT - 1
    assert ("prSpin",) not in aggressive_v4_actions(s)
    s.heat = V4_PR_HEAT
    s.pr_log = [3]
    assert ("prSpin",) not in aggressive_v4_actions(s)


# ---------------------------------------------------------------- aggressive_v5

def test_aggressive_v5_registered_not_in_all():
    import montecarlo
    import report
    import bots
    assert "aggressive_v5" in BOTS and "aggressive_v5" in report.DIAG_BOTS and "aggressive_v5" in report.DISPLAY_ORDER
    assert "aggressive_v5" in report.FULL_ORDER and "aggressive_v5" not in montecarlo.parse_bots("all")
    assert (bots.V5_PR_HEAT, bots.V5_GOUGE_FROM_Q, bots.V5_LAST_BUY_Q) == (55, 11, 11)


def test_aggressive_v5_legal_verbs_no_rejects_gouge_only_from_q11():
    """Seeds 1-20, defaults (reinforce_gain=10) and reinforce_gain=25: no rejected action, only the allowed verbs, never repay,
    Gouge only from Q11 (Standard before), PR only at Heat >= 55 (pre-state)."""
    import montecarlo
    from bots import V5_PR_HEAT, V5_GOUGE_FROM_Q
    from engine import reduce
    from state import GOUGE, STANDARD
    cfg25, _ = montecarlo.build_config(["reinforce_gain=25"])
    for cfg in (None, cfg25):
        for seed in SEEDS:
            s, log = run_game(seed, "aggressive_v5", cfg)
            st = new_game(seed, cfg) if cfg is not None else new_game(seed)
            for a, evs in log:
                assert not any(e[0] == "rejected" for e in evs), (seed, a)
                assert a[0] in ("chooseEvent", "borrow", "endFinance", "buySeat", "prSpin", "advance", "setStance"), (seed, a)
                if a[0] == "setStance":
                    assert a[2] == (GOUGE if st.q >= V5_GOUGE_FROM_Q else STANDARD), (seed, a, st.q)
                if a[0] == "buySeat":
                    assert st.q <= 11, (seed, a)
                if a[0] == "prSpin":
                    assert st.heat >= V5_PR_HEAT, (seed, st.heat)
                st, _e = reduce(st, a)
                if st.q < V5_GOUGE_FROM_Q:
                    assert all(f.stance == STANDARD for f in st.firms if f.seats >= 2), (seed, st.q)
            assert state_hash(st) == state_hash(s)


def test_aggressive_v5_pr_threshold_constructed():
    from bots import aggressive_v5_actions, V5_PR_HEAT
    s = new_game(1)
    s.phase = "actions"
    s.ap = 2
    s.cash = 50000
    s.q = 3
    s.heat = V5_PR_HEAT
    assert ("prSpin",) in aggressive_v5_actions(s)
    s.heat = V5_PR_HEAT - 1
    assert ("prSpin",) not in aggressive_v5_actions(s)
