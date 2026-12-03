#!/usr/bin/env python3
"""Generate Python-derived fixtures for the Swift port (docs/plutocracy-swift-port-plan.md, SD13).

Imports tools/mve_ref (read only, never edited) and writes Packages/MVEEngine/Fixtures/. Deterministic:
a rerun produces identical bytes. Usage:

  python3 Packages/MVEEngine/Scripts/make_fixtures.py [--cov-games N] [--skip-stats] [--out DIR]

Files written:
  config_dump.json        {"DEFAULT": ..., "SPEC_V2": ...}                     (S0, checked in S2)
  canonical_states.jsonl  new_game canonical JSON + hash per preset/seed         (S0, checked in S2)
  golden_stats.json       Monte Carlo stats per golden set and frozen bot         (S0, checked in S8)
  cov/*.jsonl             random-play rows incl. rejected actions                 (S0, checked in S9)
  arith_vectors.json      tdiv / bp / isqrt / clamp vectors                       (S1)
  splitmix_vectors.json   bounded() and shuffle12() vectors                       (S1)
  formula_vectors.json    pure formula vectors per preset                         (S3)
"""
import argparse
import dataclasses
import json
import os
import sys

sys.dont_write_bytecode = True  # never write __pycache__ into the frozen tools/mve_ref tree

HERE = os.path.dirname(os.path.abspath(__file__))
PKG = os.path.dirname(HERE)
REPO = os.path.dirname(os.path.dirname(PKG))
REF = os.path.join(REPO, "tools", "mve_ref")
sys.path.insert(0, REF)

from arith import bp, clamp, isqrt, tdiv  # noqa: E402
from bots import MAIN_BOTS, run_game  # noqa: E402
from config import DEFAULT, SPEC_V2  # noqa: E402
from golden import key_fields  # noqa: E402
from randplay import RandomPlayer  # noqa: E402
from report import bottom_decile_mean, score_stats  # noqa: E402
from rng import SplitMix64, shuffle12  # noqa: E402
from engine import reduce  # noqa: E402
from formulas import (doj_p, fund, lobby_di, monopoly_excess, pr_amount, quash_amount,  # noqa: E402
                      seat_price)
from state import canonical_json, new_game, state_hash  # noqa: E402

PRESETS = (("DEFAULT", DEFAULT), ("SPEC_V2", SPEC_V2))
STATE_SEEDS = (0, 1, 2, 7, 200, 2 ** 63, 2 ** 64 - 1)
STEP_CAP = 1500
M64 = (1 << 64) - 1


def dumps(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":"))


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n") as f:
        f.write(text)


def hx(n):
    return "%016x" % n


def make_config_dump(out):
    d = {name: dataclasses.asdict(cfg) for name, cfg in PRESETS}
    write(os.path.join(out, "config_dump.json"), dumps(d) + "\n")


def make_canonical_states(out):
    lines = []
    for name, cfg in PRESETS:
        for seed in STATE_SEEDS:
            s = new_game(seed, cfg)
            lines.append(dumps({"preset": name, "seed": seed, "deck": None,
                                "canonical": canonical_json(s), "hash": state_hash(s)}))
    deck = [8, 1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12]
    s = new_game(1, SPEC_V2, deck)
    lines.append(dumps({"preset": "SPEC_V2", "seed": 1, "deck": deck,
                        "canonical": canonical_json(s), "hash": state_hash(s)}))
    write(os.path.join(out, "canonical_states.jsonl"), "\n".join(lines) + "\n")


