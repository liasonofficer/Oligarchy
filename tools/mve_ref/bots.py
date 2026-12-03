"""Scripted bots and the run harness (spec 9.3; plan M4; product-owner decisions). Integers only.

A bot is a Bot(name, event_key, finance, actions). Given the state, `finance` / `actions` return the
bot's candidate actions in preference order (the last one always ends the phase). The harness tries
the candidates in order and applies the first one the engine does not reject, so a shipped bot never
puts a `rejected` event in the real log. (reduce is pure and deep-copies its input, so the trial
reduce IS the copy: its result is simply kept when it is accepted.)
"""
import events as events_mod
from arith import tdiv
from engine import current_card, reduce
from formulas import seat_price
from heat import controlled_share
from settlement import d_max
from state import GOUGE, PREDATORY, STANDARD, new_game

RESERVE = 3000
STEP_CAP = 3000


# ------------------------------------------------------------------ helpers

def seat_cost(state, i):
    f = state.firms[i]
    return seat_price(max(f.v, f.fund), f.seats + 1, state.heat, f.audit_timer > 0, state.cfg)


def room(state):
    return max(0, d_max(state) - state.debt)


def can_spend(state, cost):
    """Discretionary spend keeps the cash reserve."""
    return state.cash - cost >= RESERVE


def controlled_firms(state):
    return [i for i, f in enumerate(state.firms) if f.seats >= 2]


def next_office(state, order=(0, 1, 2)):
    """First office in `order` that is not held and not on recapture cooldown."""
    for o in order:
        off = state.offices[o]
        if not off.held and off.cooldown == 0:
            return o
    return None


def any_unheld(state, order=(0, 1, 2)):
    return any(not state.offices[o].held for o in order)


# ------------------------------------------------------------------ event choice (per bot)

def _boost_sum(s, idx):
    return sum(s.firms[i].boost for i in idx if s.firms[i].boost_timer > 0)


def _mod_sum(s, idx):
    return sum(s.firms[i].event_mod for i in idx if s.firms[i].event_mod_timer > 0)


def option_deltas(state, card, choice):
    """Resolve `choice` on a copy and return the deltas versus the pre-resolution state."""
    after, _ev = events_mod.resolve(state, card, choice)
    idx = controlled_firms(state)
    return {
        "cash": after.cash - state.cash,
        "heat": after.heat - state.heat,
        "inf": after.influence - state.influence,
        "loy": sum(o.loyalty for o in after.offices) - sum(o.loyalty for o in state.offices),
        "boost": _boost_sum(after, idx) - _boost_sum(state, idx),
        "mod": _mod_sum(after, idx) - _mod_sum(state, idx),
    }


def key_lowest_heat(d, choice):
    return (-d["heat"], d["cash"], 1 if choice == "A" else 0)


def key_political(d, choice):
    return (d["inf"] + d["loy"], -d["heat"], d["cash"], 1 if choice == "A" else 0)


def key_aggressive(d, choice):
    return (d["cash"], d["boost"], -d["heat"], 1 if choice == "A" else 0)


def event_candidates(state, bot):
    card = current_card(state)
    offered = list(events_mod.options(state, card))
    scored = []
    for ch in offered:
        scored.append((bot.event_key(option_deltas(state, card, ch), ch), ch))
    scored.sort(key=lambda t: t[0], reverse=True)
    return [("chooseEvent", ch) for _k, ch in scored]


# ------------------------------------------------------------------ retainers (Political style)

def retainer_actions(state):
    """Toggle a held office's retainer ON only if cash after paying it (and the retainers already
    toggled on ahead of it, in office order) stays >= RESERVE; otherwise OFF. Unheld offices: OFF."""
    cfg = state.cfg
    paid = 0
    out = []
    for o, off in enumerate(state.offices):
        if off.held:
            want = state.cash - paid - cfg.retainer[o] >= RESERVE
            if want:
                paid += cfg.retainer[o]
        else:
            want = False
        if bool(off.retainer_on) != want:
            out.append(("setRetainer", o, want))
    return out


