"""Genome of the best-response policy family (docs/plutocracy-best-response-plan.md section 3).

A genome is a tuple of gene INDICES (ints); each gene has a fixed value grid. Everything is integer and
bounded. Gene order and grids are frozen by a snapshot test. No hidden-information access here.
"""
import hashlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

Q12 = tuple(range(1, 13))
_STANCES = (0, 1, 2)

# (name, grid). Indices into the grid are the genome entries.
GENES = (
    ("targets", ((), (1,), (1, 2), (1, 3), (2,), (2, 1), (1, 2, 3), (3,), (1, 3, 2), (2, 3))),
    ("slot_q0", Q12), ("slot_q1", Q12), ("slot_q2", Q12),
    ("last_buy_q", Q12),
    ("buy_heat_max", (30, 40, 50, 55, 60, 65, 70, 80, 99)),     # 99 = no limit
    ("rebuy", (0, 1)),
    ("seat3_mode", (0, 1)),
    ("minority", (0, 1)),
    ("reserve", (0, 1000, 3000, 5000, 8000, 12000)),
    ("borrow_mode", (0, 1, 2)),
    ("ltv_use_bp", (6000, 7000, 8000, 9000, 10000)),
    ("repay_from_q", (1, 4, 8, 10, 11, 12, 13)),
    ("stance_early0", _STANCES), ("stance_early1", _STANCES), ("stance_early2", _STANCES),
    ("stance_early3", _STANCES),
    ("stance_late0", _STANCES), ("stance_late1", _STANCES), ("stance_late2", _STANCES),
    ("stance_late3", _STANCES),
    ("stance_switch_q", tuple(range(1, 14))),
    ("stance_heat_cap", (30, 40, 50, 60, 70, 100)),
    ("office_plan", ((), (0,), (2,), (0, 2), (0, 1), (1,), (0, 2, 1), (0, 1, 2), (2, 0), (1, 2), "V2")),
    ("lobby_mode", (0, 2000, 5000, 10000, 20000, "ALL", "SPLIT")),
    ("lobby_pre_ctrl_cap", (0, 10000)),
    ("lobby_until_q", (2, 4, 6, 8, 10, 12)),
    ("lobby_hold_seat", (0, 1)),
    ("retainer_mask", tuple(range(8))),
    ("reinforce_below", (0, 50, 60, 70, 80)),
    ("audit_mode", (0, 1, 2)),
    ("audit_heat_max", (20, 30, 40, 50)),
    ("quash_heat_min", (40, 50, 55, 60, 70, 101)),
    ("subsidy_heat_max", (-1, 20, 35, 50, 65)),
    ("subsidy_from_q", (1, 6, 9, 11, 12)),
    ("pr_heat_min", (30, 40, 45, 50, 55, 60, 65, 70, 101)),
    ("pr_heat_proj", (0, 1)),
    ("event_rule", (0, 1, 2, 3)),
    ("heat_price", (0, 200, 500, 1000, 2000, 4000)),
    ("inf_price", (0, 250, 500, 1000)),
    ("ap_priority", (0, 1, 2, 3)),
)
N_GENES = len(GENES)
NAMES = tuple(n for n, _g in GENES)
GRIDS = tuple(g for _n, g in GENES)
POS = {n: i for i, n in enumerate(NAMES)}
GROUPS = {"slot_q": ("slot_q0", "slot_q1", "slot_q2"),
          "stance_early": ("stance_early0", "stance_early1", "stance_early2", "stance_early3"),
          "stance_late": ("stance_late0", "stance_late1", "stance_late2", "stance_late3")}


def validate(g):
    """Raise ValueError unless g is a tuple of N_GENES in-range int indices."""
    if not isinstance(g, tuple) or len(g) != N_GENES:
        raise ValueError("genome must be a tuple of %d indices" % N_GENES)
    for i, x in enumerate(g):
        if isinstance(x, bool) or not isinstance(x, int) or not 0 <= x < len(GRIDS[i]):
            raise ValueError("gene %s: bad index %r" % (NAMES[i], x))
    return g


def decode(g):
    """Genome -> dict of gene values (grouped genes slot_q, stance_early, stance_late become 3/4-tuples)."""
    validate(g)
    d = {NAMES[i]: GRIDS[i][x] for i, x in enumerate(g)}
    for grp, members in GROUPS.items():
        d[grp] = tuple(d.pop(m) for m in members)
    return d