def make_golden_stats(out):
    result = {}
    for set_name, cfg in (("golden", DEFAULT), ("golden_spec_v2", SPEC_V2)):
        per_bot = {}
        for bot in MAIN_BOTS:
            scores, indicted, bankrupt = [], 0, 0
            for seed in range(1, 201):
                s, _log = run_game(seed, bot, cfg)
                scores.append(s.score)
                indicted += 1 if s.indicted else 0
                bankrupt += 1 if (s.bankrupt and not s.indicted) else 0
            surv = 200 - indicted - bankrupt
            st = score_stats(scores)
            st["bottom_decile_mean"] = bottom_decile_mean(scores)
            st["surv_n"] = surv
            st["indicted_n"] = indicted
            st["bankrupt_n"] = bankrupt
            per_bot[bot] = st
        result[set_name] = per_bot
    write(os.path.join(out, "golden_stats.json"), dumps(result) + "\n")


def cov_game(game_seed, pseed, cfg):
    s = new_game(game_seed, cfg)
    player = RandomPlayer(pseed)
    lines = []
    steps = 0
    while s.phase != "runOver" and steps < STEP_CAP:
        a = player.choose(s)
        steps += 1
        ns, evs = reduce(s, a)
        reasons = [e[1] for e in evs if e[0] == "rejected"]
        row = {"action": list(a), "state_hash": state_hash(ns), "rejected": reasons[0] if reasons else ""}
        row.update(key_fields(ns))
        lines.append(dumps(row))
        s = ns
    return "\n".join(lines) + "\n"


def make_cov(out, games):
    cov = os.path.join(out, "cov")
    if os.path.isdir(cov):
        for f in os.listdir(cov):
            if f.endswith(".jsonl"):
                os.remove(os.path.join(cov, f))
    meta = SplitMix64(20240607)
    pairs = [(meta.next(), meta.next()) for _ in range(games)]
    for tag, cfg in (("default", DEFAULT), ("v2", SPEC_V2)):
        for i, (gseed, pseed) in enumerate(pairs):
            write(os.path.join(cov, "%s_%03d_%d.jsonl" % (tag, i, gseed)), cov_game(gseed, pseed, cfg))


def make_arith_vectors(out):
    ops = [0, 1, -1, 2, -2, 3, 7, -7, 9999, 10000, -10000, 10001, -10001, 13075, -13075, 1307500, -1307500,
           2 ** 31, -(2 ** 31), 2 ** 40, -(2 ** 40), 2 ** 53 + 1, 2 ** 62, -(2 ** 62), 2 ** 63 - 1, -(2 ** 63) + 1]
    divisors = [1, -1, 2, -2, 3, -3, 7, -7, 10000, -10000, 1000, 2 ** 32, 2 ** 62]
    tdiv_rows = [[a, b, tdiv(a, b)] for a in ops for b in divisors]
    rates = [0, 1, -1, 25, 100, 200, 1000, 2000, 2500, 5982, 10000, 11013, -3000, 6500, 2 ** 20]
    bases = [0, 1, -1, 7, 99, 100000, -13075, 12345678, 2 ** 40, -(2 ** 40), 2 ** 41]
    bp_rows = []
    for x in bases:
        for r in rates:
            if abs(x * r) < 2 ** 63:  # the Python reference guards the product; overflow rows are not vectors
                bp_rows.append([x, r, bp(x, r)])
    isqrt_ns = list(range(0, 2000)) + [10 ** 12 - 1, 10 ** 12, 450, 2 ** 62, 2 ** 62 - 1, 2 ** 63 - 1,
                                        3037000499 ** 2, 3037000499 ** 2 - 1]
    isqrt_rows = [[n, isqrt(n)] for n in isqrt_ns if n <= 2 ** 63 - 1]
    clamp_rows = [[x, lo, hi, clamp(x, lo, hi)] for x in (-5, 0, 5, 10, 15) for lo, hi in ((0, 10), (-3, -3), (1, 1))]
    write(os.path.join(out, "arith_vectors.json"),
          dumps({"tdiv": tdiv_rows, "bp": bp_rows, "isqrt": isqrt_rows, "clamp": clamp_rows}) + "\n")


