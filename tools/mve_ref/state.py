"""Game state (spec v2 sections 4, 6.1, 6.2) and canonical hashing (plan A19). Integers only."""
import copy
import hashlib
import json
from dataclasses import dataclass, field, fields, is_dataclass

from arith import bp
from config import DEFAULT, Config
from rng import SplitMix64, shuffle12

STANDARD, PREDATORY, GOUGE = 0, 1, 2
PHASES = ("event", "finance", "actions", "aiRivals", "settlement", "heatDoj", "runOver")
N_FIRMS = 4
N_OFFICES = 3  # 0 Regulator, 1 Attorney General, 2 Senate Chair


@dataclass
class Firm:
    share: int = 0          # S_i, bp
    seats: int = 0          # seats held by the player (a prefix 0..3)
    stance: int = STANDARD
    margin: int = 0         # M_i from the last modifiers() call
    rev: int = 0
    pi: int = 0
    pi_prev: int = 0
    pi_bar: int = 0
    v: int = 0              # price/score value, floored
    vc: int = 0             # collateral value, no floor
    fund: int = 0
    audit_timer: int = 0
    defense_timer: int = 0
    divest_lock: int = 0
    ever_divested: int = 0
    boost: int = 0          # share-weight boost (bp), active while boost_timer > 0
    boost_timer: int = 0
    event_mod: int = 0      # margin event mod (bp), active while event_mod_timer > 0
    event_mod_timer: int = 0


@dataclass
class Office:
    held: int = 0
    loyalty: int = 0
    retainer_on: int = 0    # toggle
    paid: int = 0           # retainer paid in the latest settlement
    tenure: int = 0
    cooldown: int = 0       # recapture cooldown (quarters)
    uses: int = 0           # active-power uses over the run
    used_this_q: int = 0


@dataclass
class GameState:
    seed: int = 0
    rng_state: int = 0
    deck: list = field(default_factory=list)
    deck_pos: int = 0
    phase: str = "event"
    q: int = 0
    ap: int = 2
    finance_actions: int = 0
    r_t: int = 0
    growth_bp: int = 0
    growth_timer: int = 0
    cash: int = 0
    debt: int = 0
    influence: int = 0
    heat: int = 0
    ltv_bp: int = 0          # quarter-scoped override; 0 = none (A13)
    ltv_timer: int = 0
    s_ctrl_last: int = 0     # controlled share at last settlement
    bankrupt: int = 0
    firms: list = field(default_factory=list)
    offices: list = field(default_factory=list)
    quash_uses: int = 0
    subsidy_uses: int = 0
    pr_log: list = field(default_factory=list)   # quarters in which PR was used
    event_log: list = field(default_factory=list)  # (card, choice) pairs flattened
    indicted: int = 0        # M3a: set by the Heat phase when Heat >= 100
    score: int = 0           # M3a: final score (0 for a lost run), set at runOver
    doj_rolls: int = 0       # M3a: number of DOJ draws performed (A3 invariant)
    cfg: Config = field(default=DEFAULT, repr=False, compare=False)


def new_game(seed, cfg=DEFAULT, deck=None):
    """Spec 6.1/6.2 start state. A2: always shuffle (11 draws), then overwrite if a deck is injected."""
    rng = SplitMix64(seed)
    shuffled = shuffle12(rng)
    if deck is not None:
        assert len(deck) == 12
        shuffled = list(deck)
    firms = []
    for i in range(N_FIRMS):
        rev = bp(cfg.r0, cfg.base_share[i])
        pi = bp(rev, cfg.base_margin[i])
        pi_bar = pi  # PiPrev = Pi_0, so the 60/40 blend returns Pi_0 exactly
        firms.append(Firm(
            share=cfg.base_share[i], seats=2 if i == 0 else 0, margin=cfg.base_margin[i],
            rev=rev, pi=pi, pi_prev=pi, pi_bar=pi_bar,
            v=max(cfg.value_floor, cfg.value_mult * pi_bar),
            vc=max(0, cfg.value_mult * pi_bar),
            fund=cfg.value_mult * bp(rev, cfg.base_margin[i]),
        ))
    return GameState(
        seed=seed, rng_state=rng.state, deck=shuffled, deck_pos=0, phase="event", q=0,
        ap=cfg.ap_per_quarter, r_t=cfg.r0, growth_bp=cfg.growth_bp,
        cash=cfg.cash0, debt=cfg.debt0, influence=cfg.influence0, heat=cfg.heat0,
        s_ctrl_last=cfg.base_share[0],
        firms=firms, offices=[Office() for _ in range(N_OFFICES)], cfg=cfg,
    )


def clone(state):
    """Deep copy (D3). Config is frozen, so sharing it is safe."""
    return copy.deepcopy(state)


def to_plain(obj):
    if is_dataclass(obj) and not isinstance(obj, type):
        return {f.name: to_plain(getattr(obj, f.name)) for f in fields(obj) if f.name != "cfg"}
    if isinstance(obj, (list, tuple)):
        return [to_plain(x) for x in obj]
    assert isinstance(obj, (int, str)), "non-canonical type %r" % type(obj)
    return obj


def canonical_json(state):
    return json.dumps(to_plain(state), sort_keys=True, separators=(",", ":"))


def state_hash(state):
    return hashlib.sha256(canonical_json(state).encode("utf-8")).hexdigest()