# ------------------------------------------------------------------ Conservative

def conservative_finance(state):
    out = []
    if state.firms[0].seats >= 2 and state.firms[0].stance != STANDARD:
        out.append(("setStance", 0, STANDARD))
    out.append(("endFinance",))
    return out


def conservative_actions(state):
    out = []
    if state.ap < 1:
        return [("advance",)]
    if state.heat >= 40 and state.q not in state.pr_log and can_spend(state, state.cfg.pr_cost):
        out.append(("prSpin",))
    cands = []
    for i, f in enumerate(state.firms):
        if f.seats == 0:
            cost = seat_cost(state, i)
            if state.cash >= cost + 10000:
                cands.append((cost, i))
    cands.sort()
    for _c, i in cands:
        out.append(("buySeat", i))
    out.append(("advance",))
    return out


# ------------------------------------------------------------------ Political

def _audit_target(state):
    """C2 if the player does not control it, else the highest-share firm not controlled (A8)."""
    if state.firms[1].seats < 2:
        return 1
    best = None
    for i, f in enumerate(state.firms):
        if f.seats < 2 and (best is None or f.share > state.firms[best].share):
            best = i
    return best


def _c2_prices(state):
    """Prices of the C2 seats still missing for control (seat 2 priced with the same basis and heat)."""
    f = state.firms[1]
    pb = max(f.v, f.fund)
    return [seat_price(pb, n, state.heat, f.audit_timer > 0, state.cfg) for n in range(f.seats + 1, 3)]


def political_finance(state):
    out = retainer_actions(state)[:]
    # Borrow the C2 shortfall (seat 1 then seat 2, real prices) when the takeover fits within D_max.
    f = state.firms[1]
    if f.seats < 2 and f.divest_lock == 0:
        prices = _c2_prices(state)
        for upto in (len(prices), 1):
            need = sum(prices[:upto]) + RESERVE - state.cash
            if need <= 0:
                break
            if need <= room(state):
                out.append(("borrow", need))
                break
    out.append(("endFinance",))
    return out


AG_HEAT_V2 = 55


def political_actions(state, offices_order=(0, 1, 2), take_c2=True, audit=True, v2=False):
    """r00 Political (frozen defaults). v2=True: Regulator -> Senate, AG only when Heat >= AG_HEAT_V2, and
    two lobbies per quarter (budget = cash - RESERVE split in two, each >= lobby_min) once C2 is controlled."""
    if state.ap < 1:
        return [("advance",)]
    cfg = state.cfg
    out = []
    if v2:
        offices_order = (0, 2, 1) if state.heat >= AG_HEAT_V2 else (0, 2)
    # (a) capture the next office in order if Influence suffices
    o = next_office(state, offices_order)
    if o is not None and state.influence >= cfg.capture_cost[o]:
        out.append(("captureOffice", o))
    # (b) control of C2 (seat 1 then seat 2) before lobbying, so lobby spend cannot starve the seat
    f = state.firms[1]
    c2_open = take_c2 and f.seats < 2 and f.divest_lock == 0
    if c2_open and can_spend(state, seat_cost(state, 1)):
        out.append(("buySeat", 1))
    # (c) else lobby while an office is still to be won, leaving the next C2 seat affordable
    if any_unheld(state, offices_order):
        hold = seat_cost(state, 1) if c2_open else 0
        if v2 and f.seats >= 2:
            budget = state.cash - RESERVE
            x = tdiv(budget, 2) if state.ap >= 2 else budget
            if x < cfg.lobby_min:
                x = budget
        else:
            x = min(10000, state.cash - RESERVE - hold)
        if x >= cfg.lobby_min:
            out.append(("lobby", x))
    # (d) Targeted Audit
    if audit and state.offices[0].held and not state.offices[0].used_this_q and state.heat <= 40:
        t = _audit_target(state)
        if t is not None:
            out.append(("usePower", 0, t))
    # (e) Quash Probe
    if state.offices[1].held and not state.offices[1].used_this_q and state.heat >= 55:
        if can_spend(state, cfg.quash_cost):
            out.append(("usePower", 1))
    # (f) Emergency Subsidy
    if state.offices[2].held and not state.offices[2].used_this_q and state.heat <= 35:
        out.append(("usePower", 2))
    # (g) Reinforce a weak office
    weak = [(off.loyalty, i) for i, off in enumerate(state.offices) if off.held and off.loyalty < 60]
    if weak and can_spend(state, cfg.reinforce_cost):
        weak.sort()
        out.append(("reinforce", weak[0][1]))
    out.append(("advance",))
    return out


