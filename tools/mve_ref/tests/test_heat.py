import pytest

import engine
import heat
from heat import heat_phase, final_score, lost_run_score, position_score
from rng import SplitMix64
from state import clone, state_hash, PREDATORY, GOUGE
from spec_v2 import new_game


def base(heat_before=5):
    s = new_game(1)
    s.phase = "heatDoj"
    s.q = 1
    s.heat = heat_before
    return s


def evnames(ev):
    return [e[0] for e in ev]


def test_heat_update_formula():
    s = base(30)
    s.firms[0].share, s.firms[1].share = 4000, 3000   # S_ctrl 4000 (C1 controlled): excess 0
    s2, _ = heat_phase(s, r=9999)
    assert s2.heat == 27                              # -3 cooling
    s.firms[0].share = 6000
    s.firms[1].share = 1000
    s2, _ = heat_phase(s, r=9999)
    assert s2.heat == 30 + 10 - 3                     # U2: excess 10 at 6000
    s.firms[0].stance = PREDATORY
    s2, _ = heat_phase(s, r=9999)
    assert s2.heat == 30 + 10 + 3 - 3
    s.firms[0].stance = GOUGE
    s2, _ = heat_phase(s, r=9999)
    assert s2.heat == 30 + 10 + 6 - 3


def test_heat_cooling_regulator_and_floor():
    s = base(10)
    s.offices[0].held = 1
    s.offices[0].loyalty = 100
    s.offices[0].paid = 1
    s2, _ = heat_phase(s, r=9999)
    assert s2.heat == 5
    s = base(1)
    s2, _ = heat_phase(s, r=9999)
    assert s2.heat == 0


def test_uncontrolled_predatory_adds_no_stance_heat():
    s = base(20)
    s.firms[1].stance = PREDATORY
    s2, _ = heat_phase(s, r=9999)
    assert s2.heat == 17


def test_U10_boundary_hit_at_3999():
    s = base(83)                       # 83 - cooling 3 = 80 -> p = 4000
    s.debt = 0
    s2, ev = heat_phase(s, r=3999)
    assert ("dojRoll", 4000, 3999, True) in ev
    assert s2.heat == 70
    assert s2.firms[0].seats == 1
    assert s2.firms[0].divest_lock == 4          # not decremented in the Heat phase that set it (A1)
    assert s2.firms[0].ever_divested == 1
    assert s2.cash == 20000 + 8000               # bp(tdiv(48000,3), 5000), no debt
    assert not s2.bankrupt


def test_U10_boundary_miss_at_4000():
    s = base(83)
    s2, ev = heat_phase(s, r=4000)
    assert ("dojRoll", 4000, 4000, False) in ev
    assert s2.heat == 80 and s2.firms[0].seats == 2 and s2.firms[0].divest_lock == 0


def test_U10_with_attorney_general_shift():
    s = base(83)
    s.offices[1].held = 1
    s.offices[1].loyalty = 100
    s.offices[1].paid = 1
    _, ev = heat_phase(s, r=0)
    assert ("dojRoll", 2000, 0, True) in ev           # 200 * (80 - 60 - 10)


def test_divest_lock_counts_down_on_later_heat_phases():
    s = base(83)
    s, _ = heat_phase(s, r=3999)
    for want in (3, 2, 1, 0):
        s.phase, s.heat = "heatDoj", 5
        s.q = 1
        s, _ = heat_phase(s, r=9999)
        assert s.firms[0].divest_lock == want


def test_divestiture_proceeds_go_to_debt_first():
    s = base(83)
    s.debt = 5000
    s2, _ = heat_phase(s, r=0)
    assert s2.debt == 0 and s2.cash == 20000 + 3000
    s = base(83)
    s.debt = 10000
    s2, _ = heat_phase(s, r=0)
    assert s2.debt == 2000 and s2.cash == 20000


