"""Phase machine and reducer (spec v2 sections 4, 6.5, 6.10; plan M3a). Integers only.

Actions are tagged tuples (JSON friendly):
  ("chooseEvent", "A"|"B")        ("setStance", firm, stance)    ("setRetainer", office, bool)
  ("borrow", k)                   ("repay", k)                   ("endFinance",)
  ("lobby", k)                    ("buySeat", firm)              ("captureOffice", o)
  ("reinforce", o)                ("usePower", o[, target])      ("prSpin",)
  ("endActions",)                 ("advance",)
reduce(state, action) -> (new_state, events). An illegal action returns an unchanged copy of the state
plus [("rejected", reason)]. Events are tuples whose first item is the event name.
"""
import offices
from formulas import seat_price
from heat import heat_phase, lost_run_score
from offices import Rejected
from settlement import d_max, settle
from state import GOUGE, PREDATORY, STANDARD, clone, new_game

try:
    import events
except ImportError:  # M3b not merged: STUB, to be replaced by the real events module at merge.
    class _StubEvents(object):
        """No-effect event stub: both options are always offered and nothing happens."""

        @staticmethod
        def options(state, card):
            return ["A", "B"]

        @staticmethod
        def resolve(state, card, choice):
            return state, []

    events = _StubEvents()

FINANCE_ACTIONS = ("setStance", "setRetainer", "borrow", "repay")
AP_ACTIONS = ("lobby", "buySeat", "captureOffice", "reinforce", "usePower", "prSpin")
PHASE_ACTIONS = {
    "event": ("chooseEvent",),
    "finance": FINANCE_ACTIONS + ("endFinance",),
    "actions": AP_ACTIONS + ("endActions", "advance"),
}
# arg kinds: "i" int, "b" bool or 0/1, "s" str, "o" optional int (only usePower's target)
ARG_SPECS = {
    "chooseEvent": "s", "setStance": "ii", "setRetainer": "ib", "borrow": "i", "repay": "i",
    "endFinance": "", "lobby": "i", "buySeat": "i", "captureOffice": "i", "reinforce": "i",
    "usePower": "io", "prSpin": "", "endActions": "", "advance": "",
}


def _is_int(x):
    return isinstance(x, int) and not isinstance(x, bool)


def _normalize(action):
    """Return a tuple (name, args...) or None when the action is malformed."""
    if not isinstance(action, (tuple, list)) or not action or not isinstance(action[0], str):
        return None
    name = action[0]
    spec = ARG_SPECS.get(name)
    if spec is None:
        return None
    args = tuple(action[1:])
    if spec == "io":
        if len(args) == 1:
            args = args + (None,)
        spec = "io"
    if len(args) != len(spec):
        return None
    for a, k in zip(args, spec):
        if k == "i" and not _is_int(a):
            return None
        if k == "s" and not isinstance(a, str):
            return None
        if k == "b" and not (isinstance(a, bool) or a in (0, 1)):
            return None
        if k == "o" and not (a is None or _is_int(a)):
            return None
    return (name,) + args


def _rejected(state, reason):
    return clone(state), [("rejected", reason)]


def _firm(state, i):
    if i not in (0, 1, 2, 3):
        raise Rejected("badFirm")
    return state.firms[i]


def current_card(state):
    """Card of the current quarter: deck[q - 1] (a fresh game at q == 0 is about to play Q1)."""
    return state.deck[max(state.q, 1) - 1]


# ---------------------------------------------------------------- phase handlers

def _choose_event(state, choice):
    s = clone(state)
    if s.q == 0:
        s.q = 1
    card = current_card(s)
    if s.cfg.calibration:
        offered = ["A", "B"]
    else:
        offered = list(events.options(s, card))
    if choice not in offered:
        raise Rejected("choiceNotOffered")
    ev = [("eventDrawn", card, choice)]
    if not s.cfg.calibration:
        s, rev = events.resolve(s, card, choice)
        ev.extend(rev)
    s.phase = "finance"
    s.finance_actions = 0
    return s, ev


def _set_stance(state, i, stance):
    f = _firm(state, i)
    if stance not in (STANDARD, PREDATORY, GOUGE):
        raise Rejected("badStance")
    if f.seats < 2:
        raise Rejected("firmNotControlled")
    s = clone(state)
    s.firms[i].stance = stance
    return s, [("stanceSet", i, stance)]


def _borrow(state, k):
    room = max(0, d_max(state) - state.debt)
    if k < 1 or k > room:
        raise Rejected("borrowOutOfRange")
    s = clone(state)
    s.cash += k
    s.debt += k
    return s, [("borrowed", k)]


def _repay(state, k):
    if k < 1 or k > min(state.cash, state.debt):
        raise Rejected("repayOutOfRange")
    s = clone(state)
    s.cash -= k
    s.debt -= k
    return s, [("repaid", k)]