# ------------------------------------------------------------------ Aggressive

def aggressive_finance(state):
    out = []
    ctrl = controlled_firms(state)
    want = PREDATORY if controlled_share(state) < 6000 else STANDARD
    for i in ctrl:
        if state.firms[i].stance != want:
            out.append(("setStance", i, want))
    r = room(state)
    if r >= 1:
        out.append(("borrow", r))
    out.append(("endFinance",))
    return out


def aggressive_actions(state):
    if state.ap < 1:
        return [("advance",)]
    out = []
    if state.heat >= 60 and state.q not in state.pr_log and can_spend(state, state.cfg.pr_cost):
        out.append(("prSpin",))
    for i in (1, 2, 3):
        f = state.firms[i]
        if f.seats >= 2 or f.divest_lock > 0:
            continue
        if can_spend(state, seat_cost(state, i)):
            out.append(("buySeat", i))
        break
    out.append(("advance",))
    return out


# ------------------------------------------------------------------ Diagnostic bots (X3; not spec bots)

def _c2_borrow(state):
    """Political's C2 takeover borrow (seat 1 then seat 2, real prices, keeping RESERVE) or None."""
    f = state.firms[1]
    if f.seats < 2 and f.divest_lock == 0:
        prices = _c2_prices(state)
        for upto in (len(prices), 1):
            need = sum(prices[:upto]) + RESERVE - state.cash
            if need <= 0:
                return None
            if need <= room(state):
                return need
    return None


def sentinel_e_finance(state):
    """C2-hold: borrow the C2 shortfall until C2 is first controlled (Q1 in most seeds; Political's own
    rule), then never borrow or repay again; Standard stances."""
    out = []
    if not state.firms[1].ever_divested:
        need = _c2_borrow(state)
        if need is not None:
            out.append(("borrow", need))
    out.append(("endFinance",))
    return out


def sentinel_e_actions(state):
    """Buy C2 seat 1 then seat 2 (Q1, or Q2 when seat 2 does not fit in Q1), then nothing (no lobby, offices, retainers, audits, PR)."""
    if state.ap < 1:
        return [("advance",)]
    out = []
    f = state.firms[1]
    if f.seats < 2 and not f.ever_divested and f.divest_lock == 0 and can_spend(state, seat_cost(state, 1)):
        out.append(("buySeat", 1))
    out.append(("advance",))
    return out


def _hold_target(state):
    """sentinel_f target: first of C2, C3 not yet controlled (seats < 2), never divested, not divest-locked."""
    for i in (1, 2):
        f = state.firms[i]
        if f.seats < 2 and not f.ever_divested and f.divest_lock == 0:
            return i
    return None


def sentinel_f_finance(state):
    """Hold C2+C3: borrow the shortfall for the current target firm's missing seats (all, else one) within
    D_max, keeping RESERVE; never repay; Standard stances."""
    out = []
    i = _hold_target(state)
    if i is not None:
        f = state.firms[i]
        pb = max(f.v, f.fund)
        prices = [seat_price(pb, n, state.heat, f.audit_timer > 0, state.cfg) for n in range(f.seats + 1, 3)]
        for upto in (len(prices), 1):
            need = sum(prices[:upto]) + RESERVE - state.cash
            if need <= 0:
                break
            if need <= room(state):
                out.append(("borrow", need))
                break
    out.append(("endFinance",))
    return out


