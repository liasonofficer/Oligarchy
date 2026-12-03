"""Settlement (spec v2 sections 6.3, 6.4, 6.6, 6.10 step 5). Integers only.

Every public function returns a new state (or a value) and never mutates its input (D3).
"""
from arith import bp, clamp, tdiv
from state import PREDATORY, GOUGE, clone

MAX_LOOP_ITERATIONS = 25


def controlled(firm):
    return firm.seats >= 2


def stance_weight(stance, cfg):
    if stance == PREDATORY:
        return cfg.weight_predatory
    if stance == GOUGE:
        return cfg.weight_gouge
    return cfg.weight_standard


def stance_mod(stance, cfg):
    if stance == PREDATORY:
        return cfg.mod_predatory_bp
    if stance == GOUGE:
        return cfg.mod_gouge_bp
    return 0


def spillover(state):
    """Per-firm spillover (bp, <= 0). A Predatory firm hits every firm not under the same controller."""
    cfg = state.cfg
    out = []
    for j, fj in enumerate(state.firms):
        total = 0
        for i, fi in enumerate(state.firms):
            if i == j or fi.stance != PREDATORY:
                continue
            if controlled(fi) and controlled(fj):
                continue  # same controller (the player)
            total += cfg.spill_predatory_bp
        out.append(max(total, cfg.spill_cap_bp))
    return out


def modifiers(state):
    """Spec 6.10 step 5.2: compute M_i for every firm and store it in firm.margin."""
    s = clone(state)
    cfg = s.cfg
    spill = spillover(s)
    n_ctrl = sum(1 for f in s.firms if controlled(f))
    senate = s.offices[2].held
    for i, f in enumerate(s.firms):
        m = cfg.base_margin[i] + stance_mod(f.stance, cfg) + spill[i]
        if controlled(f):
            if senate:
                m += cfg.senate_margin_bp
            m += cfg.synergy_bp * (n_ctrl - 1) + cfg.conglomerate_bp * max(0, n_ctrl - 2)  # PO decision 8
        if f.audit_timer > 0:
            m += cfg.audit_margin_bp
        if f.event_mod_timer > 0:
            m += f.event_mod
        f.margin = clamp(m, cfg.margin_min_bp, cfg.margin_max_bp)
    return s


def update_shares(state):
    """Spec 6.3. Returns (new_state, raw_shares)."""
    s = clone(state)
    cfg = s.cfg
    w = []
    for f in s.firms:
        boost = f.boost if f.boost_timer > 0 else 0
        w.append(f.share * stance_weight(f.stance, cfg) * (10000 + boost))
    total = sum(w)
    raw = [tdiv(wi * 10000, total) for wi in w]
    nxt = [r + tdiv((cfg.base_share[i] - r) * cfg.lambda_bp, 10000) for i, r in enumerate(raw)]
    residual = 10000 - sum(nxt)
    best = 0
    for i in range(1, len(nxt)):
        if nxt[i] > nxt[best]:  # strict: ties keep the lowest index
            best = i
    nxt[best] += residual
    for f, share in zip(s.firms, nxt):
        f.share = share
    return s, raw


def valuations(state):
    """Spec 6.10 step 5.4 using firm.margin and the new shares. Sets PiPrev := Pi afterwards."""
    s = clone(state)
    cfg = s.cfg
    for i, f in enumerate(s.firms):
        f.rev = bp(s.r_t, f.share)
        f.pi = bp(f.rev, f.margin)
        f.pi_bar = tdiv(cfg.smooth_new_bp * f.pi + cfg.smooth_prev_bp * f.pi_prev, 10000)
        f.v = max(cfg.value_floor, cfg.value_mult * f.pi_bar)
        f.vc = max(0, cfg.value_mult * f.pi_bar)
        f.fund = cfg.value_mult * bp(f.rev, cfg.base_margin[i])
    for f in s.firms:
        f.pi_prev = f.pi
    return s


def cashflow(state):
    """Spec 6.4: controlled seats/3 of Pi (signed); minority 25% payout, /3."""
    s = clone(state)
    cfg = s.cfg
    for f in s.firms:
        if f.seats >= 2:
            s.cash += tdiv(f.pi * f.seats, 3)
        elif f.seats == 1:
            s.cash += tdiv(bp(max(f.pi, 0), cfg.minority_payout_bp), 3)
    return s


def interest(state):
    s = clone(state)
    rate = s.cfg.interest_hot_bp if s.heat >= s.cfg.seat_hot_heat else s.cfg.interest_bp
    s.cash -= bp(s.debt, rate)
    return s


def pay_retainers(state):
    """Office order; pay only if held, toggled on and affordable. Skipped otherwise (no debt)."""
    s = clone(state)
    for i, o in enumerate(s.offices):
        o.paid = 0
        if o.held and o.retainer_on and s.cash >= s.cfg.retainer[i]:
            s.cash -= s.cfg.retainer[i]
            o.paid = 1
    return s


def collateral(state):
    return sum(tdiv(f.vc * f.seats, 3) for f in state.firms)


def d_max(state):
    """50% of collateral; honours the quarter-scoped ltv_bp override (A13)."""
    ltv = state.ltv_bp if state.ltv_bp > 0 else state.cfg.ltv_bp
    return bp(collateral(state), ltv)


def _pick_sale(state):
    minority = [i for i, f in enumerate(state.firms) if f.seats == 1]
    pool = minority or [i for i, f in enumerate(state.firms) if f.seats >= 2]
    best = pool[0]
    for i in pool[1:]:
        if state.firms[i].v < state.firms[best].v:  # strict: tie keeps lowest index
            best = i
    return best


def margin_call_loop(state):
    """Spec 6.6 exactly. Returns (new_state, events, iterations); iterations = sweeps + sales (A4)."""
    s = clone(state)
    cfg = s.cfg
    events = []
    iters = 0
    while True:
        if s.debt <= d_max(s) and s.cash >= 0:
            break
        if s.debt > 0 and s.cash > 0:
            pay = min(s.cash, s.debt)
            s.cash -= pay
            s.debt -= pay
            iters += 1
            events.append(("marginCallSweep", pay))
            continue
        if sum(f.seats for f in s.firms) == 0:
            if s.cash >= 0 and s.debt == 0:
                break
            s.bankrupt = 1
            events.append(("bankruptcy",))
            break
        i = _pick_sale(s)
        f = s.firms[i]
        seat_no = f.seats
        proceeds = bp(tdiv(f.v, 3), cfg.forced_sale_bp)
        s.cash += proceeds
        f.seats -= 1
        iters += 1
        events.append(("marginCallSold", i, seat_no, proceeds))
    assert iters <= MAX_LOOP_ITERATIONS, "margin loop exceeded bound"
    return s, events, iters


def settle(state):
    """Spec 6.10 step 5 in order. No Heat/DOJ, actions or events. Returns (new_state, events)."""
    s = clone(state)
    s.r_t = bp(s.r_t, 10000 + s.growth_bp)           # 5.1
    s = modifiers(s)                                  # 5.2
    s, _raw = update_shares(s)                        # 5.3
    s = valuations(s)                                 # 5.4
    s = cashflow(s)                                   # 5.5
    s = interest(s)                                   # 5.6
    s = pay_retainers(s)                              # 5.7
    events = [("sharesUpdated", tuple(f.share for f in s.firms))]
    s, ev, _iters = margin_call_loop(s)               # 5.8
    events.extend(ev)
    s.s_ctrl_last = sum(f.share for f in s.firms if controlled(f))  # after the margin loop (6.7)
    return s, events