def from_values(base=None, **values):
    """Build a genome from gene VALUES on top of `base` (a genome tuple; default NEUTRAL). Grouped keys
    slot_q / stance_early / stance_late take tuples. Raises ValueError for a value not on the grid."""
    g = list(NEUTRAL if base is None else base)
    flat = {}
    for k, v in values.items():
        if k in GROUPS:
            for m, x in zip(GROUPS[k], v):
                flat[m] = x
        else:
            flat[k] = v
    for k, v in flat.items():
        if k not in POS:
            raise ValueError("unknown gene %r" % k)
        grid = GRIDS[POS[k]]
        hits = [i for i, x in enumerate(grid) if x == v and type(x) == type(v)]
        if not hits:
            raise ValueError("value %r not on grid of %s" % (v, k))
        g[POS[k]] = hits[0]
    return validate(tuple(g))


def _neutral():
    vals = dict(targets=(), slot_q=(1, 1, 1), last_buy_q=12, buy_heat_max=99, rebuy=0, seat3_mode=0,
                minority=0, reserve=3000, borrow_mode=0, ltv_use_bp=10000, repay_from_q=13,
                stance_early=(0, 0, 0, 0), stance_late=(0, 0, 0, 0), stance_switch_q=13,
                stance_heat_cap=100, office_plan=(), lobby_mode=0, lobby_pre_ctrl_cap=0, lobby_until_q=12,
                lobby_hold_seat=0, retainer_mask=0, reinforce_below=0, audit_mode=0, audit_heat_max=20,
                quash_heat_min=101, subsidy_heat_max=-1, subsidy_from_q=1, pr_heat_min=101, pr_heat_proj=0,
                event_rule=0, heat_price=0, inf_price=0, ap_priority=0)
    g = [0] * N_GENES
    for grp, members in GROUPS.items():
        for m, x in zip(members, vals.pop(grp)):
            g[POS[m]] = GRIDS[POS[m]].index(x)
    for k, v in vals.items():
        g[POS[k]] = GRIDS[POS[k]].index(v)
    return tuple(g)


NEUTRAL = _neutral()


def genome_id(g):
    validate(g)
    return hashlib.sha256(",".join(str(x) for x in g).encode("ascii")).hexdigest()[:16]


def sample(rng):
    """Uniform random genome (rng: rng.SplitMix64)."""
    return tuple(rng.bounded(len(gr)) for gr in GRIDS)


def mutate(g, rng):
    """k in {1,2,3} gene changes: with probability 3/4 move the index by +/-1 (clamped), else a uniform index."""
    validate(g)
    out = list(g)
    k = 1 + rng.bounded(3)
    for _ in range(k):
        i = rng.bounded(N_GENES)
        n = len(GRIDS[i])
        if rng.bounded(4) < 3:
            step = 1 if rng.bounded(2) == 1 else -1
            out[i] = max(0, min(n - 1, out[i] + step))
        else:
            out[i] = rng.bounded(n)
    return tuple(out)


def neighbours(g):
    """Every genome that differs from g by +/-1 in exactly one gene index (fixed order)."""
    validate(g)
    out = []
    for i in range(N_GENES):
        for step in (-1, 1):
            x = g[i] + step
            if 0 <= x < len(GRIDS[i]):
                out.append(g[:i] + (x,) + g[i + 1:])
    return out


# ------------------------------------------------------------------ presets (exact reproductions, D4)

CONSERVATIVE = from_values(minority=1, pr_heat_min=40)
SENTINEL_E = from_values(targets=(1,), borrow_mode=1)
SENTINEL_F = from_values(targets=(1, 2), borrow_mode=1)
AGGRESSIVE_V4 = from_values(SENTINEL_F, pr_heat_min=55, event_rule=2)
POLITICAL_V2 = from_values(targets=(1,), rebuy=1, borrow_mode=1, office_plan="V2", lobby_mode="SPLIT",
                           lobby_pre_ctrl_cap=10000, lobby_hold_seat=1, retainer_mask=7,
                           reinforce_below=60, quash_heat_min=55, subsidy_heat_max=35, event_rule=1,
                           ap_priority=1)

