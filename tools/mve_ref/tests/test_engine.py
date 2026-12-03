import pytest

import engine
from engine import reduce, replay
from rng import SplitMix64, shuffle12, MASK
from settlement import d_max
from state import state_hash, PREDATORY, STANDARD
from spec_v2 import new_game
from config import SPEC_V2

GAMMA = 0x9E3779B97F4A7C15
DECK8 = [8] + [c for c in range(1, 13) if c != 8]


class NoEffectEvents(object):
    @staticmethod
    def options(state, card):
        return ["A", "B"]

    @staticmethod
    def resolve(state, card, choice):
        return state, []


class Card8PaysEvents(object):
    """Test-local events stub for U8-full: card 8 option A charges 3000, everything else is a no-op."""

    @staticmethod
    def options(state, card):
        return ["A", "B"]

    @staticmethod
    def resolve(state, card, choice):
        if card == 8 and choice == "A":
            state.cash -= 3000
        return state, []


@pytest.fixture(autouse=True)
def stub_events(monkeypatch):
    monkeypatch.setattr(engine, "events", NoEffectEvents)


def run(s, actions):
    log = []
    for a in actions:
        s, ev = reduce(s, a)
        log.extend(ev)
    return s, log


def to_actions(s):
    s, _ = reduce(s, ("chooseEvent", "A"))
    s, _ = reduce(s, ("endFinance",))
    return s


def test_U8_full_quarter_via_reduce(monkeypatch):
    # The stub in the autouse fixture has no card-8 payment, so use a test-local stub that charges 3000.
    monkeypatch.setattr(engine, "events", Card8PaysEvents)
    s = new_game(1, deck=DECK8)
    actions = [("chooseEvent", "A"), ("setStance", 0, PREDATORY), ("borrow", 5000), ("endFinance",),
               ("lobby", 4000), ("buySeat", 1), ("advance",)]
    s, log = run(s, actions)
    assert not [e for e in log if e[0] == "rejected"]
    assert [f.share for f in s.firms] == [2393, 1901, 2854, 2852]
    assert [f.pi for f in s.firms] == [2928, 2132, 4657, 5236]
    assert [f.v for f in s.firms] == [40272, 29748, 62328, 69372]
    assert (s.cash, s.debt, s.influence, s.heat, s.q) == (6729, 5000, 19, 5, 2)
    assert d_max(s) == 18382
    assert s.phase == "event" and s.ap == 2
    # RNG draws == 12: 11 shuffle + 1 DOJ
    assert s.rng_state == (1 + 12 * GAMMA) & MASK
    assert s.doj_rolls == 1
    ref = SplitMix64(1)
    shuffle12(ref)
    ref.bounded(10000)
    assert s.rng_state == ref.state


def test_U8_full_quarter_real_events_module(monkeypatch):
    """No events stub: the real events module with deck[0] = card 8 (option A: -3000 cash)."""
    import events as real_events
    monkeypatch.setattr(engine, "events", real_events)
    s = new_game(1, deck=DECK8)
    actions = [("chooseEvent", "A"), ("setStance", 0, PREDATORY), ("borrow", 5000), ("endFinance",),
               ("lobby", 4000), ("buySeat", 1), ("advance",)]
    s, log = run(s, actions)
    assert not [e for e in log if e[0] == "rejected"]
    assert [f.share for f in s.firms] == [2393, 1901, 2854, 2852]
    assert (s.cash, s.debt, s.influence, s.heat, s.q) == (6729, 5000, 19, 5, 2)
    assert d_max(s) == 18382
    ref = SplitMix64(1)
    shuffle12(ref)
    ref.bounded(10000)
    assert s.rng_state == ref.state == (1 + 12 * GAMMA) & MASK


