import pytest

from spec_v2 import (monopoly_excess, lobby_di, doj_p, seat_price, fund,
                     pr_amount, quash_amount)
from config import Config, SPEC_V2 as DEFAULT


def test_U2_monopoly_excess():
    assert [monopoly_excess(s) for s in (6000, 4000, 4099, 10000)] == [10, 0, 0, 30]
    assert monopoly_excess(1000) == 0


def test_U3_lobby_di():
    assert [lobby_di(x, 5) for x in (4000, 10000, 20000)] == [9, 15, 21]
    assert lobby_di(15000, 50) == 15


def test_U5_c2_seat_prices():
    pb = 36000
    assert seat_price(pb, 1, 5, False) == 13200
    assert seat_price(pb, 2, 5, False) == 16800
    assert seat_price(pb, 2, 49, False) == 16800
    assert seat_price(pb, 2, 50, False) == 20400
    assert seat_price(pb, 3, 5, False) == 12000
    assert seat_price(pb, 1, 5, True) == 11220


def test_U5_bad_seat():
    with pytest.raises(ValueError):
        seat_price(36000, 4, 5, False)


def test_U6_c3_seat_prices():
    pb = 72000
    assert [seat_price(pb, n, 5, False) for n in (1, 2, 3)] == [26400, 33600, 24000]


def test_U7_cheap_seat_exploit_closed():
    f = fund(29110, 2000)
    assert f == 69864
    pb = max(15000, f)
    assert seat_price(pb, 1, 5, False) == 25616


def test_U9_doj_p():
    assert [doj_p(h, False) for h in (60, 61, 75, 99)] == [0, 200, 3000, 7800]
    assert [doj_p(h, True) for h in (75, 85)] == [1000, 3000]
    assert doj_p(200, False) == 10000
    assert doj_p(10, True) == 0


def test_U12_pr_and_quash_amounts():
    assert [pr_amount(u) for u in range(6)] == [15, 12, 9, 6, 3, 3]
    assert [quash_amount(k) for k in (1, 2, 3)] == [15, 10, 5]
    assert quash_amount(4) is None


def test_config_defaults_and_frozen():
    assert DEFAULT.lambda_bp == 2500 and DEFAULT.ltv_bp == 5000
    assert (DEFAULT.seat1_mult_bp, DEFAULT.seat2_mult_bp, DEFAULT.seat3_mult_bp) == (11000, 14000, 10000)
    assert sum(DEFAULT.base_share) == 10000
    with pytest.raises(Exception):
        DEFAULT.lambda_bp = 1
    assert Config(lambda_bp=3000).lambda_bp == 3000


def test_tuned_defaults_and_spec_v2_preset():
    """PO decision 12: DEFAULT is the round-3 bundle; SPEC_V2 keeps the original spec values."""
    from config import DEFAULT as D, SPEC_V2 as S
    assert (D.synergy_bp, D.seat1_mult_bp, D.seat2_mult_bp, D.seat3_mult_bp) == (100, 11013, 13400, 9950)
    assert D.retainer == (2310, 3850, 4620) and D.heat_score_weight == 200 and D.doj_slope_bp == 300
    assert (D.monopoly_slope, D.seat2_heat, D.cooling_base, D.ltv_bp, D.conglomerate_bp) == (77, 15, 4, 5982, 400)
    assert (S.synergy_bp, S.seat1_mult_bp, S.seat2_mult_bp, S.seat3_mult_bp) == (200, 11000, 14000, 10000)
    assert S.retainer == (1500, 2500, 3000) and S.heat_score_weight == 1000 and S.doj_slope_bp == 200
    assert (S.monopoly_slope, S.seat2_heat, S.cooling_base, S.ltv_bp, S.conglomerate_bp) == (50, 12, 3, 5000, 0)
    import dataclasses
    changed = {f.name for f in dataclasses.fields(D) if getattr(D, f.name) != getattr(S, f.name)}
    assert changed == {"synergy_bp", "seat1_mult_bp", "seat2_mult_bp", "seat3_mult_bp", "retainer", "heat_score_weight",
                       "doj_slope_bp", "monopoly_slope", "seat2_heat", "cooling_base", "ltv_bp", "conglomerate_bp",
                       "reinforce_gain"}