def test_divestiture_targets_largest_v_highest_seat_then_minority():
    s = base(83)
    s.firms[1].seats = 2
    s.firms[1].v = 50000                  # larger V than C1 (48000)
    s2, ev = heat_phase(s, r=0)
    assert s2.firms[1].seats == 1 and s2.firms[0].seats == 2
    s = base(83)
    s.firms[2].seats = 3
    s.firms[2].v = 48000                  # tie with C1: lowest index
    s.firms[1].seats = 0
    s2, _ = heat_phase(s, r=0)
    assert s2.firms[0].seats == 1 and s2.firms[2].seats == 3
    s = base(83)
    s.firms[0].seats = 0
    s.firms[1].seats = 1
    s.firms[3].seats = 1
    s.firms[1].v, s.firms[3].v = 30000, 70000
    s2, _ = heat_phase(s, r=0)
    assert s2.firms[3].seats == 0 and s2.firms[1].seats == 1
    assert s2.firms[3].divest_lock == 4


def test_A6_no_seats_no_effect_but_draw_consumed():
    s = base(83)
    s.firms[0].seats = 0
    r_before = s.rng_state
    s2, ev = heat_phase(s)
    assert s2.heat == 80
    assert s2.rng_state != r_before and s2.doj_rolls == 1
    s = base(83)
    s.firms[0].seats = 0
    s2, ev = heat_phase(s, r=0)
    assert s2.heat == 80 and "divestiture" not in evnames(ev)


def test_default_draw_is_state_rng_bounded():
    s = base(5)
    ref = SplitMix64(s.rng_state)
    expect = ref.bounded(10000)
    s2, ev = heat_phase(s)
    assert [e for e in ev if e[0] == "dojRoll"][0][2] == expect
    assert s2.rng_state == ref.state


def test_injected_r_does_not_touch_rng():
    s = base(5)
    s2, _ = heat_phase(s, r=1)
    assert s2.rng_state == s.rng_state


def test_indictment_before_draw_no_draw():
    s = base(100 + 3)
    s2, ev = heat_phase(s)
    assert s2.indicted == 1 and s2.phase == "runOver"
    # S = 20000 + 32000 - 1000*100 = -48000 < 0: a lost run scores S, not 0
    assert s2.score == min(0, position_score(s2)) == 20000 + 32000 - 100000 == -48000
    assert s2.rng_state == s.rng_state and s2.doj_rolls == 0
    assert "dojRoll" not in evnames(ev)
    s = base(102)                          # 102 - 3 = 99 < 100: survives
    s2, _ = heat_phase(s, r=9999)
    assert s2.indicted == 0 and s2.phase == "event"


def test_loyalty_decay_then_loss_and_indictment_order():
    s = base(5)
    s.offices[2].held = 1
    s.offices[2].loyalty = 59
    s2, ev = heat_phase(s, r=9999)
    assert s2.offices[2].held == 0 and s2.offices[2].cooldown == 2   # set now, not decremented (A1)
    assert s2.offices[2].tenure == 0
    s = base(5)
    s.offices[2].held = 1
    s.offices[2].loyalty = 60
    s2, _ = heat_phase(s, r=9999)
    assert s2.offices[2].held == 1 and s2.offices[2].loyalty == 50 and s2.offices[2].tenure == 1


def test_timers_decrement():
    s = base(5)
    s.firms[1].audit_timer = 2
    s.firms[2].defense_timer = 3
    s.firms[3].event_mod, s.firms[3].event_mod_timer = -300, 1
    s.firms[0].boost, s.firms[0].boost_timer = 1000, 1
    s.offices[0].cooldown = 2
    s.growth_bp, s.growth_timer = 700, 1
    s.ltv_bp, s.ltv_timer = 3500, 1
    s2, _ = heat_phase(s, r=9999)
    assert (s2.firms[1].audit_timer, s2.firms[2].defense_timer) == (1, 2)
    assert (s2.firms[3].event_mod, s2.firms[3].event_mod_timer) == (0, 0)
    assert (s2.firms[0].boost, s2.firms[0].boost_timer) == (0, 0)
    assert s2.offices[0].cooldown == 1
    assert s2.growth_bp == 200 and s2.growth_timer == 0
    assert s2.ltv_bp == 0 and s2.ltv_timer == 0


