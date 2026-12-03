"""Pure rule formulas (spec v2 sections 6.4-6.8). Integers only."""
from arith import bp, tdiv, isqrt
from config import DEFAULT


def monopoly_excess(s_ctrl, cfg=DEFAULT):
    return max(0, tdiv((s_ctrl - cfg.monopoly_floor_bp) * cfg.monopoly_slope, 10000))


def lobby_di(x, heat, cfg=DEFAULT):
    xe = tdiv(x * cfg.lobby_hot_num, cfg.lobby_hot_den) if heat >= cfg.seat_hot_heat else x
    return isqrt(tdiv(cfg.lobby_coef * xe, 10000))


def doj_p(heat, ag, cfg=DEFAULT):
    a = cfg.ag_shift if ag else 0
    return min(10000, cfg.doj_slope_bp * max(0, heat - cfg.doj_start - a))


def seat_price(pb, seat_no, heat, audited, cfg=DEFAULT):
    third = tdiv(pb, 3)
    if seat_no == 1:
        price = bp(third, cfg.seat1_mult_bp)
    elif seat_no == 2:
        hot = heat >= cfg.seat_hot_heat
        price = bp(third, cfg.seat2_mult_hot_bp if hot else cfg.seat2_mult_bp)
    elif seat_no == 3:
        price = bp(third, cfg.seat3_mult_bp)
    else:
        raise ValueError("seat_no must be 1..3")
    return bp(price, cfg.audited_price_bp) if audited else price


def fund(rev, mbase, cfg=DEFAULT):
    return cfg.value_mult * bp(rev, mbase)


def pr_amount(u, cfg=DEFAULT):
    return max(cfg.pr_floor, cfg.pr_base - cfg.pr_step * u)


def quash_amount(k, cfg=DEFAULT):
    """k = 1-based use number. Returns the Heat reduction, or None if the run cap is exhausted."""
    if k < 1 or k > len(cfg.quash_heat):
        return None
    return cfg.quash_heat[k - 1]
