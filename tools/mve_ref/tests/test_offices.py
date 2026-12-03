import pytest

import engine
import offices
from engine import reduce
from offices import Rejected
from state import state_hash, STANDARD
from spec_v2 import new_game


class NoEffectEvents(object):
    options = staticmethod(lambda state, card: ["A", "B"])
    resolve = staticmethod(lambda state, card, choice: (state, []))


@pytest.fixture(autouse=True)
def stub_events(monkeypatch):
    monkeypatch.setattr(engine, "events", NoEffectEvents)


def actions_phase(seed=1):
    s = new_game(seed)
    s, _ = reduce(s, ("chooseEvent", "A"))
    s, _ = reduce(s, ("endFinance",))
    return s


def hold(s, o, loyalty=100, retainer=True):
    s.offices[o].held = 1
    s.offices[o].loyalty = loyalty
    s.offices[o].retainer_on = 1 if retainer else 0


def next_actions(s):
    """Advance through the auto phases and the next event/finance phases to the next Actions phase."""
    s, _ = reduce(s, ("advance",))
    assert s.phase == "event"
    s, _ = reduce(s, ("chooseEvent", "A"))
    s, _ = reduce(s, ("endFinance",))
    return s


def rejected(ev):
    return [e for e in ev if e[0] == "rejected"]


def test_capture_spends_influence_sets_loyalty():
    s = actions_phase()
    s.influence = 30
    s, ev = reduce(s, ("captureOffice", 0))
    assert s.offices[0].held == 1 and s.offices[0].loyalty == 70 and s.influence == 5
    s2, ev = reduce(s, ("captureOffice", 0))
    assert ev == [("rejected", "officeAlreadyHeld")]
    s2, ev = reduce(s, ("captureOffice", 5))
    assert ev == [("rejected", "badOffice")]


def test_capture_costs_by_office():
    s = actions_phase()
    s.influence = 39
    assert reduce(s, ("captureOffice", 1))[1] == [("rejected", "insufficientInfluence")]
    s.influence = 54
    assert reduce(s, ("captureOffice", 2))[1] == [("rejected", "insufficientInfluence")]
    s.influence = 55
    s2, _ = reduce(s, ("captureOffice", 2))
    assert s2.influence == 0


def test_recapture_blocked_two_quarters_after_loss():
    s = actions_phase()
    s.offices[1].held = 1
    s.offices[1].loyalty = 50   # decays to 40 in the Heat phase: lost
    s.influence = 100
    s, _ = reduce(s, ("advance",))
    assert s.offices[1].held == 0 and s.offices[1].cooldown == 2
    s, _ = reduce(s, ("chooseEvent", "A"))
    s, _ = reduce(s, ("endFinance",))
    s2, ev = reduce(s, ("captureOffice", 1))
    assert ev == [("rejected", "recaptureBlocked")]
    s = next_actions(s)
    assert s.offices[1].cooldown == 1
    assert reduce(s, ("captureOffice", 1))[1] == [("rejected", "recaptureBlocked")]
    s = next_actions(s)
    assert s.offices[1].cooldown == 0
    s2, ev = reduce(s, ("captureOffice", 1))
    assert not rejected(ev) and s2.offices[1].held == 1


def test_U15_reinforce_caps_at_100():
    s = actions_phase()
    hold(s, 0, loyalty=90, retainer=False)
    s, ev = reduce(s, ("reinforce", 0))
    assert s.offices[0].loyalty == 100 and s.cash == 15000
    s = actions_phase()
    hold(s, 0, loyalty=40, retainer=False)
    s, _ = reduce(s, ("reinforce", 0))
    assert s.offices[0].loyalty == 65


def test_reinforce_rules():
    s = actions_phase()
    assert reduce(s, ("reinforce", 0))[1] == [("rejected", "officeNotHeld")]
    hold(s, 0, 70)
    s.cash = 4999
    assert reduce(s, ("reinforce", 0))[1] == [("rejected", "insufficientCash")]


