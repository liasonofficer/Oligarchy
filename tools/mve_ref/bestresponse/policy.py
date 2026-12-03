"""Closed-loop parametric policy: make_bot(genome) -> bots.Bot (plan section 3.2).

Observation: the visible game state only. The current event card is reached through bots.event_candidates
(the same helper the scripted bots use). Nothing here touches the hidden generator state or the card order.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import bots  # noqa: E402
from arith import bp, tdiv  # noqa: E402
from bestresponse import genome as G  # noqa: E402
from formulas import monopoly_excess, seat_price  # noqa: E402
from heat import controlled_share  # noqa: E402
from settlement import d_max  # noqa: E402
from state import GOUGE, PREDATORY  # noqa: E402

# action group orders (plan 3.1)
P_ORDERS = (
    ("PR", "SEAT", "CAPTURE", "LOBBY", "AUDIT", "QUASH", "SUBSIDY", "REINFORCE"),
    ("CAPTURE", "SEAT", "LOBBY", "AUDIT", "QUASH", "SUBSIDY", "REINFORCE", "PR"),
    ("SEAT", "PR", "QUASH", "CAPTURE", "LOBBY", "SUBSIDY", "REINFORCE", "AUDIT"),
    ("QUASH", "PR", "SUBSIDY", "CAPTURE", "SEAT", "REINFORCE", "LOBBY", "AUDIT"),
)
AG_HEAT_V2 = 55


# ------------------------------------------------------------------ helpers

def _can_spend(state, p, cost):
    return state.cash - cost >= p["reserve"]


def _room(state, p):
    return max(0, bp(d_max(state), p["ltv_use_bp"]) - state.debt)


def _plan(state, p):
    plan = p["office_plan"]
    if plan == "V2":
        return (0, 2, 1) if state.heat >= AG_HEAT_V2 else (0, 2)
    return plan


def _seat_target(state, p):
    """First eligible takeover target (plan 3.2 SEAT (a)), or None."""
    q = state.q
    if q > p["last_buy_q"]:
        return None
    for k, i in enumerate(p["targets"]):
        if q < p["slot_q"][k]:
            continue
        f = state.firms[i]
        if f.seats >= 2 or f.divest_lock > 0:
            continue
        if f.ever_divested and not p["rebuy"]:
            continue
        if f.seats == 1 and p["buy_heat_max"] < 99:
            h2 = state.cfg.seat2_heat_redivest if f.ever_divested else state.cfg.seat2_heat
            if state.heat + h2 > p["buy_heat_max"]:
                continue
        return i
    return None


def _control_prices(state, i):
    """Prices of the seats still missing for control of firm i (each at the current Heat)."""
    f = state.firms[i]
    pb = max(f.v, f.fund)
    return [seat_price(pb, n, state.heat, f.audit_timer > 0, state.cfg) for n in range(f.seats + 1, 3)]


def _shortfall_borrow(state, p, t):
    prices = _control_prices(state, t)
    rm = _room(state, p)
    for upto in (len(prices), 1):
        need = sum(prices[:upto]) + p["reserve"] - state.cash
        if need <= 0:
            return None
        if need <= rm:
            return need
    return None


def _projected_heat(state):
    cfg = state.cfg
    excess = monopoly_excess(controlled_share(state), cfg)
    stance_h = 0
    for f in state.firms:
        if f.seats >= 2:
            if f.stance == PREDATORY:
                stance_h += cfg.heat_predatory
            elif f.stance == GOUGE:
                stance_h += cfg.heat_gouge
    cooling = cfg.cooling_base + (cfg.cooling_regulator if state.offices[0].held else 0)
    return state.heat + excess + stance_h - cooling


def _retainer_candidates(state, p):
    cfg = state.cfg
    paid = 0
    out = []
    for o, off in enumerate(state.offices):
        if off.held and (p["retainer_mask"] >> o) & 1:
            want = state.cash - paid - cfg.retainer[o] >= p["reserve"]
            if want:
                paid += cfg.retainer[o]
        else:
            want = False
        if bool(off.retainer_on) != want:
            out.append(("setRetainer", o, want))
    return out


# ------------------------------------------------------------------ finance

def _finance(state, p):
    out = []
    late = state.q >= p["stance_switch_q"]
    for i, f in enumerate(state.firms):
        if f.seats >= 2:
            want = (p["stance_late"] if late else p["stance_early"])[i]
            if state.heat >= p["stance_heat_cap"]:
                want = 0
            if f.stance != want:
                out.append(("setStance", i, want))
    out.extend(_retainer_candidates(state, p))
    t = _seat_target(state, p)
    mode = p["borrow_mode"]
    if mode == 1 and t is not None:
        need = _shortfall_borrow(state, p, t)
        if need is not None:
            out.append(("borrow", need))
    elif mode == 2 and state.q < p["repay_from_q"]:
        r = _room(state, p)
        if r >= 1:
            out.append(("borrow", r))
    if state.q >= p["repay_from_q"] and not any(a[0] == "borrow" for a in out):
        pending = sum(_control_prices(state, t)) if t is not None else 0
        k = min(state.debt, state.cash - p["reserve"] - pending)
        if k >= 1:
            out.append(("repay", k))
    out.append(("endFinance",))
    return out


# ------------------------------------------------------------------ action groups

def _g_pr(state, p):
    cfg = state.cfg
    metric = _projected_heat(state) if p["pr_heat_proj"] else state.heat
    if metric >= p["pr_heat_min"] and state.q not in state.pr_log and _can_spend(state, p, cfg.pr_cost):
        return [("prSpin",)]
    return []


def _g_seat(state, p):
    out = []
    if state.q > p["last_buy_q"]:
        return out
    cfg = state.cfg
    t = _seat_target(state, p)
    if t is not None and _can_spend(state, p, bots.seat_cost(state, t)):
        out.append(("buySeat", t))
    if p["seat3_mode"] and state.influence >= cfg.seat3_influence:
        for i, f in enumerate(state.firms):
            if f.seats == 2 and f.divest_lock == 0 and _can_spend(state, p, bots.seat_cost(state, i)):
                out.append(("buySeat", i))
    if p["minority"]:
        cands = []
        for i, f in enumerate(state.firms):
            if f.seats == 0 and f.divest_lock == 0:
                cost = bots.seat_cost(state, i)
                if state.cash >= cost + 10000:
                    cands.append((cost, i))
        cands.sort()
        for _c, i in cands:
            out.append(("buySeat", i))
    return out


def _g_capture(state, p):
    o = bots.next_office(state, _plan(state, p))
    if o is not None and state.influence >= state.cfg.capture_cost[o]:
        return [("captureOffice", o)]
    return []


def _g_lobby(state, p):
    mode = p["lobby_mode"]
    order = _plan(state, p)
    if mode == 0 or state.q > p["lobby_until_q"] or not bots.any_unheld(state, order):
        return []
    t = _seat_target(state, p)
    hold = bots.seat_cost(state, t) if (p["lobby_hold_seat"] and t is not None) else 0
    budget = state.cash - p["reserve"] - hold
    pending = any(state.firms[i].seats < 2 for i in p["targets"])
    if pending and p["lobby_pre_ctrl_cap"] > 0:
        x = min(p["lobby_pre_ctrl_cap"], budget)
    elif mode == "ALL":
        x = budget
    elif mode == "SPLIT":
        x = tdiv(budget, 2) if state.ap >= 2 else budget
        if x < state.cfg.lobby_min:
            x = budget
    else:
        x = min(mode, budget)
    if x >= state.cfg.lobby_min:
        return [("lobby", x)]
    return []


def _power_ok(state, o):
    off = state.offices[o]
    cap = state.cfg.power_cap[o]
    return bool(off.held) and not off.used_this_q and not (cap and off.uses >= cap)


def _audit_target(state, p):
    if p["audit_mode"] == 1:
        for i in p["targets"]:
            if state.firms[i].seats < 2:
                return i
        return None
    best = None
    for i, f in enumerate(state.firms):
        if f.seats < 2 and (best is None or f.share > state.firms[best].share):
            best = i
    return best


def _g_audit(state, p):
    if p["audit_mode"] == 0 or not _power_ok(state, 0) or state.heat > p["audit_heat_max"]:
        return []
    t = _audit_target(state, p)
    return [("usePower", 0, t)] if t is not None else []


def _g_quash(state, p):
    cfg = state.cfg
    if (_power_ok(state, 1) and state.heat >= p["quash_heat_min"] and _can_spend(state, p, cfg.quash_cost)
            and state.quash_uses < len(cfg.quash_heat)):
        return [("usePower", 1)]
    return []


def _g_subsidy(state, p):
    if p["subsidy_heat_max"] >= 0 and _power_ok(state, 2) and state.heat <= p["subsidy_heat_max"] \
            and state.q >= p["subsidy_from_q"]:
        return [("usePower", 2)]
    return []


def _g_reinforce(state, p):
    if p["reinforce_below"] <= 0 or not _can_spend(state, p, state.cfg.reinforce_cost):
        return []
    weak = [(off.loyalty, i) for i, off in enumerate(state.offices) if off.held and off.loyalty < p["reinforce_below"]]
    if not weak:
        return []
    weak.sort()
    return [("reinforce", weak[0][1])]


GROUP_FN = {"PR": _g_pr, "SEAT": _g_seat, "CAPTURE": _g_capture, "LOBBY": _g_lobby, "AUDIT": _g_audit,
            "QUASH": _g_quash, "SUBSIDY": _g_subsidy, "REINFORCE": _g_reinforce}


def _actions(state, p):
    if state.ap < 1:
        return [("advance",)]
    out = []
    for name in P_ORDERS[p["ap_priority"]]:
        out.extend(GROUP_FN[name](state, p))
    out.append(("advance",))
    return out


# ------------------------------------------------------------------ events

def _event_key(p):
    rule = p["event_rule"]
    if rule == 0:
        return bots.key_lowest_heat
    if rule == 1:
        return bots.key_political
    if rule == 2:
        return bots.key_aggressive
    hp, ip = p["heat_price"], p["inf_price"]

    def priced(d, choice):
        return (d["cash"] + ip * (d["inf"] + d["loy"]) - hp * d["heat"], -d["heat"], d["cash"],
                1 if choice == "A" else 0)
    return priced


def make_bot(genome, name=None):
    """Bot for a genome. The bot holds no per-game state, so one instance can play many seeds."""
    p = G.decode(genome)
    return bots.Bot(name or ("br_" + G.genome_id(genome)), _event_key(p),
                    lambda s: _finance(s, p), lambda s: _actions(s, p))
