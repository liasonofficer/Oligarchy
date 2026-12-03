"""Random-play candidate generator and random player (plan M4). Integers only.

The player owns a SplitMix64 that is separate from the game RNG stored in the state, so it never
perturbs the game's draw sequence. Candidates deliberately include some actions the engine will
reject (over-limit amounts, locked purchases, ...): the engine must reject them with the state
unchanged.
"""
from rng import SplitMix64
from settlement import d_max

AMOUNTS = (1000, 2000, 5000, 10000)
FINANCE_ATTEMPT_CAP = 30
ACTION_ATTEMPT_CAP = 12


def _menu(maximum):
    """Discrete amount menu: fixed amounts up to `maximum`, `maximum` itself, and maximum + 1
    (always over the limit, so it exercises the rejection path)."""
    out = [a for a in AMOUNTS if a <= maximum]
    if maximum >= 1 and maximum not in out:
        out.append(maximum)
    out.append(maximum + 1)
    return out


def legal_actions(state):
    """Candidate actions for the current phase (a superset of the legal ones is allowed)."""
    ph = state.phase
    if ph == "event":
        return [("chooseEvent", "A"), ("chooseEvent", "B")]
    if ph == "finance":
        out = []
        for i, f in enumerate(state.firms):
            if f.seats >= 2:
                for st in (0, 1, 2):
                    out.append(("setStance", i, st))
        for o in range(3):
            out.append(("setRetainer", o, True))
            out.append(("setRetainer", o, False))
        room = max(0, d_max(state) - state.debt)
        for k in _menu(room):
            out.append(("borrow", k))
        for k in _menu(min(state.cash, state.debt)):
            out.append(("repay", k))
        out.append(("endFinance",))
        return out
    if ph == "actions":
        out = []
        lob = [a for a in AMOUNTS if a <= state.cash]
        if state.cash >= 1000 and state.cash not in lob:
            lob.append(state.cash)
        lob.append(state.cash + 1)
        lob.append(500)  # below the minimum: rejected
        for k in lob:
            out.append(("lobby", k))
        for i in range(4):
            out.append(("buySeat", i))
        for o in range(3):
            out.append(("captureOffice", o))
            out.append(("reinforce", o))
        for t in range(4):
            out.append(("usePower", 0, t))
        out.append(("usePower", 1))
        out.append(("usePower", 2))
        out.append(("prSpin",))
        out.append(("endActions",))
        out.append(("advance",))
        return out
    return []


END_ACTIONS = ("endFinance", "endActions", "advance")


def _weight(action, profile):
    """Integer sampling weight. Profile 0 uniform, 1 expansionist, 2 political, 3 lobbyist."""
    name = action[0]
    if profile == 1 and name in ("borrow", "buySeat", "setStance"):
        return 3
    if profile == 3:
        # lobbyist: pile up Influence without spending it (exercises the Influence cap)
        if name == "lobby":
            return 6
        if name in ("captureOffice", "reinforce"):
            return 0
        return 1
    if profile == 2 and name in ("lobby", "captureOffice", "usePower", "reinforce", "setRetainer"):
        return 3
    return 1


class RandomPlayer(object):
    def __init__(self, seed):
        self.rng = SplitMix64(seed)
        self.profile = self.rng.bounded(4)
        self._key = None
        self._attempts = 0

    def choose(self, state):
        cands = legal_actions(state)
        if not cands:
            return ("advance",)
        if state.phase == "event":
            return cands[self.rng.bounded(len(cands))]
        key = (state.q, state.phase)
        if key != self._key:
            self._key = key
            self._attempts = 0
        self._attempts += 1
        ends = [a for a in cands if a[0] in END_ACTIONS]
        cap = FINANCE_ATTEMPT_CAP if state.phase == "finance" else ACTION_ATTEMPT_CAP
        if self._attempts >= cap or self.rng.bounded(6) == 0:
            return ends[self.rng.bounded(len(ends))]
        body = [a for a in cands if a[0] not in END_ACTIONS]
        weights = [_weight(a, self.profile) for a in body]
        pick = self.rng.bounded(sum(weights))
        for a, w in zip(body, weights):
            if pick < w:
                return a
            pick -= w
        return body[-1]
