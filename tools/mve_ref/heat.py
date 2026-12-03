"""Heat and DOJ phase (spec v2 sections 6.8, 6.10 step 6, 6.11). Integers only."""
from arith import bp, tdiv
from formulas import doj_p, monopoly_excess
from offices import loyalty_decay_and_loss, tenure_tick
from rng import SplitMix64
from settlement import margin_call_loop
from state import GOUGE, PREDATORY, clone


def controlled_share(state):
    return sum(f.share for f in state.firms if f.seats >= 2)


def position_score(state):
    """Spec 6.11 score formula on the state as it stands: cash + sum tdiv(V*seats, 3) - debt
    + tenure_score * officeTenure - heat_score_weight * heat."""
    cfg = state.cfg
    equity = sum(tdiv(f.v * f.seats, 3) for f in state.firms)
    tenure = sum(o.tenure for o in state.offices)
    return (state.cash + equity - state.debt + cfg.tenure_score * tenure
            - cfg.heat_score_weight * state.heat)


def lost_run_score(state):
    """Spec 6.11 (PO rule): a lost run scores min(0, S), S evaluated at the moment of loss."""
    return min(0, position_score(state))


def final_score(state):
    """Spec 6.11. Surviving run: S. Lost run (bankrupt or indicted): min(0, S)."""
    if state.bankrupt or state.indicted:
        return lost_run_score(state)
    return position_score(state)


def _draw_doj(s, r):
    if r is not None:
        return r
    rng = SplitMix64(s.rng_state)
    r = rng.bounded(10000)
    s.rng_state = rng.state
    return r


def _pick_divest_firm(state):
    """Controlled firm with the largest V (tie lowest index); else the largest minority; else None."""
    for pool in ([i for i, f in enumerate(state.firms) if f.seats >= 2],
                 [i for i, f in enumerate(state.firms) if f.seats == 1]):
        if pool:
            best = pool[0]
            for i in pool[1:]:
                if state.firms[i].v > state.firms[best].v:  # strict: tie keeps lowest index
                    best = i
            return best
    return None


def divest(state):
    """Spec 6.8 Divestiture. Returns (new_state, events, firm_index_or_None). A6: no seats, no effect."""
    i = _pick_divest_firm(state)
    if i is None:
        return state, [], None
    s = clone(state)
    cfg = s.cfg
    f = s.firms[i]
    seat_no = f.seats
    proceeds = bp(tdiv(f.v, 3), cfg.divest_proceeds_bp)
    f.seats -= 1
    to_debt = min(proceeds, s.debt)
    s.debt -= to_debt
    s.cash += proceeds - to_debt
    s.heat = max(0, s.heat - cfg.divest_heat)
    f.divest_lock = cfg.divest_lock
    f.ever_divested = 1
    return s, [("divestiture", i, seat_no, proceeds)], i


def decrement_timers(state, skip_firms=(), skip_offices=()):
    """Spec 6.10 step 6.6 with A1: timers set during this Heat phase are not decremented now.
    Quarter-scoped overrides (growth, LTV) are cleared once their timer is spent (or unset)."""
    s = clone(state)
    cfg = s.cfg
    for i, f in enumerate(s.firms):
        if f.audit_timer > 0:
            f.audit_timer -= 1
        if f.defense_timer > 0:
            f.defense_timer -= 1
        if f.divest_lock > 0 and i not in skip_firms:
            f.divest_lock -= 1
        if f.event_mod_timer > 0:
            f.event_mod_timer -= 1
        if f.event_mod_timer == 0:
            f.event_mod = 0
        if f.boost_timer > 0:
            f.boost_timer -= 1
        if f.boost_timer == 0:
            f.boost = 0
    for i, o in enumerate(s.offices):
        if o.cooldown > 0 and i not in skip_offices:
            o.cooldown -= 1
        o.used_this_q = 0
    if s.growth_timer > 0:
        s.growth_timer -= 1
    if s.growth_timer == 0:
        s.growth_bp = cfg.growth_bp
    if s.ltv_timer > 0:
        s.ltv_timer -= 1
    if s.ltv_timer == 0:
        s.ltv_bp = 0
    return s


def _lose(s, events, reason):
    s.score = lost_run_score(s)
    s.phase = "runOver"
    events.append(("runLost", reason))
    events.append(("runOver", s.score))
    return s, events


def heat_phase(state, r=None):
    """Spec 6.10 step 6 in order. r: injectable DOJ roll (default: one bounded(10000) draw from the
    state RNG, A3). Returns (new_state, events)."""
    s = clone(state)
    cfg = s.cfg
    ev = []

    # 1. Heat update
    excess = monopoly_excess(controlled_share(s), cfg)
    stance_h = 0
    for f in s.firms:
        if f.seats >= 2:
            if f.stance == PREDATORY:
                stance_h += cfg.heat_predatory
            elif f.stance == GOUGE:
                stance_h += cfg.heat_gouge
    cooling = cfg.cooling_base + (cfg.cooling_regulator if s.offices[0].held else 0)
    s.heat = max(0, s.heat + excess + stance_h - cooling)
    ev.append(("heatUpdated", s.heat))

    # 2. Loyalty decay, then office loss
    s, lev, lost = loyalty_decay_and_loss(s)
    ev.extend(lev)

    # 3. Indictment (before the DOJ draw; no draw)
    if s.heat >= cfg.indict_heat:
        s.indicted = 1
        return _lose(s, ev, "indicted")

    # 4. DOJ draw and possible Divestiture
    p = doj_p(s.heat, s.offices[1].held, cfg)
    roll = _draw_doj(s, r)
    s.doj_rolls += 1
    hit = roll < p
    ev.append(("dojRoll", p, roll, hit))
    skip_firms = ()
    if hit:
        s, dev, i = divest(s)
        ev.extend(dev)
        if i is not None:
            skip_firms = (i,)
            s, mev, _iters = margin_call_loop(s)
            ev.extend(mev)
            s.s_ctrl_last = controlled_share(s)
            if s.bankrupt:
                return _lose(s, ev, "bankrupt")

    # 5. Office tenure
    s = tenure_tick(s)

    # 6. Timers
    s = decrement_timers(s, skip_firms, tuple(lost))

    # 7. Scoring or next quarter
    if s.q >= cfg.quarters:
        s.score = final_score(s)
        s.phase = "runOver"
        ev.append(("runOver", s.score))
    else:
        s.q += 1
        s.ap = cfg.ap_per_quarter
        s.finance_actions = 0
        s.phase = "event"
    return s, ev