PRESETS = {
    "CONSERVATIVE": CONSERVATIVE,
    "SENTINEL_E": SENTINEL_E,
    "SENTINEL_F": SENTINEL_F,
    "AGGRESSIVE_V4": AGGRESSIVE_V4,
    "POLITICAL_V2": POLITICAL_V2,
}
# PO decision 14 (FX3): the natural Political reference. Not in PRESETS: the five frozen presets plus the nine
# probes keep defining stage A, so BR01 stays reproducible. Selection: docs/plutocracy-br01-fix-plan.md "Progress log (FX)".
POLITICAL_V3 = from_values(POLITICAL_V2, office_plan=(2,), lobby_mode=2000, lobby_pre_ctrl_cap=0,
                           event_rule=3, heat_price=200, inf_price=1000, repay_from_q=1)
# PO decision 15 (FX3b): the dfbbc2a4adfef001-derived Aggressive reference (C2+C3 from Q1 with re-buy, full-shortfall borrow,
# never repay, Standard to Q10 then Gouge, seat 3 of controlled firms, no offices, PR at Heat 55, plain political event rule).
AGGRESSIVE_V5 = from_values(targets=(1, 2), last_buy_q=11, rebuy=1, seat3_mode=1, borrow_mode=1,
                            stance_late=(2, 2, 2, 2), stance_switch_q=11, pr_heat_min=55,
                            event_rule=1)
PRESETS_ALL = dict(PRESETS, POLITICAL_V3=POLITICAL_V3, AGGRESSIVE_V5=AGGRESSIVE_V5)    # presets plus role presets outside the frozen stage-A set

# Preset name -> the scripted bot it must reproduce bit-exactly (bots.BOTS key).
PRESET_BOT = {"CONSERVATIVE": "conservative", "SENTINEL_E": "sentinel_e", "SENTINEL_F": "sentinel_f",
              "AGGRESSIVE_V4": "aggressive_v4", "POLITICAL_V2": "political_v2", "POLITICAL_V3": "political_v3",
              "AGGRESSIVE_V5": "aggressive_v5"}

# ------------------------------------------------------------------ hypothesis probes (plan 3.3)

PROBES = {
    "H1": from_values(SENTINEL_F, office_plan=(0,), lobby_mode=10000, lobby_pre_ctrl_cap=10000,
                      lobby_until_q=6, lobby_hold_seat=1, pr_heat_min=60, pr_heat_proj=1),
    "H2": from_values(SENTINEL_F, stance_late=(2, 2, 2, 2), stance_switch_q=11),
    "H3": from_values(SENTINEL_F, slot_q=(1, 11, 1)),
    "H4": from_values(POLITICAL_V2, retainer_mask=0, reinforce_below=60),
    "H5": from_values(SENTINEL_F, office_plan=(0,), lobby_mode=10000, lobby_pre_ctrl_cap=10000,
                      lobby_until_q=6, lobby_hold_seat=1, audit_mode=1, audit_heat_max=50),
    "H6": from_values(POLITICAL_V2, subsidy_heat_max=65, subsidy_from_q=11),
    "H7": from_values(SENTINEL_F, borrow_mode=2, ltv_use_bp=8000, seat3_mode=1, repay_from_q=12),
    "H8": from_values(SENTINEL_F, office_plan=(1,), lobby_mode="ALL", lobby_pre_ctrl_cap=10000,
                      lobby_until_q=8, lobby_hold_seat=1, quash_heat_min=70),
    "H9": from_values(POLITICAL_V2, event_rule=3, heat_price=200, inf_price=250),
}

# ------------------------------------------------------------------ ablations (plan section 4)

def _ablate_targets(g):
    t = decode(g)["targets"]
    return from_values(g, targets=t[:1])


ABLATIONS = {
    "extra_takeovers": _ablate_targets,
    "seat3": lambda g: from_values(g, seat3_mode=0),
    "borrowing": lambda g: from_values(g, borrow_mode=0),
    "repay": lambda g: from_values(g, repay_from_q=13),
    "stance": lambda g: from_values(g, stance_early=(0, 0, 0, 0), stance_late=(0, 0, 0, 0)),
    "offices": lambda g: from_values(g, office_plan=(), lobby_mode=0, retainer_mask=0, reinforce_below=0,
                                     audit_mode=0, quash_heat_min=101, subsidy_heat_max=-1),
    "retainers": lambda g: from_values(g, retainer_mask=0),
    "reinforce": lambda g: from_values(g, reinforce_below=0),
    "audit": lambda g: from_values(g, audit_mode=0),
    "quash": lambda g: from_values(g, quash_heat_min=101),
    "subsidy": lambda g: from_values(g, subsidy_heat_max=-1),
    "pr": lambda g: from_values(g, pr_heat_min=101),
    "event_rule": lambda g: from_values(g, event_rule=0),
}
