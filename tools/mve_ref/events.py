"""Event deck (spec v2 section 6.9; plan A12-A14). Integers only, pure functions (D3).

Quarter-scoped fields written here (growth_bp, ltv_bp, boost, event_mod and their timers) are read by
settlement.settle(). Resetting growth_bp to cfg.growth_bp and ltv_bp to 0 after the quarter is the
engine's job (heat-phase timer step); firm boost/event_mod expire via their timers.
"""
from arith import bp
from state import clone

CARDS = {
    1: "Whistleblower Leak",
    2: "AI Compute Boom",
    3: "Midterm Election Cycle",
    4: "Credit Crunch",
    5: "Senate Antitrust Hearing",
    6: "Offshore IP Loophole",
    7: "Data Center Power Shortage",
    8: "Investigative Profile",
    9: "Unionization Drive",
    10: "Sovereign Wealth Co-Investment",
    11: "Rival Outage Crisis",
    12: "Macro Soft Patch",
}


def _cost(state, card):
    """Return (cash_cost, influence_cost) of option A."""
    if card in (1, 2):
        return 4000, 0
    if card == 3:
        return 5000, 0
    if card == 4:
        return bp(state.debt, 500), 0
    if card == 5:
        return 0, 10
    if card in (7, 8):
        return 3000, 0
    return 0, 0


def options(state, card):
    assert card in CARDS, "unknown card %r" % (card,)
    if card == 12:
        return ["A"]
    cash, infl = _cost(state, card)
    if cash > state.cash or infl > state.influence:
        return ["B"]
    return ["A", "B"]


def _add_heat(s, n):
    s.heat = max(0, s.heat + n)


def _add_boost(f, amount):
    f.boost = (f.boost + amount) if f.boost_timer > 0 else amount
    f.boost_timer = max(f.boost_timer, 1)


def _add_mod(f, amount, timer):
    f.event_mod = (f.event_mod + amount) if f.event_mod_timer > 0 else amount
    f.event_mod_timer = max(f.event_mod_timer, timer)


def _controlled(s):
    return [f for f in s.firms if f.seats >= 2]


def resolve(state, card, choice):
    """Apply card `card` with `choice`. Returns (new_state, events); input is never mutated."""
    assert card in CARDS, "unknown card %r" % (card,)
    if card == 12:
        choice = "A"  # non-choice, mapped to chooseEvent(A)
    if choice not in options(state, card):
        raise ValueError("choice %r not offered for card %d" % (choice, card))
    s = clone(state)
    a = choice == "A"
    ctrl = _controlled(s)  # resolved at event time (A12)
    cash, infl = _cost(s, card)
    if a:
        s.cash -= cash
        s.influence -= infl

    if card == 1:
        if not a:
            _add_heat(s, 10)
    elif card == 2:
        s.growth_bp, s.growth_timer = 700, 1
        if a:
            for f in ctrl:
                _add_boost(f, 1000)
    elif card == 3:
        if a:
            s.influence = min(100, s.influence + 12)  # Influence cap 100 (spec 6.1)
            _add_heat(s, 3)
        else:
            for o in s.offices:
                if o.held:
                    o.loyalty = max(0, o.loyalty - 10)
    elif card == 4:
        if not a:
            s.ltv_bp, s.ltv_timer = 3500, 1
    elif card == 5:
        if not a:
            _add_heat(s, 8)
    elif card == 6:
        if a:
            s.cash += 6000
            _add_heat(s, 8)
        else:
            _add_heat(s, -2)
    elif card == 7:
        for f in s.firms:
            if a and f.seats >= 2:
                continue
            _add_mod(f, -300, 1)
    elif card == 8:
        if not a:
            _add_heat(s, 6)
            s.influence = max(0, s.influence - 5)
    elif card == 9:
        if a:
            for f in ctrl:
                _add_mod(f, -200, 2)
        else:
            _add_heat(s, 7)
    elif card == 10:
        if a:
            s.cash += 8000
            _add_heat(s, 5)
    elif card == 11:
        target = None
        for i, f in enumerate(s.firms):
            if f.seats < 2 and (target is None or f.share > s.firms[target].share):
                target = i
        if target is not None:
            _add_boost(s.firms[target], -2000)
        if a:
            for f in ctrl:
                _add_boost(f, 1000)
            _add_heat(s, 4)
    elif card == 12:
        s.growth_bp, s.growth_timer = 0, 1
    return s, [("event", card, choice)]
