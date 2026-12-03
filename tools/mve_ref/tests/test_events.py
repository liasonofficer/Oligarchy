import pytest

from arith import bp
from events import CARDS, options, resolve
from state import state_hash
from spec_v2 import new_game


def base():
    s = new_game(1)
    s.cash, s.debt, s.influence, s.heat = 20000, 10000, 30, 20
    s.firms[0].seats = 2   # controlled (C1)
    s.firms[1].seats = 1   # minority, not independent
    return s


def run(card, ch, s=None):
    s = s or base()
    h = state_hash(s)
    n, ev = resolve(s, card, ch)
    assert state_hash(s) == h  # purity
    assert ev == [("event", card, ch)]
    return n


def test_cards_table():
    assert sorted(CARDS) == list(range(1, 13))


@pytest.mark.parametrize("card", range(1, 12))
def test_options_both_when_affordable(card):
    assert options(base(), card) == ["A", "B"]


def test_card12_options_single():
    assert options(base(), 12) == ["A"]


def test_c1_A():
    n = run(1, "A"); assert (n.cash, n.heat) == (16000, 20)

def test_c1_B():
    n = run(1, "B"); assert (n.cash, n.heat) == (20000, 30)

def test_c2_A():
    n = run(2, "A")
    assert (n.growth_bp, n.cash) == (700, 16000)
    assert (n.firms[0].boost, n.firms[0].boost_timer) == (1000, 1)
    assert [f.boost_timer for f in n.firms[1:]] == [0, 0, 0]

def test_c2_B():
    n = run(2, "B")
    assert (n.growth_bp, n.cash) == (700, 20000)
    assert all(f.boost_timer == 0 for f in n.firms)

def test_c3_A():
    n = run(3, "A"); assert (n.cash, n.influence, n.heat) == (15000, 42, 23)

def test_c3_B():
    s = base()
    s.offices[0].held, s.offices[0].loyalty = 1, 50
    s.offices[1].loyalty = 50  # not held
    n = run(3, "B", s)
    assert (n.offices[0].loyalty, n.offices[1].loyalty) == (40, 50)

def test_c4_A_fee():
    n = run(4, "A"); assert n.cash == 20000 - bp(10000, 500) and n.ltv_bp == 0

def test_c4_A_no_debt():
    s = base(); s.debt = 0
    n = run(4, "A", s); assert n.cash == 20000

def test_c4_B():
    n = run(4, "B"); assert (n.ltv_bp, n.cash) == (3500, 20000)

def test_c5_A():
    n = run(5, "A"); assert (n.influence, n.heat) == (20, 20)

def test_c5_B():
    n = run(5, "B"); assert (n.influence, n.heat) == (30, 28)

def test_c6_A():
    n = run(6, "A"); assert (n.cash, n.heat) == (26000, 28)

def test_c6_B():
    n = run(6, "B"); assert n.heat == 18

def test_c6_B_heat_floor():
    s = base(); s.heat = 1
    assert run(6, "B", s).heat == 0

def test_c7_A_controlled_exempt():
    n = run(7, "A")
    assert n.cash == 17000
    assert (n.firms[0].event_mod_timer, n.firms[0].event_mod) == (0, 0)
    for f in n.firms[1:]:
        assert (f.event_mod, f.event_mod_timer) == (-300, 1)

def test_c7_B_all_firms():
    n = run(7, "B")
    assert n.cash == 20000
    assert all((f.event_mod, f.event_mod_timer) == (-300, 1) for f in n.firms)

def test_c8_A():
    n = run(8, "A"); assert (n.cash, n.heat, n.influence) == (17000, 20, 30)

def test_c8_B():
    n = run(8, "B"); assert (n.heat, n.influence) == (26, 25)

def test_c8_B_influence_floor():
    s = base(); s.influence = 3
    assert run(8, "B", s).influence == 0

def test_c9_A():
    n = run(9, "A")
    assert (n.firms[0].event_mod, n.firms[0].event_mod_timer) == (-200, 2)
    assert all(f.event_mod_timer == 0 for f in n.firms[1:])

def test_c9_B():
    n = run(9, "B")
    assert n.heat == 27 and all(f.event_mod_timer == 0 for f in n.firms)

def test_c10_A():
    n = run(10, "A"); assert (n.cash, n.heat) == (28000, 25)

def test_c10_B():
    n = run(10, "B"); assert (n.cash, n.heat) == (20000, 20)

def test_c11_A():
    s = base()
    n = run(11, "A", s)
    # independents are firms 2 and 3 (seats 0); base shares tie-break picks the highest, lowest index
    tgt = max((i for i in (2, 3)), key=lambda i: (s.firms[i].share, -i))
    assert n.firms[tgt].boost == -2000 and n.firms[tgt].boost_timer == 1
    assert (n.firms[0].boost, n.firms[0].boost_timer) == (1000, 1)
    assert n.heat == 24

def test_c11_B_forced_only():
    s = base()
    n = run(11, "B", s)
    assert sorted(f.boost for f in n.firms) == [-2000, 0, 0, 0]
    assert n.heat == 20 and n.firms[0].boost_timer == 0

def test_c11_one_seat_firm_is_independent():
    s = base(); s.firms[1].share = 1000; s.firms[2].share = s.firms[3].share = 2000
    s.firms[2].seats = 1   # minority seat in C3: still independent (spec 6.4)
    n = run(11, "B", s)
    assert n.firms[2].boost == -2000 and n.firms[3].boost == 0


def test_c11_tie_lowest_index():
    s = base(); s.firms[1].share = 1000; s.firms[2].share = s.firms[3].share = 2000
    n = run(11, "B", s)
    assert n.firms[2].boost == -2000 and n.firms[3].boost == 0

def test_c11_no_independent_firm():
    # independent = fewer than 2 seats (spec 6.4); a firm is only exempt when the player controls it
    s = base()
    s.firms[1].seats = s.firms[2].seats = s.firms[3].seats = 2
    n = run(11, "A", s)
    assert all(f.boost == 1000 for f in n.firms)
    assert n.heat == 24

def test_c12_forced():
    s = base(); s.growth_bp = 200
    for ch in ("A", "B"):
        n = run(12, "A", s)
        assert n.growth_bp == 0
    assert resolve(s, 12, "B")[0].growth_bp == 0

@pytest.mark.parametrize("card,field,val", [
    (1, "cash", 3999), (2, "cash", 3999), (3, "cash", 4999), (5, "influence", 9),
    (7, "cash", 2999), (8, "cash", 2999)])
def test_unaffordable_A_offers_only_B(card, field, val):
    s = base(); setattr(s, field, val)
    assert options(s, card) == ["B"]
    with pytest.raises(ValueError):
        resolve(s, card, "A")

def test_c4_unaffordable_fee():
    s = base(); s.debt, s.cash = 100000, 4999
    assert options(s, 4) == ["B"]
    s.cash = 5000
    assert options(s, 4) == ["A", "B"]

def test_exact_cost_affordable():
    s = base(); s.cash = 4000
    assert options(s, 1) == ["A", "B"]
    assert resolve(s, 1, "A")[0].cash == 0