def sentinel_f_actions(state):
    """Buy seats in C2 then C3 until both are controlled (when affordable with the reserve), else advance."""
    if state.ap < 1:
        return [("advance",)]
    out = []
    i = _hold_target(state)
    if i is not None and can_spend(state, seat_cost(state, i)):
        out.append(("buySeat", i))
    out.append(("advance",))
    return out


def political_noaudit_actions(state):
    return political_actions(state, audit=False)


def political_v2_actions(state):
    return political_actions(state, audit=False, v2=True)


# ------------------------------------------------------------------ political_v3 (PO decision 14, FX3)
# The natural Political reference (design in docs/plutocracy-br01-fix-plan.md, "Progress log (FX)"). Written by
# hand; the preset bestresponse.genome.POLITICAL_V3 reproduces it bit-exactly (state_hash test, seeds 1-20).

V3_LOBBY = 2000
V3_SUBSIDY_HEAT = 35
V3_REINFORCE_BELOW = 60


def key_priced_v3(d, choice):
    """Event value: cash + 1000 per Influence/Loyalty point - 200 per Heat point."""
    return (d["cash"] + 1000 * (d["inf"] + d["loy"]) - 200 * d["heat"], -d["heat"], d["cash"],
            1 if choice == "A" else 0)


def _pv3_target(state):
    f = state.firms[1]
    return 1 if f.seats < 2 and f.divest_lock == 0 else None


def political_v3_finance(state):
    out = retainer_actions(state)[:]                # retainer on every held office while cash stays >= RESERVE
    t = _pv3_target(state)
    borrowed = False
    if t is not None:                               # borrow the C2 control shortfall when it fits within D_max
        prices = _c2_prices(state)
        for upto in (len(prices), 1):
            need = sum(prices[:upto]) + RESERVE - state.cash
            if need <= 0:
                break
            if need <= room(state):
                out.append(("borrow", need))
                borrowed = True
                break
    if not borrowed:                                # repay debt from every spare dollar above RESERVE (from Q1)
        pending = sum(_c2_prices(state)) if t is not None else 0
        k = min(state.debt, state.cash - RESERVE - pending)
        if k >= 1:
            out.append(("repay", k))
    out.append(("endFinance",))
    return out


def political_v3_actions(state):
    if state.ap < 1:
        return [("advance",)]
    cfg = state.cfg
    out = []
    o = next_office(state, (2,))                    # Senate only
    if o is not None and state.influence >= cfg.capture_cost[o]:
        out.append(("captureOffice", o))
    t = _pv3_target(state)                           # C2 seats (re-buy allowed after a divestiture)
    if t is not None and can_spend(state, seat_cost(state, t)):
        out.append(("buySeat", t))
    if any_unheld(state, (2,)):                     # lobby 2000 a quarter until the Senate is held
        hold = seat_cost(state, t) if t is not None else 0
        x = min(V3_LOBBY, state.cash - RESERVE - hold)
        if x >= cfg.lobby_min:
            out.append(("lobby", x))
    sen = state.offices[2]                          # Subsidy at Heat <= 35 (Q1 on)
    cap = cfg.power_cap[2]
    if sen.held and not sen.used_this_q and not (cap and sen.uses >= cap) and state.heat <= V3_SUBSIDY_HEAT:
        out.append(("usePower", 2))
    weak = [(off.loyalty, i) for i, off in enumerate(state.offices) if off.held and off.loyalty < V3_REINFORCE_BELOW]
    if weak and can_spend(state, cfg.reinforce_cost):
        weak.sort()
        out.append(("reinforce", weak[0][1]))
    out.append(("advance",))
    return out


LEAN_LAST_SEAT_Q = 8
LEAN_PR_HEAT = 45


def _lean_target(state):
    """Next takeover target in order C2, C3, C4 (not controlled, not divest-locked), or None.
    After quarter LEAN_LAST_SEAT_Q no seat is bought at all."""
    if state.q > LEAN_LAST_SEAT_Q:
        return None
    for i in (1, 2, 3):
        f = state.firms[i]
        if f.seats >= 2 or f.divest_lock > 0:
            continue
        return i
    return None


