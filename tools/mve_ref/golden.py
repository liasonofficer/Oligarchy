"""Golden JSONL generator (plan M4, A19). One file per (seed 1..200, main bot): 600 files.

  /usr/local/bin/python3 tools/mve_ref/golden.py --out tools/mve_ref/golden            # tuned defaults
  /usr/local/bin/python3 tools/mve_ref/golden.py --out tools/mve_ref/golden_spec_v2 --spec-v2   # original spec v2 Config

Each line: {"action": [...], "state_hash": sha256, q, phase, cash, debt, influence, heat, shares,
seats, V, offices, rng_state}. offices = [[held, loyalty, retainer_on, tenure], ...]. Output is
deterministic: running twice gives byte-identical files.
"""
import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from config import SPEC_V2  # noqa: E402
from bots import MAIN_BOTS, run_game  # noqa: E402
from state import state_hash  # noqa: E402

SEEDS = range(1, 201)


def key_fields(s):
    return {
        "q": s.q, "phase": s.phase, "cash": s.cash, "debt": s.debt, "influence": s.influence,
        "heat": s.heat, "shares": [f.share for f in s.firms], "seats": [f.seats for f in s.firms],
        "V": [f.v for f in s.firms],
        "offices": [[o.held, o.loyalty, o.retainer_on, o.tenure] for o in s.offices],
        "rng_state": s.rng_state,
    }


def game_lines(seed, bot, cfg=None):
    lines = []

    def on_step(s, a, evs):
        row = {"action": list(a), "state_hash": state_hash(s)}
        row.update(key_fields(s))
        lines.append(json.dumps(row, sort_keys=True, separators=(",", ":")))

    run_game(seed, bot, cfg, on_step=on_step)
    return "\n".join(lines) + "\n"


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--out", required=True)
    ap.add_argument("--spec-v2", action="store_true", help="use the original spec v2 Config (config.SPEC_V2)")
    args = ap.parse_args(argv)
    os.makedirs(args.out, exist_ok=True)
    n = 0
    for bot in MAIN_BOTS:
        for seed in SEEDS:
            path = os.path.join(args.out, "seed%03d_%s.jsonl" % (seed, bot))
            with open(path, "w", newline="\n") as f:
                f.write(game_lines(seed, bot, SPEC_V2 if args.spec_v2 else None))
            n += 1
    print("wrote %d files to %s" % (n, args.out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