def test_phase_machine_order_and_wrong_phase_rejected():
    s = new_game(1)
    assert s.phase == "event"
    for a in [("borrow", 1), ("lobby", 1000), ("advance",), ("endFinance",), ("prSpin",)]:
        s2, ev = reduce(s, a)
        assert ev == [("rejected", "wrongPhase")]
        assert state_hash(s2) == state_hash(s)
    s, _ = reduce(s, ("chooseEvent", "A"))
    assert s.phase == "finance" and s.q == 1
    s2, ev = reduce(s, ("lobby", 1000))
    assert ev[0][0] == "rejected" and state_hash(s2) == state_hash(s)
    s, _ = reduce(s, ("endFinance",))
    assert s.phase == "actions"
    s2, ev = reduce(s, ("borrow", 100))
    assert ev == [("rejected", "wrongPhase")]
    s, _ = reduce(s, ("endActions",))
    assert s.phase == "event" and s.q == 2


def test_choice_must_be_offered(monkeypatch):
    class OnlyB(object):
        options = staticmethod(lambda state, card: ["B"])
        resolve = staticmethod(lambda state, card, choice: (state, []))
    monkeypatch.setattr(engine, "events", OnlyB)
    s = new_game(1)
    s2, ev = reduce(s, ("chooseEvent", "A"))
    assert ev == [("rejected", "choiceNotOffered")] and state_hash(s2) == state_hash(s)
    s2, ev = reduce(s, ("chooseEvent", "B"))
    assert s2.phase == "finance"


def test_malformed_actions_rejected_unchanged():
    s = new_game(1)
    h = state_hash(s)
    for a in [None, (), ("nope",), ("chooseEvent",), ("chooseEvent", 1), "advance", ("endActions", 1)]:
        s2, ev = reduce(s, a)
        assert ev == [("rejected", "malformedAction")] and state_hash(s2) == h
    assert state_hash(s) == h


def test_reduce_is_pure_on_success():
    s = to_actions(new_game(1))
    h = state_hash(s)
    s2, _ = reduce(s, ("lobby", 2000))
    assert state_hash(s) == h and state_hash(s2) != h


def test_finance_cap_17th_rejected():
    s = new_game(1)
    s, _ = reduce(s, ("chooseEvent", "A"))
    for k in range(16):
        s, ev = reduce(s, ("setRetainer", 0, k % 2 == 0))
        assert ev[0][0] == "retainerSet"
    assert s.finance_actions == 16
    h = state_hash(s)
    s2, ev = reduce(s, ("setStance", 0, PREDATORY))
    assert ev == [("rejected", "financeCapReached")] and state_hash(s2) == h
    s2, ev = reduce(s, ("endFinance",))
    assert s2.phase == "actions"


def test_finance_rules():
    s = new_game(1)
    s, _ = reduce(s, ("chooseEvent", "A"))
    for a, why in [(("setStance", 1, PREDATORY), "firmNotControlled"),
                   (("setStance", 9, PREDATORY), "badFirm"),
                   (("setStance", 0, 7), "badStance"),
                   (("borrow", 16001), "borrowOutOfRange"), (("borrow", 0), "borrowOutOfRange"),
                   (("repay", 1), "repayOutOfRange")]:
        s2, ev = reduce(s, a)
        assert ev == [("rejected", why)] and state_hash(s2) == state_hash(s)
    s, _ = reduce(s, ("borrow", 16000))
    assert (s.cash, s.debt) == (36000, 16000)
    s, _ = reduce(s, ("repay", 6000))
    assert (s.cash, s.debt) == (30000, 10000)
    s, _ = reduce(s, ("setStance", 0, PREDATORY))
    assert s.firms[0].stance == PREDATORY


def test_ap_limit_two_actions():
    s = to_actions(new_game(1))
    s, _ = reduce(s, ("lobby", 1000))
    s, _ = reduce(s, ("lobby", 1000))
    assert s.ap == 0
    s2, ev = reduce(s, ("lobby", 1000))
    assert ev == [("rejected", "noActionPoints")] and state_hash(s2) == state_hash(s)