def test_U16_retainer_paid_counter_lobby_70_to_60():
    s = actions_phase()
    hold(s, 1, loyalty=70, retainer=True)
    s.s_ctrl_last = 5100
    s, _ = reduce(s, ("advance",))
    assert s.offices[1].paid == 1
    assert s.offices[1].loyalty == 60 and s.offices[1].held == 1


def test_counter_lobby_hits_highest_cost_office_and_stacks_with_decay():
    s = actions_phase()
    hold(s, 0, 70, retainer=False)
    hold(s, 2, 70, retainer=False)
    s.s_ctrl_last = 5001
    s, _ = reduce(s, ("advance",))
    assert s.offices[0].loyalty == 60            # decay only
    assert s.offices[2].loyalty == 50            # counter-lobby -10 and decay -10


def test_counter_lobby_conditions():
    s = actions_phase()
    hold(s, 2, 70)
    s.s_ctrl_last = 5000
    assert offices.counter_lobby(s)[1] == []
    s.s_ctrl_last = 5100
    s.firms[3].seats = 2                          # A9: C4 player-controlled -> no counter-lobby
    assert offices.counter_lobby(s)[1] == []
    s.firms[3].seats = 0
    assert offices.counter_lobby(s)[0].offices[2].loyalty == 60


def test_retainer_prearm_then_paid_after_capture_A11():
    s = new_game(1)
    s, _ = reduce(s, ("chooseEvent", "A"))
    s, _ = reduce(s, ("setRetainer", 1, True))          # pre-arm while not held
    assert s.offices[1].retainer_on == 1
    s, _ = reduce(s, ("endFinance",))
    s.influence = 40
    s, _ = reduce(s, ("captureOffice", 1))
    cash = s.cash
    s, _ = reduce(s, ("advance",))
    assert s.offices[1].loyalty == 70 and s.offices[1].paid == 1   # no decay: paid in first quarter


def test_unpaid_new_office_decays_in_first_heat_phase():
    s = actions_phase()
    s.influence = 40
    s, _ = reduce(s, ("captureOffice", 1))
    s, _ = reduce(s, ("advance",))
    assert s.offices[1].loyalty == 60 and s.offices[1].tenure == 1


def test_retainer_skipped_when_unaffordable_still_decays():
    s = actions_phase()
    hold(s, 1, 70)
    s.cash = 0
    s.firms[0].seats = 0   # no income; keep a minority seat to avoid bankruptcy paths
    s.firms[1].seats = 1
    s, _ = reduce(s, ("advance",))
    assert s.offices[1].paid == 0 and s.offices[1].loyalty == 60


def test_lobby_rules_and_cap():
    s = actions_phase()
    assert reduce(s, ("lobby", 999))[1] == [("rejected", "lobbyTooSmall")]
    assert reduce(s, ("lobby", 20001))[1] == [("rejected", "insufficientCash")]
    s2, ev = reduce(s, ("lobby", 4000))
    assert ev == [("lobby", 4000, 9)] and s2.influence == 19 and s2.cash == 16000
    s.heat = 50
    s2, ev = reduce(s, ("lobby", 15000))
    assert ev == [("lobby", 15000, 15)]       # Xe = 10000 -> 15
    s.influence = 99
    s2, _ = reduce(s, ("lobby", 20000))
    assert s2.influence == 100


def test_pr_spin_series_and_once_per_quarter():
    s = actions_phase()
    s.cash = 1000000
    seen = []
    for _ in range(6):
        s2, ev = reduce(s, ("prSpin",))
        seen.append(ev[0][1])
        assert reduce(s2, ("prSpin",))[1] == [("rejected", "prUsedThisQuarter")]
        s = next_actions(s2)
        s.heat = 90          # keep Heat from clamping the reduction
    assert seen == [15, 12, 9, 6, 3, 3]


def test_pr_every_other_quarter():
    s = actions_phase()
    s.cash = 1000000
    seen = []
    for k in range(7):
        if k % 2 == 0:
            s.heat = 90
            s, ev = reduce(s, ("prSpin",))
            seen.append(ev[0][1])
        s = next_actions(s)
    assert seen == [15, 12, 9, 9]


