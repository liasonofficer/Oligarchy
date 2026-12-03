"""Political offices, lobby and PR (spec v2 sections 6.2 counter-lobby, 6.7). Integers only.

Every action function validates first and raises Rejected(reason) on an illegal call (the input
state is never touched), otherwise returns (new_state, events). AP is charged by the engine.
"""
from formulas import lobby_di, pr_amount, quash_amount
from state import clone

REGULATOR, ATTORNEY_GENERAL, SENATE = 0, 1, 2


class Rejected(Exception):
    def __init__(self, reason):
        Exception.__init__(self, reason)
        self.reason = reason


def _office(state, o):
    if o not in (0, 1, 2):
        raise Rejected("badOffice")
    return state.offices[o]


def capture(state, o):
    """Spec 6.7 capture: spends Influence, Loyalty = 70. Blocked while the recapture cooldown runs."""
    off = _office(state, o)
    cfg = state.cfg
    if off.held:
        raise Rejected("officeAlreadyHeld")
    if off.cooldown > 0:
        raise Rejected("recaptureBlocked")
    if state.influence < cfg.capture_cost[o]:
        raise Rejected("insufficientInfluence")
    s = clone(state)
    s.influence -= cfg.capture_cost[o]
    s.offices[o].held = 1
    s.offices[o].loyalty = cfg.loyalty_start
    return s, [("officeCaptured", o)]


def reinforce(state, o):
    """+25 Loyalty for 5000, capped at 100."""
    off = _office(state, o)
    cfg = state.cfg
    if not off.held:
        raise Rejected("officeNotHeld")
    if state.cash < cfg.reinforce_cost:
        raise Rejected("insufficientCash")
    s = clone(state)
    s.cash -= cfg.reinforce_cost
    s.offices[o].loyalty = min(cfg.loyalty_cap, s.offices[o].loyalty + cfg.reinforce_gain)
    return s, [("reinforced", o, s.offices[o].loyalty)]


def set_retainer(state, o, on):
    """A11: a toggle, allowed for an office not held (pre-arm); paid only while held."""
    _office(state, o)
    s = clone(state)
    s.offices[o].retainer_on = 1 if on else 0
    return s, [("retainerSet", o, s.offices[o].retainer_on)]


def lobby(state, x):
    """Spend X (1000 <= X <= cash); Influence += lobby_di(X, heat), capped."""
    cfg = state.cfg
    if x < cfg.lobby_min:
        raise Rejected("lobbyTooSmall")
    if x > state.cash:
        raise Rejected("insufficientCash")
    s = clone(state)
    di = lobby_di(x, s.heat, cfg)
    s.cash -= x
    s.influence = min(cfg.influence_cap, s.influence + di)
    return s, [("lobby", x, di)]


def pr_spin(state):
    """A10: at most one use per quarter. u = uses in the previous 4 quarters (q-4..q-1)."""
    cfg = state.cfg
    if state.cash < cfg.pr_cost:
        raise Rejected("insufficientCash")
    if state.q in state.pr_log:
        raise Rejected("prUsedThisQuarter")
    s = clone(state)
    u = sum(1 for k in s.pr_log if s.q - 4 <= k < s.q)
    amount = pr_amount(u, cfg)
    s.cash -= cfg.pr_cost
    s.heat = max(0, s.heat - amount)
    s.pr_log.append(s.q)
    return s, [("prSpin", amount)]


def use_power(state, o, target=None):
    """Active power, max once per office per quarter (spec 6.7 and 6.10 step 3)."""
    off = _office(state, o)
    cfg = state.cfg
    if not off.held:
        raise Rejected("officeNotHeld")
    if off.used_this_q:
        raise Rejected("powerUsedThisQuarter")
    cap = cfg.power_cap[o]
    if cap and off.uses >= cap:
        raise Rejected("powerCapReached")
    if o == REGULATOR:
        # A8: target must be a valid firm that is not player-controlled.
        if target not in (0, 1, 2, 3):
            raise Rejected("badTarget")
        if state.firms[target].seats >= 2:
            raise Rejected("targetControlled")
        s = clone(state)
        s.heat += cfg.audit_heat
        s.firms[target].audit_timer = cfg.audit_timer
        ev = [("targetedAudit", target)]
    elif o == ATTORNEY_GENERAL:
        if state.cash < cfg.quash_cost:
            raise Rejected("insufficientCash")
        amount = quash_amount(state.quash_uses + 1, cfg)
        if amount is None:
            raise Rejected("powerCapReached")
        s = clone(state)
        s.cash -= cfg.quash_cost
        s.heat = max(0, s.heat - amount)
        s.quash_uses += 1
        ev = [("quashProbe", amount)]
    else:
        s = clone(state)
        s.cash += cfg.subsidy_cash
        s.heat += cfg.subsidy_heat
        s.subsidy_uses += 1
        ev = [("emergencySubsidy", cfg.subsidy_cash)]
    s.offices[o].uses += 1
    s.offices[o].used_this_q = 1
    return s, ev


def counter_lobby(state):
    """Spec 6.2 / 6.7 AI phase. C4 hits the held office with the highest capture cost for -10 Loyalty
    when the last-settlement controlled share is above 5000. A9: only while C4 is not player-controlled.
    Not blocked by a paid retainer; stacks with decay."""
    cfg = state.cfg
    if cfg.calibration:
        return state, []
    if state.firms[3].seats >= 2 or state.s_ctrl_last <= cfg.counter_lobby_share_above:
        return state, []
    held = [i for i, o in enumerate(state.offices) if o.held]
    if not held:
        return state, []
    target = held[0]
    for i in held[1:]:
        if cfg.capture_cost[i] > cfg.capture_cost[target]:
            target = i
    s = clone(state)
    off = s.offices[target]
    off.loyalty = max(0, off.loyalty - cfg.counter_lobby_loyalty)
    return s, [("counterLobby", target, off.loyalty)]


def loyalty_decay_and_loss(state):
    """Heat phase step 2: -10 Loyalty on each held office whose retainer was not paid, then lose any
    held office below 50 (cooldown 2). Returns (new_state, events, lost_office_indices)."""
    s = clone(state)
    cfg = s.cfg
    ev = []
    lost = []
    for i, off in enumerate(s.offices):
        if off.held and not off.paid:
            off.loyalty = max(0, off.loyalty - cfg.loyalty_decay)
    for i, off in enumerate(s.offices):
        if off.held and off.loyalty < cfg.loyalty_lose_below:
            off.held = 0
            off.loyalty = 0
            off.paid = 0
            off.cooldown = cfg.recapture_cooldown
            lost.append(i)
            ev.append(("officeLost", i))
    return s, ev, lost


def tenure_tick(state):
    s = clone(state)
    for off in s.offices:
        if off.held:
            off.tenure += 1
    return s