def aggressive_lean_finance(state, target=_lean_target):
    out = []
    ctrl = controlled_firms(state)
    want = PREDATORY if controlled_share(state) < 6000 else STANDARD
    for i in ctrl:
        if state.firms[i].stance != want:
            out.append(("setStance", i, want))
    t = target(state)
    hold = 0                      # cash a pending seat purchase still needs on top of RESERVE
    if t is not None:
        cost = seat_cost(state, t)
        need = cost + RESERVE - state.cash
        if need > 0 and need <= room(state):
            out.append(("borrow", need))
            hold = cost
        elif need <= 0:
            hold = cost
    surplus = state.cash - RESERVE - hold
    if state.debt > 0 and surplus > 0 and not any(a[0] == "borrow" for a in out):
        out.append(("repay", min(state.debt, surplus)))
    out.append(("endFinance",))
    return out


def aggressive_lean_actions(state, target=_lean_target):
    if state.ap < 1:
        return [("advance",)]
    out = []
    if state.heat >= LEAN_PR_HEAT and state.q not in state.pr_log and can_spend(state, state.cfg.pr_cost):
        out.append(("prSpin",))
    t = target(state)
    if t is not None and can_spend(state, seat_cost(state, t)):
        out.append(("buySeat", t))
    out.append(("advance",))
    return out


V3_FIRST_Q = 9            # aggressive_v3 buys its third-firm seats only in quarters V3_FIRST_Q..V3_LAST_Q
V3_LAST_Q = 11
V3_HEAT_LIMIT = 55        # ... and only while Heat is strictly below this


def _v3_target(state):
    """aggressive_v2 target through Q8. In Q9-Q11, while fewer than 3 firms are controlled and Heat < V3_HEAT_LIMIT,
    the next seat goes to C3 first, else C4 (not controlled, not divest-locked). Never any other seat after Q8."""
    if state.q <= LEAN_LAST_SEAT_Q:
        return _lean_target(state)
    if not (V3_FIRST_Q <= state.q <= V3_LAST_Q) or state.heat >= V3_HEAT_LIMIT:
        return None
    if len(controlled_firms(state)) >= 3:
        return None
    for i in (2, 3):
        f = state.firms[i]
        if f.seats < 2 and f.divest_lock == 0:
            return i
    return None


def aggressive_v3_finance(state):
    return aggressive_lean_finance(state, _v3_target)


def aggressive_v3_actions(state):
    return aggressive_lean_actions(state, _v3_target)


V4_PR_HEAT = 55           # aggressive_v4 buys PR when Heat >= this (once per quarter, keeping RESERVE)


def aggressive_v4_finance(state):
    """Hold C2+C3 at Standard: exactly sentinel_f's borrow rule (full shortfall within D_max, never repay)."""
    return sentinel_f_finance(state)


def aggressive_v4_actions(state):
    """PR at Heat >= V4_PR_HEAT, then the next C2/C3 seat (never C4), else advance. No other actions."""
    if state.ap < 1:
        return [("advance",)]
    out = []
    if state.heat >= V4_PR_HEAT and state.q not in state.pr_log and can_spend(state, state.cfg.pr_cost):
        out.append(("prSpin",))
    i = _hold_target(state)
    if i is not None and can_spend(state, seat_cost(state, i)):
        out.append(("buySeat", i))
    out.append(("advance",))
    return out



# ------------------------------------------------------------------ aggressive_v5 (PO decision 15, FX3b)
# Derived from the BR01 finalist dfbbc2a4adfef001 (see docs/plutocracy-br01-fix-plan.md, "Progress log (FX)").
# The preset bestresponse.genome.AGGRESSIVE_V5 reproduces it bit-exactly (state_hash test, seeds 1-20).

V5_LAST_BUY_Q = 11        # no seat is bought after this quarter (dfbbc: last_buy_q 11)
V5_GOUGE_FROM_Q = 11      # every controlled firm is set to Gouge from this quarter
V5_PR_HEAT = 55           # PR Spin once per quarter when Heat >= this (keeping RESERVE)