def test_A14_unaffordable_actions_rejected():
    s = to_actions(new_game(1))
    s.cash = 100
    for a, why in [(("lobby", 1000), "insufficientCash"), (("buySeat", 1), "insufficientCash"),
                   (("prSpin",), "insufficientCash")]:
        s2, ev = reduce(s, a)
        assert ev == [("rejected", why)] and state_hash(s2) == state_hash(s)
    s.influence = 24
    s2, ev = reduce(s, ("captureOffice", 0))
    assert ev == [("rejected", "insufficientInfluence")]


def test_U5_buy_seat_prefix_order_and_prices():
    s = to_actions(new_game(1))
    s.cash = 100000
    s, ev = reduce(s, ("buySeat", 1))
    assert ev[0] == ("seatBought", 1, 1, 13200) and s.firms[1].seats == 1 and s.cash == 86800
    assert s.heat == 5
    s, ev = reduce(s, ("buySeat", 1))
    assert ev[0] == ("seatBought", 1, 2, 16800) and s.firms[1].seats == 2
    assert s.heat == 17  # +12 on gaining control
    assert s.firms[1].stance == STANDARD


def test_seat3_before_seat2_rejected_and_seat3_cost():
    s = to_actions(new_game(1))
    s.cash = 100000
    # C2 with 0 seats: the first purchase is seat 1, never seat 3 (no seat-index argument exists)
    s2, ev = reduce(s, ("buySeat", 1, 3))
    assert ev == [("rejected", "malformedAction")]
    s.influence = 14
    s.firms[1].seats = 2
    s2, ev = reduce(s, ("buySeat", 1))
    assert ev == [("rejected", "insufficientInfluence")] and state_hash(s2) == state_hash(s)
    s.influence = 15
    s2, ev = reduce(s, ("buySeat", 1))
    assert ev[0] == ("seatBought", 1, 3, 12000) and s2.influence == 0 and s2.firms[1].seats == 3
    s2.ap = 1
    s3, ev = reduce(s2, ("buySeat", 1))
    assert ev == [("rejected", "allSeatsHeld")]


def test_seat2_hot_price_and_audited_discount():
    s = to_actions(new_game(1))
    s.cash = 100000
    s.firms[1].seats = 1
    s.heat = 50
    _, ev = reduce(s, ("buySeat", 1))
    assert ev[0] == ("seatBought", 1, 2, 20400)
    s.heat = 5
    s.firms[1].audit_timer = 2
    s.firms[1].seats = 0
    _, ev = reduce(s, ("buySeat", 1))
    assert ev[0][3] == 11220


def test_buy_under_divest_lock_rejected():
    s = to_actions(new_game(1))
    s.cash = 100000
    s.firms[1].divest_lock = 2
    s2, ev = reduce(s, ("buySeat", 1))
    assert ev == [("rejected", "divestLock")] and state_hash(s2) == state_hash(s)


def test_seat2_after_divestiture_costs_18_heat():
    s = to_actions(new_game(1))
    s.cash = 100000
    s.firms[1].seats = 1
    s.firms[1].ever_divested = 1
    s, _ = reduce(s, ("buySeat", 1))
    assert s.heat == 5 + 18


def test_price_basis_uses_fund_not_floored_v():
    s = to_actions(new_game(1))
    s.cash = 100000
    s.firms[2].v = 15000
    s.firms[2].fund = 69864
    _, ev = reduce(s, ("buySeat", 2))
    assert ev[0][3] == 25616  # U7 through the engine


def test_c3_defense_timer_on_purchase_while_independent():
    s = to_actions(new_game(1))
    s.cash = 100000
    s, _ = reduce(s, ("buySeat", 2))
    assert s.firms[2].defense_timer == 3
    s, _ = reduce(s, ("advance",))
    # AI phase of that quarter saw the timer: C3 Predatory (stance persists in state), timer now 2
    assert s.firms[2].stance == PREDATORY and s.firms[2].defense_timer == 2


