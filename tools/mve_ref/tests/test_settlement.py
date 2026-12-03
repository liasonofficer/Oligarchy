from dataclasses import replace

from arith import bp
from config import SPEC_V2 as DEFAULT
from settlement import (settle, update_shares, modifiers, spillover, margin_call_loop, d_max,
                        pay_retainers, interest)
from state import state_hash, PREDATORY
from spec_v2 import new_game


def u8_state():
    s = new_game(1, deck=[8] + [c for c in range(1, 13) if c != 8])
    s.firms[0].stance = PREDATORY
    s.firms[1].seats = 1
    s.debt = 5000
    s.cash = 4800
    s.influence = 19
    s.heat = 5
    return s


def test_U8_settlement_worked_example():
    s0 = u8_state()
    mid = modifiers(s0)
    assert [f.margin for f in mid.firms] == [1200, 1100, 1600, 1800]
    _, raw = update_shares(mid)
    assert raw == [2523, 1869, 2803, 2803]
    before = state_hash(s0)
    s, _events = settle(s0)
    assert state_hash(s0) == before  # input not mutated (D3)
    assert [f.share for f in s.firms] == [2393, 1901, 2854, 2852]
    assert [f.pi for f in s.firms] == [2928, 2132, 4657, 5236]
    assert [f.pi_bar for f in s.firms] == [3356, 2479, 5194, 5781]
    assert [f.v for f in s.firms] == [40272, 29748, 62328, 69372]
    assert [f.pi_prev for f in s.firms] == [2928, 2132, 4657, 5236]
    assert s.cash == 6729 and s.debt == 5000
    assert d_max(s) == 18382
    assert s.r_t == 102000
    assert not s.bankrupt


def margin_fixture(debt):
    s = new_game(1)
    s.firms[0].v = s.firms[0].vc = 48000
    s.firms[1].v = s.firms[1].vc = 36000
    s.firms[1].seats = 1
    s.cash = 0
    s.debt = debt
    return s


def test_U13_margin_call_survives():
    s0 = margin_fixture(30000)
    assert d_max(s0) == 22000
    s, events, iters = margin_call_loop(s0)
    sales = [e for e in events if e[0] == "marginCallSold"]
    assert sales == [("marginCallSold", 1, 1, 8400), ("marginCallSold", 0, 2, 11200),
                     ("marginCallSold", 0, 1, 11200)]
    assert all(f.seats == 0 for f in s.firms)
    assert (s.debt, s.cash, s.bankrupt) == (0, 800, 0)
    assert iters <= 25
    assert s0.debt == 30000 and s0.firms[1].seats == 1  # input untouched


def test_U14_margin_call_bankrupt():
    s, events, iters = margin_call_loop(margin_fixture(40000))
    assert all(f.seats == 0 for f in s.firms)
    assert (s.debt, s.cash, s.bankrupt) == (9200, 0, 1)
    assert events[-1] == ("bankruptcy",)
    assert iters <= 25


def test_settle_spillover_cap():
    s = new_game(1)
    s.firms[0].seats = 0
    for i in (0, 1, 2):
        s.firms[i].stance = PREDATORY
    assert spillover(s) == [-800, -800, -800, -1200]  # three spillers on firm 3: -1200
    # 4 firms allow at most 3 spillers per firm; use a harsher knob to exercise the cap (-1500 -> -1200)
    s.cfg = replace(DEFAULT, spill_predatory_bp=-500)
    assert spillover(s)[3] == -1200


def test_settle_spillover_same_controller_and_minority():
    s = new_game(1)
    s.firms[1].seats = 2          # player controls C1 and C2
    s.firms[2].seats = 1          # minority in C3
    s.firms[0].stance = PREDATORY
    assert spillover(s) == [0, 0, -400, -400]


def test_settle_residual_tie_goes_to_lowest_index():
    s, _ = settle(u8_state())
    assert s.firms[2].share == 2854 and s.firms[3].share == 2852


def test_settle_margin_clamp():
    s = new_game(1)
    s.firms[1].event_mod, s.firms[1].event_mod_timer = -5000, 1
    s.firms[2].event_mod, s.firms[2].event_mod_timer = 9000, 1
    m = modifiers(s)
    assert m.firms[1].margin == -3000 and m.firms[2].margin == 6500
    s.firms[2].event_mod_timer = 0
    assert modifiers(s).firms[2].margin == 2000


def test_settle_senate_synergy_audit_and_ltv_override():
    s = new_game(1)
    s.firms[1].seats = 2
    s.offices[2].held = 1
    s.firms[1].audit_timer = 1
    m = modifiers(s)
    assert m.firms[0].margin == 2000 + 500 + 200
    assert m.firms[1].margin == 1500 + 500 + 200 - 1000
    s.ltv_bp = 3500
    assert d_max(s) == 19600  # bp(32000 + 24000, 3500)


def test_settle_retainers_and_interest():
    s = new_game(1)
    s.offices[0].held = s.offices[1].held = 1
    s.offices[0].retainer_on = s.offices[1].retainer_on = 1
    s.cash = 2000
    s2 = pay_retainers(s)
    assert s2.cash == 500 and (s2.offices[0].paid, s2.offices[1].paid) == (1, 0)
    s.debt, s.heat = 1000, 50
    assert interest(s).cash == 2000 - 60


def test_settle_does_not_mutate_input():
    s = new_game(1)
    h = state_hash(s)
    settle(s)
    assert state_hash(s) == h


def test_s_ctrl_last_is_computed_after_margin_loop():
    s0 = new_game(1)
    for i in (1, 2):
        s0.firms[i].seats = 2
    s0.cash = 0
    s0.debt = 80000
    s, events = settle(s0)
    assert [f.seats for f in s.firms] == [0, 0, 1, 0]
    assert s.s_ctrl_last == sum(f.share for f in s.firms if f.seats >= 2)
    assert s.s_ctrl_last == 0