def _v5_target(state):
    """First of C2, C3 not yet controlled (seats < 2) and not divest-locked; re-buy after a divestiture is allowed."""
    if state.q > V5_LAST_BUY_Q:
        return None
    for i in (1, 2):
        f = state.firms[i]
        if f.seats >= 2 or f.divest_lock > 0:
            continue
        return i
    return None


def aggressive_v5_finance(state):
    out = []
    want = GOUGE if state.q >= V5_GOUGE_FROM_Q else STANDARD
    for i, f in enumerate(state.firms):
        if f.seats >= 2 and f.stance != want:
            out.append(("setStance", i, want))
    t = _v5_target(state)
    if t is not None:                               # borrow the full shortfall (else one seat's) within D_max; never repay
        f = state.firms[t]
        pb = max(f.v, f.fund)
        prices = [seat_price(pb, n, state.heat, f.audit_timer > 0, state.cfg) for n in range(f.seats + 1, 3)]
        for upto in (len(prices), 1):
            need = sum(prices[:upto]) + RESERVE - state.cash
            if need <= 0:
                break
            if need <= room(state):
                out.append(("borrow", need))
                break
    out.append(("endFinance",))
    return out


def aggressive_v5_actions(state):
    """PR at Heat >= V5_PR_HEAT, then the next C2/C3 seat, then the third seat of any controlled firm once Influence
    allows (all while q <= V5_LAST_BUY_Q), else advance. No offices, lobbying, retainers or audits."""
    if state.ap < 1:
        return [("advance",)]
    cfg = state.cfg
    out = []
    if state.heat >= V5_PR_HEAT and state.q not in state.pr_log and can_spend(state, cfg.pr_cost):
        out.append(("prSpin",))
    if state.q <= V5_LAST_BUY_Q:
        t = _v5_target(state)
        if t is not None and can_spend(state, seat_cost(state, t)):
            out.append(("buySeat", t))
        if state.influence >= cfg.seat3_influence:
            for i, f in enumerate(state.firms):
                if f.seats == 2 and f.divest_lock == 0 and can_spend(state, seat_cost(state, i)):
                    out.append(("buySeat", i))
    out.append(("advance",))
    return out


# ------------------------------------------------------------------ Sentinels

def _stance_finance(stance):
    def finance(state):
        out = []
        if state.firms[0].seats >= 2 and state.firms[0].stance != stance:
            out.append(("setStance", 0, stance))
        out.append(("endFinance",))
        return out
    return finance


def passive_actions(state):
    return [("advance",)]


def sentinel_c_finance(state):
    out = []
    r = room(state)
    if r >= 1:
        out.append(("borrow", r))
    out.append(("endFinance",))
    return out


def sentinel_d_finance(state):
    out = retainer_actions(state)[:]
    out.append(("endFinance",))
    return out


def sentinel_d_actions(state):
    """Lobby/capture toward AG then Senate, then Subsidy and Quash at every legal chance."""
    if state.ap < 1:
        return [("advance",)]
    cfg = state.cfg
    out = []
    order = (1, 2)
    o = next_office(state, order)
    if o is not None and state.influence >= cfg.capture_cost[o]:
        out.append(("captureOffice", o))
    if state.offices[2].held and not state.offices[2].used_this_q:
        out.append(("usePower", 2))
    ag = state.offices[1]
    if ag.held and not ag.used_this_q and state.cash >= cfg.quash_cost:
        out.append(("usePower", 1))
    if any_unheld(state, order):
        # once AG is held keep the Quash cost in hand so lobbying does not starve it
        keep = cfg.quash_cost if ag.held else RESERVE
        x = min(10000, state.cash - keep)
        if x >= cfg.lobby_min:
            out.append(("lobby", x))
    out.append(("advance",))
    return out


# ------------------------------------------------------------------ registry

class Bot(object):
    def __init__(self, name, event_key, finance, actions):
        self.name = name
        self.event_key = event_key
        self.finance = finance
        self.actions = actions


