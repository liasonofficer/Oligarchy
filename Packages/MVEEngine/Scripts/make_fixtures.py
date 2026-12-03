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
  covx/*.jsonl            steered random-play, game i uses player i%3: office-heavy (Senate/Quash/Subsidy/reinforce),
                          Heat-heavy (indictment, bankruptcy), seat-heavy (majority control); row format as cov (S9)
  arith_vectors.json      tdiv / bp / isqrt / clamp vectors                       (S1)
  splitmix_vectors.json   bounded() and shuffle12() vectors                       (S1)
  formula_vectors.json    pure formula vectors per preset                         (S3)
  settlement_vectors.json settlement stage vectors, pinned + seeded random states (S4)
  events_vectors.json     event deck: options + resolve per card/choice, pinned + seeded states (S5)
  offices_vectors.json    office actions, counter-lobby, loyalty, tenure per state (S6)
  heat_vectors.json       scores, divest, timers, heat_phase with injected/drawn DOJ rolls (S6)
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
import engine as ref_engine  # noqa: E402
from formulas import (doj_p, fund, lobby_di, monopoly_excess, pr_amount, quash_amount,  # noqa: E402
                      seat_price)
from state import canonical_json, new_game, state_hash, PREDATORY, GOUGE  # noqa: E402
import events as ref_events  # noqa: E402
import offices as ref_offices  # noqa: E402
import heat as ref_heat  # noqa: E402
from settlement import (settle, update_shares, modifiers, spillover, margin_call_loop, d_max,  # noqa: E402
                        collateral, valuations, cashflow, interest, pay_retainers)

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


class SteeredPlayer(RandomPlayer):
    """RandomPlayer with the same candidates and RNG discipline, but sampling weights that lean on the
    office verbs plain random play rarely reaches (Senate capture, Quash, Emergency Subsidy, reinforce)."""

    @staticmethod
    def _w(action):
        name = action[0]
        if name == "captureOffice":
            return 12 if action[1] == 2 else 4
        if name == "usePower":
            return 10 if action[1] in (1, 2) else 2
        if name in ("lobby", "reinforce"):
            return 5
        if name == "borrow":
            return 2
        return 1

    def weight(self, action):
        return self._w(action)

    def choose(self, state):
        from randplay import legal_actions, END_ACTIONS, FINANCE_ATTEMPT_CAP, ACTION_ATTEMPT_CAP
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
        weights = [self.weight(a) for a in body]
        pick = self.rng.bounded(sum(weights))
        for a, w in zip(body, weights):
            if pick < w:
                return a
            pick -= w
        return body[-1]


class DominantPlayer(SteeredPlayer):
    """Pushes Heat up (Regulator audits, Subsidy, Gouge stances, seats on borrowed money), never cools it
    (no PR, no Quash, no repay) and keeps its offices paid, so runs reach majority control (counter-lobby),
    divestiture, indictment and bankruptcy."""

    def weight(self, action):
        name = action[0]
        if name == "buySeat":
            return 12
        if name == "setStance":
            return 10 if action[2] == 2 else 0
        if name == "setRetainer":
            return 3 if action[2] else 0
        if name == "borrow":
            return 8
        if name in ("repay", "prSpin"):
            return 0
        if name == "captureOffice":
            return 10 if action[1] in (0, 2) else 1
        if name == "usePower":
            return 14 if action[1] in (0, 2) else 0
        if name == "reinforce":
            return 3
        if name == "lobby":
            return 3
        return 1


class ConquerorPlayer(SteeredPlayer):
    """Buys seats on borrowed money and never plays Gouge, so the controlled share can pass the counter-lobby
    threshold."""

    def weight(self, action):
        name = action[0]
        if name == "buySeat":
            return 15
        if name == "borrow":
            return 8
        if name == "setStance":
            return 0 if action[2] == 2 else 4
        if name == "repay":
            return 0
        if name in ("captureOffice", "setRetainer", "lobby"):
            return 2
        return 1


def covx_game(game_seed, pseed, cfg, idx=0):
    s = new_game(game_seed, cfg)
    player = (SteeredPlayer, DominantPlayer, ConquerorPlayer)[idx % 3](pseed)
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


def make_covx(out, games):
    """Targeted random-play games (S9). Own directory and meta seed, so cov/ stays byte-identical."""
    cov = os.path.join(out, "covx")
    if os.path.isdir(cov):
        for f in os.listdir(cov):
            if f.endswith(".jsonl"):
                os.remove(os.path.join(cov, f))
    meta = SplitMix64(20240608)
    pairs = [(meta.next(), meta.next()) for _ in range(games)]
    for tag, cfg in (("default", DEFAULT), ("v2", SPEC_V2)):
        for i, (gseed, pseed) in enumerate(pairs):
            write(os.path.join(cov, "%s_%03d_%d.jsonl" % (tag, i, gseed)), covx_game(gseed, pseed, cfg, i))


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


def _apply_spec(s, spec):
    """Apply a JSON-able override spec on top of a new_game state (mirrored by SettlementTests.swift)."""
    from dataclasses import replace
    for k, v in spec.get("top", {}).items():
        setattr(s, k, v)
    for i, d in enumerate(spec.get("firms", [])):
        for k, v in d.items():
            setattr(s.firms[i], k, v)
    for i, d in enumerate(spec.get("offices", [])):
        for k, v in d.items():
            setattr(s.offices[i], k, v)
    if spec.get("cfg"):
        s.cfg = replace(s.cfg, **spec["cfg"])
    return s


def _ev(events):
    out = []
    for e in events:
        if e[0] == "sharesUpdated":
            out.append("sharesUpdated:" + ",".join(str(x) for x in e[1]))
        elif e[0] == "marginCallSweep":
            out.append("sweep:%d" % e[1])
        elif e[0] == "marginCallSold":
            out.append("sold:%d,%d,%d" % (e[1], e[2], e[3]))
        else:
            out.append(e[0])
    return out


def _settlement_row(name, cfg, spec):
    row = {"preset": name, "spec": spec}
    s = _apply_spec(new_game(1, cfg), spec)

    def stage(key, fn):
        try:
            row[key] = fn()
        except (AssertionError, ZeroDivisionError, ValueError, IndexError):
            row[key] = None

    stage("spillover", lambda: spillover(s))
    stage("modifiers", lambda: state_hash(modifiers(s)))

    def shares():
        ns, raw = update_shares(modifiers(s))
        return {"state": state_hash(ns), "raw": raw}
    stage("update_shares", shares)
    stage("valuations", lambda: state_hash(valuations(modifiers(s))))
    stage("cashflow", lambda: state_hash(cashflow(s)))
    stage("interest", lambda: state_hash(interest(s)))
    stage("pay_retainers", lambda: state_hash(pay_retainers(s)))
    stage("collateral", lambda: collateral(s))
    stage("d_max", lambda: d_max(s))

    def loop():
        ns, ev, it = margin_call_loop(s)
        return {"state": state_hash(ns), "events": _ev(ev), "iters": it}
    stage("margin_call_loop", loop)

    def full():
        ns, ev = settle(s)
        return {"state": state_hash(ns), "canonical": canonical_json(ns), "events": _ev(ev)}
    stage("settle", full)
    return row


def make_settlement_vectors(out):
    """S4: per preset, hand-pinned boundary specs plus seeded random states. Stages that raise in Python are null.
    States are compared by state_hash (settle also carries canonical for diagnosis)."""
    def fm(**kw):
        return kw
    pinned = []
    # U8 settlement state
    pinned.append({"firms": [fm(stance=PREDATORY), fm(seats=1)], "top": {"debt": 5000, "cash": 4800,
                   "influence": 19, "heat": 5}})
    # margin-call fixtures (U13/U14 and boundaries around D_max)
    for debt in (0, 1, 21999, 22000, 22001, 30000, 40000, 100000):
        pinned.append({"firms": [fm(v=48000, vc=48000), fm(v=36000, vc=36000, seats=1)], "top": {"cash": 0, "debt": debt}})
    pinned.append({"firms": [fm(v=48000, vc=48000), fm(v=36000, vc=36000, seats=1)], "top": {"cash": -500, "debt": 0}})
    pinned.append({"firms": [fm(v=48000, vc=48000), fm(v=36000, vc=36000, seats=1)], "top": {"cash": -500, "debt": 100}})
    pinned.append({"firms": [fm(seats=0)], "top": {"cash": -1, "debt": 0}})
    pinned.append({"firms": [fm(seats=0)], "top": {"cash": 5, "debt": 9}})
    pinned.append({"firms": [fm(v=7000, vc=7000, seats=1), fm(v=7000, vc=7000, seats=1)], "top": {"cash": 0, "debt": 90000}})
    pinned.append({"firms": [fm(v=7000, vc=7000, seats=2), fm(v=7000, vc=7000, seats=2)], "top": {"cash": 0, "debt": 90000}})
    # spillover cap and same controller
    pinned.append({"firms": [fm(seats=0, stance=PREDATORY), fm(stance=PREDATORY), fm(stance=PREDATORY)]})
    pinned.append({"firms": [fm(seats=0, stance=PREDATORY), fm(stance=PREDATORY), fm(stance=PREDATORY)],
                   "cfg": {"spill_predatory_bp": -500}})
    pinned.append({"firms": [fm(stance=PREDATORY), fm(seats=2), fm(seats=1)]})
    # margin clamp and event mods
    pinned.append({"firms": [fm(), fm(event_mod=-5000, event_mod_timer=1), fm(event_mod=9000, event_mod_timer=1)]})
    pinned.append({"firms": [fm(), fm(event_mod=-5000, event_mod_timer=0), fm(event_mod=9000, event_mod_timer=0)]})
    pinned.append({"firms": [fm(), fm(event_mod=-3000 - 2000, event_mod_timer=2), fm(event_mod=4500, event_mod_timer=1)]})
    # senate / synergy / conglomerate / audit / ltv override
    pinned.append({"firms": [fm(), fm(seats=2, audit_timer=1)], "offices": [{}, {}, {"held": 1}], "top": {"ltv_bp": 3500}})
    pinned.append({"firms": [fm(), fm(seats=2), fm(seats=2)], "offices": [{}, {}, {"held": 1}]})
    pinned.append({"firms": [fm(), fm(seats=2), fm(seats=2), fm(seats=2)]})
    # retainers and interest, hot/cold boundary
    pinned.append({"offices": [{"held": 1, "retainer_on": 1}, {"held": 1, "retainer_on": 1}, {"held": 1, "retainer_on": 1}],
                   "top": {"cash": 2000}})
    pinned.append({"offices": [{"held": 1, "retainer_on": 1}, {"held": 1, "retainer_on": 1}, {"held": 1, "retainer_on": 1}],
                   "top": {"cash": 2310 + 3850 + 4620}})
    pinned.append({"offices": [{"held": 1, "retainer_on": 1}, {"held": 1, "retainer_on": 0}, {"held": 0, "retainer_on": 1}],
                   "top": {"cash": 100000}})
    for heat in (49, 50, 51):
        pinned.append({"top": {"debt": 1000, "heat": heat}})
    pinned.append({"top": {"debt": 12345, "cash": -7, "heat": 50}})
    # shares: ties, boosts, zero shares, negative pi
    pinned.append({"firms": [fm(share=2500), fm(share=2500), fm(share=2500), fm(share=2500)]})
    pinned.append({"firms": [fm(share=0), fm(share=0), fm(share=0), fm(share=1)]})
    pinned.append({"firms": [fm(boost=2000, boost_timer=2), fm(boost=-9999, boost_timer=1), fm(boost=2000, boost_timer=0),
                             fm(stance=GOUGE)]})
    pinned.append({"firms": [fm(pi_prev=-5000, seats=3), fm(pi_prev=-1, seats=1), fm(pi_prev=0, seats=1)],
                   "top": {"r_t": 1, "growth_bp": -10000}})
    pinned.append({"firms": [fm(seats=1, pi_prev=-9000), fm(seats=1, pi_prev=100)], "top": {"r_t": 100000, "growth_bp": 0}})
    pinned.append({"top": {"r_t": 0}})
    pinned.append({"top": {"r_t": 1000000, "growth_bp": 1000}})
    pinned.append({"top": {"r_t": 99999, "growth_bp": 1}})
    result = {}
    for name, cfg in PRESETS:
        rows = [_settlement_row(name, cfg, sp) for sp in pinned]
        rng = SplitMix64(0x5E771E ^ (1 if name == "SPEC_V2" else 0))

        def r(lo, hi):
            return lo + rng.bounded(hi - lo + 1)
        for _ in range(200):
            seats = [0, 0, 0, 0]
            for _k in range(r(0, 3)):
                seats[r(0, 3)] += 1
            if r(0, 9) == 0:
                seats = [r(0, 3) for _ in range(4)]
            firms = []
            for i in range(4):
                v = r(0, 200000)
                firms.append(dict(
                    share=r(0, 6000) if r(0, 7) else 0, seats=seats[i], stance=r(0, 2),
                    v=v, vc=v if r(0, 1) else r(0, 200000),
                    pi_prev=r(-5000, 10000), audit_timer=r(0, 2), boost=r(-3000, 3000), boost_timer=r(0, 2),
                    event_mod=r(-6000, 9000), event_mod_timer=r(0, 2)))
            if sum(f["share"] for f in firms) == 0:
                firms[r(0, 3)]["share"] = r(1, 6000)
            offices = [{"held": r(0, 1), "retainer_on": r(0, 1)} for _ in range(3)]
            top = {"cash": r(-20000, 60000), "debt": r(0, 150000), "heat": r(0, 120), "r_t": r(50000, 300000),
                   "growth_bp": r(-500, 1000), "ltv_bp": (0, 0, 3500, 5000, 7000)[r(0, 4)]}
            rows.append(_settlement_row(name, cfg, {"firms": firms, "offices": offices, "top": top}))
        result[name] = rows
    write(os.path.join(out, "settlement_vectors.json"), dumps(result) + "\n")


# ---------------------------------------------------------------- S5/S6 shared helpers

def _state_from(spec, cfg):
    """new_game(seed) + override spec (top/firms/offices/pr_log); mirrored by StateSpec.swift in the tests.
    rng_hex (hex string) sets rng_state because JSON numbers above 2^63 are awkward in Swift."""
    s = _apply_spec(new_game(spec.get("seed", 1), cfg), spec)
    if "rng_hex" in spec:
        s.rng_state = int(spec["rng_hex"], 16)
    return s


def _fmt(x):
    if isinstance(x, bool):
        return "true" if x else "false"
    return str(x)


def _tag(e):
    """Render a reference event tuple like Event.tag in Events.swift."""
    if e[0] in ("sharesUpdated", "marginCallSweep", "marginCallSold"):
        return _ev([e])[0]
    if len(e) == 1:
        return e[0]
    return e[0] + ":" + ",".join(_fmt(x) for x in e[1:])


def _tags(events):
    return [_tag(e) for e in events]


def _res(fn):
    """Run a reference call returning (state, events[, ...]); fold a Rejected into {"r": reason}.
    Other reference errors (asserts etc.) give None so Swift skips the row (Swift would trap there)."""
    try:
        out = fn()
    except ref_offices.Rejected as e:
        return {"r": e.reason}
    except (AssertionError, ZeroDivisionError, ValueError, IndexError, TypeError):
        return None
    return {"h": state_hash(out[0]), "ev": _tags(out[1])}


def _rand_spec(rng):
    """A rich seeded state spec covering every field the S5/S6 functions read."""
    def r(lo, hi):
        return lo + rng.bounded(hi - lo + 1)
    seats = [0, 0, 0, 0]
    for _k in range(r(0, 3)):
        seats[r(0, 3)] += 1
    if r(0, 5) == 0:
        seats = [r(0, 3) for _ in range(4)]
    firms = []
    for i in range(4):
        v = r(0, 200000)
        firms.append(dict(
            share=r(0, 6000) if r(0, 7) else 0, seats=seats[i], stance=r(0, 2), v=v,
            vc=v if r(0, 1) else r(0, 200000), fund=r(0, 150000), pi_prev=r(-5000, 10000),
            audit_timer=r(0, 3), defense_timer=r(0, 3), divest_lock=r(0, 4), ever_divested=r(0, 1),
            boost=r(-3000, 3000), boost_timer=r(0, 2), event_mod=r(-600, 900), event_mod_timer=r(0, 3)))
    if sum(f["share"] for f in firms) == 0:
        firms[r(0, 3)]["share"] = r(1, 6000)
    offices = [dict(held=r(0, 1), loyalty=r(0, 100), retainer_on=r(0, 1), paid=r(0, 1), tenure=r(0, 12),
                    cooldown=r(0, 3), uses=r(0, 3), used_this_q=r(0, 1)) for _ in range(3)]
    q = r(1, 12)
    heat = (r(0, 110), r(75, 105), r(0, 12))[r(0, 2)]
    top = {"cash": (r(-3000, 60000), r(3000, 9000), r(0, 30000))[r(0, 2)], "debt": r(0, 80000),
           "influence": r(0, 100), "heat": heat, "q": q, "ap": r(0, 2), "growth_bp": r(0, 1000),
           "growth_timer": r(0, 2), "ltv_bp": (0, 0, 3500, 5000)[r(0, 3)], "ltv_timer": r(0, 2),
           "s_ctrl_last": r(0, 10000), "quash_uses": r(0, 3), "subsidy_uses": r(0, 2), "r_t": r(50000, 300000),
           "pr_log": [k for k in range(0, q + 1) if r(0, 2) == 0], "finance_actions": r(0, 16)}
    return {"seed": r(0, 1000), "rng_hex": hx(rng.next()), "firms": firms, "offices": offices, "top": top}


def _pinned_specs():
    def fm(**kw):
        return kw
    p = [{}]
    for cash in (-1, 0, 2999, 3000, 3001, 3999, 4000, 4001, 4999, 5000, 5001):
        p.append({"top": {"cash": cash}})
    for debt in (0, 1, 9999, 10000, 10001, 20000, 123456):
        p.append({"top": {"debt": debt, "cash": 20000}})
        p.append({"top": {"debt": debt, "cash": bp(debt, 500)}})
        p.append({"top": {"debt": debt, "cash": max(0, bp(debt, 500) - 1)}})
    for infl in (0, 4, 5, 9, 10, 11, 88, 89, 94, 95, 100):
        p.append({"top": {"influence": infl}})
    for heat in (0, 1, 2, 5, 6, 7, 8, 9, 99, 100):
        p.append({"top": {"heat": heat}})
    p.append({"firms": [fm(seats=2), fm(seats=2), fm(seats=2), fm(seats=2)]})            # no independent (card 11)
    p.append({"firms": [fm(seats=3), fm(seats=2), fm(seats=2), fm(seats=3)]})
    p.append({"firms": [fm(seats=0, share=3000), fm(seats=0, share=3000), fm(seats=1, share=3000), fm(seats=0, share=3000)]})
    p.append({"firms": [fm(seats=2, share=1), fm(seats=1, share=2), fm(seats=0, share=3), fm(seats=0, share=3)]})
    p.append({"firms": [fm(seats=2, boost=500, boost_timer=2, event_mod=-100, event_mod_timer=1),
                        fm(seats=2, boost=500, boost_timer=0, event_mod=-100, event_mod_timer=0),
                        fm(seats=0, boost=-700, boost_timer=1, event_mod=50, event_mod_timer=3),
                        fm(seats=1, boost=9, boost_timer=0, event_mod=9, event_mod_timer=0)]})
    p.append({"offices": [{"held": 1, "loyalty": 5}, {"held": 0, "loyalty": 50}, {"held": 1, "loyalty": 100}]})
    p.append({"offices": [{"held": 1, "loyalty": 0}, {"held": 1, "loyalty": 10}, {"held": 1, "loyalty": 11}]})
    return p


def _gen_specs(tag_seed, n_rand):
    out = _pinned_specs()
    rng = SplitMix64(tag_seed)
    for _ in range(n_rand):
        out.append(_rand_spec(rng))
    return out


def make_events_vectors(out):
    """S5: options + resolve for every card, both choices, per preset. Resolve of a choice that is not
    offered raises ValueError in Python -> "err" (Swift traps, so the test only calls offered choices)."""
    specs = _gen_specs(0xE7E7, 120)
    result = {}
    for name, cfg in PRESETS:
        rows = []
        for spec in specs:
            s = _state_from(spec, cfg)
            cards = []
            for card in range(1, 13):
                row = {"card": card, "opts": ref_events.options(s, card), "res": {}}
                for ch in ("A", "B"):
                    try:
                        ns, evs = ref_events.resolve(s, card, ch)
                        row["res"][ch] = {"h": state_hash(ns), "ev": _tags(evs)}
                    except ValueError:
                        row["res"][ch] = {"err": 1}
                cards.append(row)
            rows.append({"spec": spec, "cards": cards})
        result[name] = rows
    write(os.path.join(out, "events_vectors.json"), dumps(result) + "\n")


def make_offices_vectors(out):
    specs = _gen_specs(0x0FF1CE, 150)
    result = {}
    for name, cfg in PRESETS:
        rows = []
        for spec in specs:
            s = _state_from(spec, cfg)
            ops = []
            for o in (-1, 0, 1, 2, 3):
                ops.append(["capture", [o], _res(lambda o=o: ref_offices.capture(s, o))])
                ops.append(["reinforce", [o], _res(lambda o=o: ref_offices.reinforce(s, o))])
                for on in (False, True):
                    ops.append(["set_retainer", [o, on], _res(lambda o=o, on=on: ref_offices.set_retainer(s, o, on))])
                for tgt in (None, -1, 0, 1, 2, 3, 4):
                    ops.append(["use_power", [o, tgt], _res(lambda o=o, tgt=tgt: ref_offices.use_power(s, o, tgt))])
            for x in (-5, 0, 999, 1000, 1001, 4000, 15000, max(0, s.cash), s.cash + 1, 20000, 60000):
                ops.append(["lobby", [x], _res(lambda x=x: ref_offices.lobby(s, x))])
            ops.append(["pr_spin", [], _res(lambda: ref_offices.pr_spin(s))])
            ops.append(["counter_lobby", [], _res(lambda: ref_offices.counter_lobby(s))])
            ns, evs, lost = ref_offices.loyalty_decay_and_loss(s)
            ops.append(["loyalty_decay_and_loss", [], {"h": state_hash(ns), "ev": _tags(evs), "lost": lost}])
            ops.append(["tenure_tick", [], {"h": state_hash(ref_offices.tenure_tick(s)), "ev": []}])
            rows.append({"spec": spec, "ops": ops})
        result[name] = rows
    write(os.path.join(out, "offices_vectors.json"), dumps(result) + "\n")


def make_heat_vectors(out):
    specs = _gen_specs(0x4EA7, 200)
    # heat_phase boundary specs: DOJ p reachable (heat 79..86), with and without AG, controlled share high
    for hv in (62, 63, 64, 79, 80, 81, 83, 86, 96, 97, 98, 99, 100, 101, 102, 103):
        for ag in (0, 1):
            specs.append({"top": {"heat": hv, "q": 1, "cash": 20000},
                          "offices": [{}, {"held": ag, "loyalty": 100, "paid": ag}, {}]})
    specs.append({"top": {"heat": 83, "q": 12}, "offices": [{}, {}, {"tenure": 3}]})
    specs.append({"top": {"heat": 83, "q": 1, "debt": 30000, "cash": 20000}})
    specs.append({"top": {"heat": 83, "q": 1, "debt": 5000}})
    specs.append({"top": {"heat": 83, "q": 1}, "firms": [{"seats": 0}]})
    specs.append({"top": {"heat": 103, "q": 1, "debt": 200000}, "offices": [{"tenure": 1}, {}, {}]})
    result = {}
    for name, cfg in PRESETS:
        rows = []
        for spec in specs:
            s = _state_from(spec, cfg)
            s.phase = "heatDoj"
            row = {"spec": spec}
            try:
                row["position_score"] = ref_heat.position_score(s)
                row["lost_run_score"] = ref_heat.lost_run_score(s)
                row["final_score"] = ref_heat.final_score(s)
                row["controlled_share"] = ref_heat.controlled_share(s)
            except (AssertionError, ZeroDivisionError, ValueError, IndexError):
                pass
            ds, dev, di = ref_heat.divest(s)
            row["divest"] = {"h": state_hash(ds), "ev": _tags(dev), "i": di}
            row["decrement"] = [[list(sf), list(so), state_hash(ref_heat.decrement_timers(s, sf, so))]
                                for sf, so in (((), ()), ((0,), (1,)), ((2, 3), (0, 2)))]
            rolls = [None, 0, 1, 9999]
            try:
                _hs, hev = ref_heat.heat_phase(s, r=0)
                for e in hev:
                    if e[0] == "dojRoll":
                        rolls += [max(0, e[1] - 1), e[1], e[1] + 1]
            except (AssertionError, ZeroDivisionError, ValueError, IndexError):
                pass
            hp = []
            for rv in rolls:
                try:
                    ns, evs = ref_heat.heat_phase(s, r=rv)
                except (AssertionError, ZeroDivisionError, ValueError, IndexError):
                    continue
                hp.append({"r": rv, "h": state_hash(ns), "ev": _tags(evs)})
            row["heat_phase"] = hp
            rows.append(row)
        result[name] = rows
    write(os.path.join(out, "heat_vectors.json"), dumps(result) + "\n")


def _engine_ops(s):
    """Action lists for one state: every verb with in-range, boundary and hostile arguments, plus malformed."""
    big = [2 ** 63 - 1, -2 ** 63, 10 ** 12, -10 ** 12]
    ops = [["chooseEvent", c] for c in ("A", "B", "C", "", "a")]
    for f in (-1, 0, 1, 2, 3, 4) + tuple(big):
        for st in (0, 1, 2, 3, -1, 2 ** 63 - 1):
            if f in (0, 1, 2, 3) or st == 0:
                ops.append(["setStance", f, st])
    for o in (-1, 0, 1, 2, 3) + tuple(big):
        for on in (True, False, 0, 1, 2):
            if o in (0, 1, 2) or on is True:
                ops.append(["setRetainer", o, on])
    try:
        from settlement import d_max as _dm
        room = max(0, _dm(s) - s.debt)
    except Exception:
        room = 0
    for k in (-1, 0, 1, 2, room, room + 1, 5000, 16000, 16001, s.cash, s.debt, s.cash + 1) + tuple(big):
        ops.append(["borrow", k])
        ops.append(["repay", k])
    for x in (-5, 0, 999, 1000, 1001, 4000, 15000, max(0, s.cash), s.cash + 1, 20000, 60000) + tuple(big):
        ops.append(["lobby", x])
    for i in (-1, 0, 1, 2, 3, 4) + tuple(big):
        ops.append(["buySeat", i])
    for o in (-1, 0, 1, 2, 3) + tuple(big):
        ops.append(["captureOffice", o])
        ops.append(["reinforce", o])
        ops.append(["usePower", o])
        for t in (None, -1, 0, 1, 2, 3, 4) + tuple(big[:2]):
            ops.append(["usePower", o, t])
    ops += [["prSpin"], ["endFinance"], ["endActions"], ["advance"]]
    ops += [[], ["nope"], ["borrow"], ["borrow", True], ["borrow", "1"], ["borrow", 1, 2], [1], ["chooseEvent"],
            ["chooseEvent", 1], ["setRetainer", 0, 2], ["setRetainer", 0, "x"], ["setRetainer", 0, None],
            ["endFinance", 1], ["prSpin", 0], ["usePower"], ["usePower", 0, 1, 2], ["usePower", 0, "x"],
            ["usePower", True], ["setStance", 0], ["setStance", True, 0], ["lobby", None], [None],
            [["borrow", 1]], ["endActions", None], ["advance", 1]]
    return ops


def _engine_res(s, action):
    try:
        ns, evs = ref_engine.reduce(s, action)
    except Exception:
        return None
    r = [e[1] for e in evs if e[0] == "rejected"]
    if r:
        assert len(evs) == 1 and state_hash(ns) == state_hash(s)
        return {"r": r[0]}
    return {"h": state_hash(ns), "ev": _tags(evs)}


def make_engine_vectors(out):
    """reduce() per phase with every verb of that phase (plus a few wrong-phase and malformed actions) and
    hostile arguments (S7). Python errors give None (the Swift test skips them)."""
    from dataclasses import replace
    allowed = {
        "event": ("chooseEvent",),
        "finance": ("setStance", "setRetainer", "borrow", "repay", "endFinance"),
        "actions": ("lobby", "buySeat", "captureOffice", "reinforce", "usePower", "prSpin", "endActions",
                    "advance"),
    }
    specs = _gen_specs(0xE46, 40)
    result = {}
    for name, cfg in PRESETS:
        rows = []
        for n, spec in enumerate(specs):
            for phase in ("event", "finance", "actions", "heatDoj", "runOver", "settlement")[: 3 + (n % 4)]:
                for cal in ((False, True) if (n + len(phase)) % 6 == 0 else (False,)):
                    s = _state_from(spec, cfg)
                    s.phase = phase
                    if phase == "event" and n % 3 == 0:
                        s.q = 0
                    if cal:
                        s.cfg = replace(s.cfg, calibration=True)
                    ops = []
                    for k, a in enumerate(_engine_ops(s)):
                        verb = a[0] if a and isinstance(a[0], str) else None
                        if phase in allowed and (verb in allowed[phase] or verb is None or k % 9 == 0):
                            ops.append({"a": a, "res": _engine_res(s, a)})
                        elif phase not in allowed and k % 23 == 0:
                            ops.append({"a": a, "res": _engine_res(s, a)})
                    rows.append({"spec": spec, "phase": phase, "q": s.q, "calibration": cal, "ops": ops})
        result[name] = rows
    write(os.path.join(out, "engine_vectors.json"), dumps(result) + "\n")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", default=os.path.join(PKG, "Fixtures"))
    ap.add_argument("--cov-games", type=int, default=50)
    ap.add_argument("--covx-games", type=int, default=300)
    ap.add_argument("--only-covx", action="store_true", help="write only covx/ (S9 targeted games)")
    ap.add_argument("--skip-stats", action="store_true", help="skip the slow golden_stats.json")
    args = ap.parse_args(argv)
    if args.only_covx:
        make_covx(args.out, args.covx_games)
        print("covx written to %s" % args.out)
        return 0
    make_config_dump(args.out)
    make_canonical_states(args.out)
    make_arith_vectors(args.out)
    make_splitmix_vectors(args.out)
    make_formula_vectors(args.out)
    make_settlement_vectors(args.out)
    make_events_vectors(args.out)
    make_offices_vectors(args.out)
    make_heat_vectors(args.out)
    make_engine_vectors(args.out)
    if not args.skip_stats:
        make_golden_stats(args.out)
    make_cov(args.out, args.cov_games)
    make_covx(args.out, args.covx_games)
    print("fixtures written to %s" % args.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
