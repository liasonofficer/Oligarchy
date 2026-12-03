"""Spec-pinned tests build their state/config from SPEC_V2 (the original spec v2 values), not the tuned defaults
(PO decision 12). Expected values in those tests are spec arithmetic and must never be edited."""
from functools import partial

import formulas as _f
from config import SPEC_V2
from state import new_game as _new_game


def new_game(seed, cfg=SPEC_V2, deck=None):
    return _new_game(seed, cfg, deck)


monopoly_excess = partial(_f.monopoly_excess, cfg=SPEC_V2)
lobby_di = partial(_f.lobby_di, cfg=SPEC_V2)
doj_p = partial(_f.doj_p, cfg=SPEC_V2)
seat_price = partial(_f.seat_price, cfg=SPEC_V2)
fund = partial(_f.fund, cfg=SPEC_V2)
pr_amount = partial(_f.pr_amount, cfg=SPEC_V2)
quash_amount = partial(_f.quash_amount, cfg=SPEC_V2)