def test_pr_heat_floor_and_cost():
    s = actions_phase()
    s.heat = 4
    s2, ev = reduce(s, ("prSpin",))
    assert s2.heat == 0 and s2.cash == 12000


def test_U11_quash_three_uses_then_rejected():
    s = actions_phase()
    hold(s, 1, 100)
    s.cash = 500000
    got = []
    for k in range(3):
        s.heat = 50
        s, ev = reduce(s, ("usePower", 1))
        got.append(ev[0][1])
        assert s.heat == 50 - ev[0][1]
        s2, ev2 = reduce(s, ("usePower", 1))   # second use in the same quarter
        assert ev2 == [("rejected", "powerUsedThisQuarter")]
        s = next_actions(s)
    assert got == [15, 10, 5]
    h = state_hash(s)
    s2, ev = reduce(s, ("usePower", 1))
    assert ev == [("rejected", "powerCapReached")] and state_hash(s2) == h
    assert s.quash_uses == 3


def test_quash_needs_cash():
    s = actions_phase()
    hold(s, 1, 100)
    s.cash = 7999
    assert reduce(s, ("usePower", 1))[1] == [("rejected", "insufficientCash")]


def test_U11_subsidy_third_use_rejected():
    s = actions_phase()
    hold(s, 2, 100)
    for k in range(2):
        s.heat = 10
        cash = s.cash
        s, ev = reduce(s, ("usePower", 2))
        assert s.cash == cash + 12000 and s.heat == 25
        s = next_actions(s)
    h = state_hash(s)
    s2, ev = reduce(s, ("usePower", 2))
    assert ev == [("rejected", "powerCapReached")] and state_hash(s2) == h


def test_power_requires_office_held():
    s = actions_phase()
    for o in (0, 1, 2):
        assert reduce(s, ("usePower", o, 1))[1] == [("rejected", "officeNotHeld")]


def test_targeted_audit_rules_A8():
    s = actions_phase()
    hold(s, 0, 100)
    s.cash = 100000
    assert reduce(s, ("usePower", 0))[1] == [("rejected", "badTarget")]
    assert reduce(s, ("usePower", 0, 9))[1] == [("rejected", "badTarget")]
    assert reduce(s, ("usePower", 0, 0))[1] == [("rejected", "targetControlled")]
    s.firms[1].seats = 1                       # minority-held is allowed
    s2, ev = reduce(s, ("usePower", 0, 1))
    assert ev == [("targetedAudit", 1)] and s2.heat == 13 and s2.firms[1].audit_timer == 2
    assert reduce(s2, ("usePower", 0, 2))[1] == [("rejected", "powerUsedThisQuarter")]


def test_audit_timer_two_quarters_of_margin_penalty():
    s = actions_phase()
    hold(s, 0, 100)
    s, _ = reduce(s, ("usePower", 0, 3))
    assert s.firms[3].audit_timer == 2
    s, _ = reduce(s, ("advance",))
    assert s.firms[3].audit_timer == 1
    s = next_actions(s)
    s, _ = reduce(s, ("advance",))
    assert s.firms[3].audit_timer == 0


def test_U17_buy_seat_with_two_held_buys_seat_three():
    s = actions_phase()
    s.cash = 100000
    s.influence = 15
    s, ev = reduce(s, ("buySeat", 0))
    assert ev[0] == ("seatBought", 0, 3, 16000)
    assert s.firms[0].seats == 3 and s.influence == 0
    s = actions_phase()
    s.cash = 100000
    s.influence = 14
    assert reduce(s, ("buySeat", 0))[1] == [("rejected", "insufficientInfluence")]
    assert reduce(s, ("buySeat", 0, 3))[1] == [("rejected", "malformedAction")]


def test_loyalty_never_negative_and_office_state_pure():
    s = actions_phase()
    hold(s, 2, 5, retainer=False)
    s2, _, lost = offices.loyalty_decay_and_loss(s)
    assert s2.offices[2].loyalty == 0 and lost == [2]
    assert s.offices[2].loyalty == 5 and s.offices[2].held == 1