def test_c3_defense_not_set_when_c3_already_controlled():
    s = to_actions(new_game(1))
    s.cash = 100000
    s.firms[2].seats = 2
    s, _ = reduce(s, ("buySeat", 2))
    assert s.firms[2].defense_timer == 0


def test_ai_c3_predatory_rules_and_others_standard():
    s = to_actions(new_game(1))
    s.firms[2].share = 2400
    s.firms[3].share = 3600
    s.firms[1].stance = PREDATORY  # an independent firm's stance is reset by the AI
    s2, ev = engine.ai_rivals(s)
    assert [f.stance for f in s2.firms] == [STANDARD, STANDARD, PREDATORY, STANDARD]
    s.firms[2].share = 3000
    s2, _ = engine.ai_rivals(s)
    assert s2.firms[2].stance == STANDARD
    s.firms[2].defense_timer = 1
    s2, _ = engine.ai_rivals(s)
    assert s2.firms[2].stance == PREDATORY


def test_c3_defense_timeline_three_ai_phases():
    s = to_actions(new_game(1))
    s.cash = 100000
    s, _ = reduce(s, ("buySeat", 2))
    seen = []
    for _ in range(4):
        s, _ = reduce(s, ("advance",))
        seen.append((s.firms[2].stance, s.firms[2].defense_timer))
        s = to_actions(s)
        s.firms[2].share = 3000  # keep the share rule out of the way
    assert [x[0] for x in seen[:3]] == [PREDATORY] * 3 and seen[2][1] == 0
    assert seen[3][0] == STANDARD


def test_interest_600_when_heat_at_least_50():
    def cash_after(heat):
        s = to_actions(new_game(1))
        s.debt = 10000
        s.heat = heat
        s, _ = reduce(s, ("advance",))
        return s.cash
    assert cash_after(50) - cash_after(49) == -200  # bp(10000, 600) - bp(10000, 400)


def test_bankruptcy_ends_run_without_heat_phase_or_draw():
    s = to_actions(new_game(1))
    s.firms[0].seats = 0
    s.cash = 0
    s.debt = 5000
    before = s.rng_state
    s, ev = reduce(s, ("advance",))
    assert s.bankrupt == 1 and s.phase == "runOver"
    # at the end of the margin-call loop: cash -200, debt 5000, no seats (equity 0), tenure 0,
    # heat 5 -> S = -200 - 5000 - 1000*5 = -10200 < 0
    assert s.score == min(0, -200 - 5000 - 5 * 1000) == -10200
    assert s.rng_state == before and s.doj_rolls == 0
    assert not [e for e in ev if e[0] in ("dojRoll", "heatUpdated")]
    s2, ev = reduce(s, ("chooseEvent", "A"))
    assert ev == [("rejected", "wrongPhase")]


def play_quiet(seed):
    s = new_game(seed)
    actions = []
    while s.phase != "runOver":
        for a in [("chooseEvent", "A"), ("endFinance",), ("endActions",)]:
            actions.append(a)
            s, ev = reduce(s, a)
            assert not [e for e in ev if e[0] == "rejected"]
            if s.phase == "runOver":
                break
    return s, actions


def test_full_quiet_run_23_draws_and_replay():
    s, actions = play_quiet(5)
    assert s.phase == "runOver" and s.q == 12
    assert s.doj_rolls == 12
    assert s.rng_state == (5 + 23 * GAMMA) & MASK
    s2, _ = replay(5, actions, SPEC_V2)
    assert state_hash(s2) == state_hash(s)
    assert s.score > 0


def test_replay_deterministic_with_deck_injection():
    acts = [("chooseEvent", "A"), ("setStance", 0, PREDATORY), ("endFinance",), ("lobby", 2000),
            ("advance",)]
    a, _ = replay(1, acts, SPEC_V2, deck=DECK8)
    b, _ = replay(1, acts, SPEC_V2, deck=DECK8)
    assert state_hash(a) == state_hash(b)
    assert a.q == 2