def make_splitmix_vectors(out):
    seeds = [0, 1, 2, 7, 2 ** 63, M64]
    bounded = []
    for seed in seeds:
        for n in (1, 2, 3, 12, 100, 10000, 2 ** 62 + 1, 2 ** 63 + 1, M64):
            rng = SplitMix64(seed)
            outs = [rng.bounded(n) for _ in range(40)]
            bounded.append({"seed": hx(seed), "n": hx(n), "out": [hx(v) for v in outs], "state": hx(rng.state)})
    nexts = []
    for seed in seeds:
        rng = SplitMix64(seed)
        nexts.append({"seed": hx(seed), "out": [hx(rng.next()) for _ in range(20)], "state": hx(rng.state)})
    shuffles = []
    for seed in (0, 1, 2, 7, 200, 2 ** 63, M64):
        rng = SplitMix64(seed)
        deck = shuffle12(rng)
        shuffles.append({"seed": hx(seed), "deck": deck, "state": hx(rng.state)})
    write(os.path.join(out, "splitmix_vectors.json"),
          dumps({"next": nexts, "bounded": bounded, "shuffle12": shuffles}) + "\n")


def make_formula_vectors(out):
    """S3: pure formula vectors, per preset. Rows are [inputs..., expected]; None = absent (quash)."""
    s_ctrl = [-10000, -1, 0, 1000, 3999, 4000, 4001, 4099, 4100, 4101, 4199, 4200, 5000, 6000, 7500, 9999, 10000,
              12000, 100000]
    lobby_x = [0, 1, 99, 1000, 4000, 9999, 10000, 15000, 20000, 100000, 1000000, 10 ** 9]
    heats = [-5, 0, 5, 49, 50, 51, 100]
    doj_heats = [-20, 0, 10, 59, 60, 61, 62, 69, 70, 75, 85, 93, 94, 99, 100, 150, 200, 10 ** 6]
    pbs = [-36000, -1, 0, 1, 2, 3, 4, 5, 15000, 35999, 36000, 36001, 48000, 72000, 79200, 69864, 10 ** 9, 10 ** 12]
    funds = [(-100000, 2000), (-1, 1), (0, 2000), (1, 1), (1, 2000), (29110, 2000), (100000, 2000),
             (100000, -3000), (100000, 6500), (100000, -2000), (123457, 1234), (10 ** 9, 6500), (-10 ** 9, 6500)]
    result = {}
    for name, cfg in PRESETS:
        seat_rows = []
        for pb in pbs:
            for seat in (1, 2, 3):
                for heat in heats:
                    for aud in (False, True):
                        seat_rows.append([pb, seat, heat, aud, seat_price(pb, seat, heat, aud, cfg)])
        result[name] = {
            "monopoly_excess": [[s, monopoly_excess(s, cfg)] for s in s_ctrl],
            "lobby_di": [[x, h, lobby_di(x, h, cfg)] for x in lobby_x for h in heats],
            "doj_p": [[h, ag, doj_p(h, ag, cfg)] for h in doj_heats for ag in (False, True)],
            "seat_price": seat_rows,
            "fund": [[r, m, fund(r, m, cfg)] for r, m in funds],
            "pr_amount": [[u, pr_amount(u, cfg)] for u in range(-2, 12)],
            "quash_amount": [[k, quash_amount(k, cfg)] for k in range(-2, 7)],
        }
    write(os.path.join(out, "formula_vectors.json"), dumps(result) + "\n")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", default=os.path.join(PKG, "Fixtures"))
    ap.add_argument("--cov-games", type=int, default=50)
    ap.add_argument("--skip-stats", action="store_true", help="skip the slow golden_stats.json")
    args = ap.parse_args(argv)
    make_config_dump(args.out)
    make_canonical_states(args.out)
    make_arith_vectors(args.out)
    make_splitmix_vectors(args.out)
    make_formula_vectors(args.out)
    if not args.skip_stats:
        make_golden_stats(args.out)
    make_cov(args.out, args.cov_games)
    print("fixtures written to %s" % args.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