BOTS = {
    "conservative": Bot("conservative", key_lowest_heat, conservative_finance, conservative_actions),
    "political": Bot("political", key_political, political_finance, political_actions),
    "aggressive": Bot("aggressive", key_aggressive, aggressive_finance, aggressive_actions),
    "sentinel_a": Bot("sentinel_a", key_lowest_heat, _stance_finance(GOUGE), passive_actions),
    "sentinel_b": Bot("sentinel_b", key_lowest_heat, _stance_finance(PREDATORY), passive_actions),
    "sentinel_c": Bot("sentinel_c", key_lowest_heat, sentinel_c_finance, passive_actions),
    "sentinel_d": Bot("sentinel_d", key_lowest_heat, sentinel_d_finance, sentinel_d_actions),
    # Diagnostic bots (X3): selected only by explicit name, never part of `--bots all`.
    "sentinel_e": Bot("sentinel_e", key_lowest_heat, sentinel_e_finance, sentinel_e_actions),
    "sentinel_f": Bot("sentinel_f", key_lowest_heat, sentinel_f_finance, sentinel_f_actions),
    "political_noaudit": Bot("political_noaudit", key_political, political_finance, political_noaudit_actions),
    "aggressive_lean": Bot("aggressive_lean", key_aggressive, aggressive_lean_finance, aggressive_lean_actions),
    # v2 candidates (x04): selected by name; r00 bots above stay frozen.
    "political_v2": Bot("political_v2", key_political, political_finance, political_v2_actions),
    "aggressive_v2": Bot("aggressive_v2", key_aggressive, aggressive_lean_finance, aggressive_lean_actions),
    # PO decision 14 (FX3): natural Political reference; political_v2 stays frozen as the informational novice row.
    "political_v3": Bot("political_v3", key_priced_v3, political_v3_finance, political_v3_actions),
    # v3 candidate: aggressive_v2 + a third controlled firm in Q9-11 while Heat < V3_HEAT_LIMIT.
    "aggressive_v3": Bot("aggressive_v3", key_aggressive, aggressive_v3_finance, aggressive_v3_actions),
    # v4 candidate (PO decision 10): Standard C2+C3 monopolist, PR at Heat >= V4_PR_HEAT, nothing else.
    "aggressive_v4": Bot("aggressive_v4", key_aggressive, aggressive_v4_finance, aggressive_v4_actions),
    # PO decision 15 (FX3b): dfbbc-derived Aggressive role; aggressive_v4 stays frozen.
    "aggressive_v5": Bot("aggressive_v5", key_political, aggressive_v5_finance, aggressive_v5_actions),
}
MAIN_BOTS = ("conservative", "political", "aggressive")


def candidates(state, bot):
    if state.phase == "event":
        return event_candidates(state, bot)
    if state.phase == "finance":
        return bot.finance(state)
    if state.phase == "actions":
        return bot.actions(state)
    return []


def run_game(seed, bot, cfg=None, on_step=None):
    """Play one game. Returns (final_state, log); log is a list of (action, events) for every
    accepted action. on_step(state_after, action, events) is called after each accepted action."""
    if isinstance(bot, str):
        bot = BOTS[bot]
    s = new_game(seed) if cfg is None else new_game(seed, cfg)
    log = []
    steps = 0
    while s.phase != "runOver":
        steps += 1
        assert steps <= STEP_CAP, "bot %s did not terminate on seed %d" % (bot.name, seed)
        chosen = None
        for a in candidates(s, bot):
            ns, evs = reduce(s, a)
            if not any(e[0] == "rejected" for e in evs):
                chosen = (a, ns, evs)
                break
        if chosen is None:
            # Last resort: end whatever phase this is (never emits a rejected event).
            end = {"event": None, "finance": ("endFinance",), "actions": ("advance",)}[s.phase]
            assert end is not None, "no legal event choice (seed %d)" % seed
            ns, evs = reduce(s, end)
            assert not any(e[0] == "rejected" for e in evs), "bot stuck on seed %d" % seed
            chosen = (end, ns, evs)
        a, s, evs = chosen
        log.append((a, evs))
        if on_step is not None:
            on_step(s, a, evs)
    return s, log