def _buy_seat(state, i):
    """Spec 6.5. The player always buys seat n+1 (fixed prefix order)."""
    f = _firm(state, i)
    cfg = state.cfg
    if f.seats >= 3:
        raise Rejected("allSeatsHeld")
    if f.divest_lock > 0:
        raise Rejected("divestLock")
    seat_no = f.seats + 1
    price = seat_price(max(f.v, f.fund), seat_no, state.heat, f.audit_timer > 0, cfg)
    if state.cash < price:
        raise Rejected("insufficientCash")
    if seat_no == 3 and state.influence < cfg.seat3_influence:
        raise Rejected("insufficientInfluence")
    s = clone(state)
    g = s.firms[i]
    was_independent = g.seats < 2           # A7: tested before the purchase resolves
    s.cash -= price
    if seat_no == 3:
        s.influence -= cfg.seat3_influence
    g.seats = seat_no
    ev = [("seatBought", i, seat_no, price)]
    if seat_no == 2:
        s.heat += cfg.seat2_heat_redivest if g.ever_divested else cfg.seat2_heat
        g.stance = STANDARD
        ev.append(("controlGained", i))
    if i == 2 and was_independent:
        g.defense_timer = cfg.defense_timer
    return s, ev


def _spend_ap(state):
    if state.ap < 1:
        raise Rejected("noActionPoints")


def ai_rivals(state):
    """Spec 6.10 step 4: independent stances (6.2), then the C4 counter-lobby (A9)."""
    s = clone(state)
    cfg = s.cfg
    ev = []
    for i, f in enumerate(s.firms):
        if f.seats >= 2:
            continue
        stance = STANDARD
        if i == 2 and not cfg.calibration:
            if f.share < cfg.c3_predatory_share_below or f.defense_timer > 0:
                stance = PREDATORY
        f.stance = stance
    s, cev = offices.counter_lobby(s)
    ev.extend(cev)
    return s, ev


def run_auto_phases(state):
    """Phases 4-6 atomically: aiRivals -> settlement -> heatDoj. Bankruptcy ends the run with no
    Heat phase and no DOJ draw (A3)."""
    s = clone(state)
    ev = []
    s.phase = "aiRivals"
    s, e = ai_rivals(s)
    ev.extend(e)
    s.phase = "settlement"
    s, e = settle(s)
    ev.extend(e)
    if s.bankrupt:
        s.score = lost_run_score(s)
        s.phase = "runOver"
        ev.append(("runLost", "bankrupt"))
        ev.append(("runOver", s.score))
        return s, ev
    s.phase = "heatDoj"
    s, e = heat_phase(s)
    ev.extend(e)
    return s, ev


def _dispatch(state, act):
    name = act[0]
    if name == "chooseEvent":
        return _choose_event(state, act[1])
    if name in FINANCE_ACTIONS:
        if state.finance_actions >= state.cfg.finance_action_cap:
            raise Rejected("financeCapReached")
        if name == "setStance":
            s, ev = _set_stance(state, act[1], act[2])
        elif name == "setRetainer":
            s, ev = offices.set_retainer(state, act[1], act[2])
        elif name == "borrow":
            s, ev = _borrow(state, act[1])
        else:
            s, ev = _repay(state, act[1])
        s.finance_actions += 1
        return s, ev
    if name == "endFinance":
        s = clone(state)
        s.phase = "actions"
        return s, [("financeEnded",)]
    if name in ("endActions", "advance"):
        return run_auto_phases(state)
    # AP actions
    _spend_ap(state)
    if name == "lobby":
        s, ev = offices.lobby(state, act[1])
    elif name == "buySeat":
        s, ev = _buy_seat(state, act[1])
    elif name == "captureOffice":
        s, ev = offices.capture(state, act[1])
    elif name == "reinforce":
        s, ev = offices.reinforce(state, act[1])
    elif name == "usePower":
        s, ev = offices.use_power(state, act[1], act[2])
    else:
        s, ev = offices.pr_spin(state)
    s.ap -= 1
    return s, ev


def reduce(state, action):
    """Pure reducer. Returns (new_state, events)."""
    act = _normalize(action)
    if act is None:
        return _rejected(state, "malformedAction")
    if state.phase not in PHASE_ACTIONS or act[0] not in PHASE_ACTIONS[state.phase]:
        return _rejected(state, "wrongPhase")
    try:
        return _dispatch(state, act)
    except Rejected as r:
        return _rejected(state, r.reason)


def replay(seed, actions, cfg=None, deck=None):
    """Replay an action list from a seed. Returns (final_state, all_events)."""
    s = new_game(seed, deck=deck) if cfg is None else new_game(seed, cfg, deck=deck)
    log = []
    for a in actions:
        s, ev = reduce(s, a)
        log.extend(ev)
    return s, log
