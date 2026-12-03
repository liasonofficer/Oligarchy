import json

from settlement import d_max, collateral
from state import canonical_json, state_hash, clone
from spec_v2 import new_game
from arith import tdiv


def test_U4_start_table():
    s = new_game(1)
    assert sum(f.share for f in s.firms) == 10000
    assert [f.pi for f in s.firms] == [4000, 3000, 6000, 6600]
    assert [f.v for f in s.firms] == [48000, 36000, 72000, 79200]
    assert [f.pi_prev for f in s.firms] == [4000, 3000, 6000, 6600]
    assert [f.seats for f in s.firms] == [2, 0, 0, 0]
    assert tdiv(s.firms[0].v * s.firms[0].seats, 3) == 32000
    assert collateral(s) == 32000
    assert d_max(s) == 16000
    assert (s.cash, s.debt, s.influence, s.heat, s.q, s.ap) == (20000, 0, 10, 5, 0, 2)


def test_new_game_deck_draws_and_injection():
    a = new_game(1)
    assert sorted(a.deck) == list(range(1, 13))
    b = new_game(1, deck=[8] + [c for c in range(1, 13) if c != 8])
    assert b.deck[0] == 8
    assert b.rng_state == a.rng_state  # same 11 draws consumed (A2)


def test_state_hash_stable_and_sensitive():
    assert state_hash(new_game(1)) == state_hash(new_game(1))
    s = new_game(1)
    h = state_hash(s)
    s.cash += 1
    assert state_hash(s) != h
    assert state_hash(new_game(2)) != h


def test_canonical_json_compact_sorted_ints():
    text = canonical_json(new_game(1))
    assert " " not in text
    data = json.loads(text)
    assert list(data) == sorted(data)
    assert "." not in text.replace('"', "")


def test_clone_is_deep():
    s = new_game(1)
    c = clone(s)
    c.firms[0].seats = 0
    c.deck.append(99)
    assert s.firms[0].seats == 2 and len(s.deck) == 12