def test_two_quarter_timer_survives_one_heat_phase():
    s = base(5)
    s.firms[3].event_mod, s.firms[3].event_mod_timer = -200, 2
    s2, _ = heat_phase(s, r=9999)
    assert (s2.firms[3].event_mod, s2.firms[3].event_mod_timer) == (-200, 1)


def test_next_quarter_resets_ap_and_used_this_q():
    s = base(5)
    s.ap = 0
    s.finance_actions = 7
    s.offices[1].used_this_q = 1
    s2, _ = heat_phase(s, r=9999)
    assert (s2.q, s2.ap, s2.finance_actions, s2.phase) == (2, 2, 0, "event")
    assert s2.offices[1].used_this_q == 0


def test_q12_scoring_and_run_over():
    s = base(5)
    s.q = 12
    s.offices[2].tenure = 3
    s2, ev = heat_phase(s, r=9999)
    assert s2.phase == "runOver" and s2.q == 12
    # cash 20000 + equity 32000 - debt 0 + 2000*3 - 1000*heat(2)
    assert s2.score == 20000 + 32000 + 6000 - 2000 == 56000
    assert ev[-1] == ("runOver", 56000)


def test_lost_run_positive_s_scores_zero():
    s = base(5)
    s.bankrupt = 1
    assert position_score(s) > 0 and final_score(s) == 0
    s = base(5)
    s.indicted = 1
    assert final_score(s) == 0 and lost_run_score(s) == 0


def test_indictment_negative_s_scores_s_exactly():
    s = base(100 + 3)
    s.debt = 200000
    s.offices[0].tenure = 1
    s2, ev = heat_phase(s)
    # heat 103 - 3 cooling = 100 at the check; S = cash 20000 + equity 32000 - debt 200000
    # + 2000*1 - 1000*100
    assert s2.indicted == 1 and s2.heat == 100
    expected = 20000 + 32000 - 200000 + 2000 - 100000
    assert expected == -246000
    assert s2.score == expected and ev[-1] == ("runOver", expected)
    assert ("runLost", "indicted") in ev
    # a survivor with the same position would score the same S; the loss never beats it
    s3 = clone(s2)
    s3.indicted = 0
    assert final_score(s3) == expected and s2.score <= final_score(s3)


def test_lost_run_score_bankrupt_hand_computed():
    s = base(5)
    for f in s.firms:
        f.seats = 0
    s.bankrupt = 1
    s.cash = 1000
    s.debt = 9000
    s.heat = 4
    s.offices[0].tenure = 1
    # 1000 + 0 - 9000 + 2000 - 4000 = -10000
    assert final_score(s) == lost_run_score(s) == -10000


def test_score_counts_debt_and_tenure():
    s = base(5)
    s.debt = 4000
    s.offices[0].tenure = 2
    s.offices[1].tenure = 1
    assert final_score(s) == 20000 + 32000 - 4000 + 6000 - 5000


def test_margin_loop_reruns_after_divestiture():
    s = base(83)
    s.debt = 30000          # D_max 16000 -> after divest collateral 16000 -> D_max 8000
    s.cash = 20000
    s2, ev = heat_phase(s, r=0)
    names = evnames(ev)
    assert "divestiture" in names and "marginCallSweep" in names
    assert s2.debt <= 8000 or s2.firms[0].seats == 0
    assert not s2.bankrupt


def test_heat_phase_pure():
    s = base(83)
    h = state_hash(s)
    heat_phase(s, r=0)
    heat_phase(s)
    assert state_hash(s) == h
