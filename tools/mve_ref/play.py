"""Interactive text front end for human playtests (PLAYTEST.md). Plays the real reference engine.

  /usr/local/bin/python3 tools/mve_ref/play.py                      # new random seed, printed and logged
  /usr/local/bin/python3 tools/mve_ref/play.py --seed 7             # replayable seed (0 allowed)
  /usr/local/bin/python3 tools/mve_ref/play.py --bot political_v3 --seed 7   # watch a bot
  /usr/local/bin/python3 tools/mve_ref/play.py --hint               # show what political_v3 would do
  /usr/local/bin/python3 tools/mve_ref/play.py --replay tools/mve_ref/playtests/runs.jsonl --line 1
  /usr/local/bin/python3 tools/mve_ref/play.py --summary

Everything shown comes from the engine state, its events, or the same formulas the engine uses.
Only the CURRENT event card is ever displayed; the deck order and the RNG state are never read for display.
Integer-only formatting (no float), so the float lint stays happy.
"""
import argparse
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bots  # noqa: E402
import events as events_mod  # noqa: E402
from arith import tdiv  # noqa: E402
from config import DEFAULT  # noqa: E402
from engine import current_card, reduce  # noqa: E402
from formulas import doj_p, lobby_di, pr_amount, quash_amount, seat_price  # noqa: E402
from heat import position_score  # noqa: E402
from settlement import d_max  # noqa: E402
from state import new_game, state_hash  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_LOG = os.path.join(HERE, "playtests", "runs.jsonl")
REPORT_PATH = os.path.join(HERE, "reports", "r16-defaults", "report.json")
HINT_BOT = "political_v3"
ROLE_BOTS = (("Conservative", "conservative"), ("Political", "political_v3"),
             ("Aggressive", "aggressive_v5"))

STANCES = ("Standard", "Predatory", "Gouge")
OFFICE_NAMES = ("Regulator", "Attorney General", "Senate Chair")
OFFICE_POWER = ("audit a rival", "quash a probe", "emergency subsidy")

REASONS = {
    "wrongPhase": "not allowed in this phase",
    "malformedAction": "malformed action",
    "choiceNotOffered": "that option is not offered",
    "badFirm": "no such firm",
    "badStance": "no such stance",
    "firmNotControlled": "you do not control this firm (need 2+ seats)",
    "borrowOutOfRange": "amount is outside your credit room (D_max minus debt)",
    "repayOutOfRange": "amount must be 1 up to min(cash, debt)",
    "allSeatsHeld": "you already hold all 3 seats",
    "divestLock": "divestiture lock: cannot buy seats here yet",
    "insufficientCash": "not enough cash",
    "insufficientInfluence": "not enough Influence",
    "noActionPoints": "no action points left this quarter",
    "financeCapReached": "finance action cap reached this quarter",
    "badOffice": "no such office",
    "officeAlreadyHeld": "you already hold this office",
    "recaptureBlocked": "recapture cooldown still running",
    "officeNotHeld": "you do not hold this office",
    "lobbyTooSmall": "lobby spend is below the minimum",
    "prUsedThisQuarter": "PR spin already used this quarter",
    "powerUsedThisQuarter": "this office's power was already used this quarter",
    "powerCapReached": "this office's power is used up for the run",
    "badTarget": "invalid target firm",
    "targetControlled": "cannot target a firm you control",
}


# ---------------------------------------------------------------- formatting (integers only)

def money(n):
    return "{:,}".format(n)


def pct(b):
    """Basis points to a percent string, e.g. 2393 -> 23.93%."""
    sign = "-" if b < 0 else ""
    whole, frac = divmod(abs(b), 100)
    return "%s%d.%02d%%" % (sign, whole, frac)


def signed(n):
    return ("+%s" if n >= 0 else "-%s") % money(abs(n))


def firm_name(i):
    return "C%d" % (i + 1)


def office_name(o):
    return OFFICE_NAMES[o]


def status_of(state):
    return "indicted" if state.indicted else "bankrupt" if state.bankrupt else "survived"


def reason_of(evs):
    for e in evs:
        if e[0] == "rejected":
            return e[1]
    return None


def reason_text(code):
    return "%s (%s)" % (code, REASONS.get(code, "rejected by the engine"))


def now_seconds():
    return divmod(time.monotonic_ns(), 10 ** 9)[0]


# ---------------------------------------------------------------- screen

def timers_text(f):
    t = []
    if f.audit_timer > 0:
        t.append("audit %dq" % f.audit_timer)
    if f.defense_timer > 0:
        t.append("defense %dq" % f.defense_timer)
    if f.divest_lock > 0:
        t.append("divest lock %dq" % f.divest_lock)
    if f.boost_timer > 0 and f.boost:
        t.append("share boost %s %dq" % (pct(f.boost), f.boost_timer))
    if f.event_mod_timer > 0 and f.event_mod:
        t.append("margin event %s %dq" % (pct(f.event_mod), f.event_mod_timer))
    return ", ".join(t) if t else "-"


def screen_lines(s):
    cfg = s.cfg
    q = max(s.q, 1)
    p = doj_p(s.heat, s.offices[1].held, cfg)
    lines = ["", "=" * 66,
             "QUARTER %d of %d   phase: %s   score so far (S): %s" % (q, cfg.quarters, s.phase,
                                                                       money(position_score(s))),
             "=" * 66,
             "Cash %s   Debt %s   D_max (credit limit) %s   Influence %d" % (
                 money(s.cash), money(s.debt), money(d_max(s)), s.influence),
             "Antitrust Risk %d (indicted at %d). DOJ probe chance at this Antitrust Risk: %s%s" % (
                 s.heat, cfg.indict_heat, pct(p),
                 "  [Attorney General in office: -%d Antitrust Risk shift]" % cfg.ag_shift if s.offices[1].held else ""),
             "  (Antitrust Risk is updated at settlement before the DOJ roll; Antitrust Risk >= %d makes seats and interest dearer)"
             % cfg.seat_hot_heat,
             "Action points %d/%d   finance actions %d/%d" % (s.ap, cfg.ap_per_quarter, s.finance_actions,
                                                             cfg.finance_action_cap)]
    live = []
    if s.growth_timer > 0:
        live.append("market growth %s this quarter" % pct(s.growth_bp))
    if s.ltv_timer > 0 and s.ltv_bp:
        live.append("borrowing limit LTV %s this quarter" % pct(s.ltv_bp))
    if s.q in s.pr_log:
        live.append("PR spin used this quarter")
    if live:
        lines.append("Active effects: " + "; ".join(live))
    lines.append("Firms:")
    for i, f in enumerate(s.firms):
        ctrl = "CONTROLLED" if f.seats >= 2 else "independent" if f.seats == 0 else "minority"
        lines.append("  %s  share %-7s seats %d/3  V %-8s stance %-9s %-11s timers: %s" % (
            firm_name(i), pct(f.share), f.seats, money(f.v), STANCES[f.stance], ctrl, timers_text(f)))
    lines.append("Offices:")
    for o, off in enumerate(s.offices):
        if off.held:
            cap = cfg.power_cap[o]
            uses = "%d/%d" % (off.uses, cap) if cap else "%d/unlimited" % off.uses
            lines.append("  %d %-16s HELD  loyalty %d  retainer %s (%s/q)  power uses %s%s  tenure %dq" % (
                o + 1, OFFICE_NAMES[o], off.loyalty, "ON" if off.retainer_on else "off",
                money(cfg.retainer[o]), uses, " (used this quarter)" if off.used_this_q else "", off.tenure))
        else:
            cd = "  recapture cooldown %dq" % off.cooldown if off.cooldown > 0 else ""
            lines.append("  %d %-16s not held  capture cost %d Influence  retainer pre-armed %s%s" % (
                o + 1, OFFICE_NAMES[o], cfg.capture_cost[o], "ON" if off.retainer_on else "off", cd))
    return lines


# ---------------------------------------------------------------- events in plain words

def say(e):
    n = e[0]
    if n == "eventDrawn":
        return "Event card %s, you chose option %s." % (events_mod.CARDS[e[1]], e[2])
    if n == "event":
        return None
    if n == "stanceSet":
        return "%s stance is now %s." % (firm_name(e[1]), STANCES[e[2]])
    if n == "retainerSet":
        return "Retainer for %s is now %s." % (office_name(e[1]), "ON" if e[2] else "off")
    if n == "borrowed":
        return "Borrowed %s." % money(e[1])
    if n == "repaid":
        return "Repaid %s of debt." % money(e[1])
    if n == "financeEnded":
        return "Finance phase ended."
    if n == "seatBought":
        return "Bought seat %d of %s for %s." % (e[2], firm_name(e[1]), money(e[3]))
    if n == "controlGained":
        return "You now control %s." % firm_name(e[1])
    if n == "officeCaptured":
        return "Captured the %s office." % office_name(e[1])
    if n == "reinforced":
        return "Reinforced %s: loyalty is now %d." % (office_name(e[1]), e[2])
    if n == "lobby":
        return "Lobbied with %s: +%d Influence." % (money(e[1]), e[2])
    if n == "prSpin":
        return "PR spin: Antitrust Risk -%d." % e[1]
    if n == "targetedAudit":
        return "Audit launched on %s (its margin suffers, seats get cheaper, Antitrust Risk up)." % firm_name(e[1])
    if n == "quashProbe":
        return "Probe quashed: Antitrust Risk -%d." % e[1]
    if n == "emergencySubsidy":
        return "Emergency subsidy received: +%s cash (and Antitrust Risk up)." % money(e[1])
    if n == "counterLobby":
        return "Rival counter-lobbying: %s loyalty fell to %d." % (office_name(e[1]), e[2])
    if n == "sharesUpdated":
        return "Market shares now: " + ", ".join("%s %s" % (firm_name(i), pct(v)) for i, v in enumerate(e[1]))
    if n == "marginCallSweep":
        return "Margin call: %s of your cash was swept to the lenders." % money(e[1])
    if n == "marginCallSold":
        return "MARGIN CALL: a seat of %s (seat %d) was force-sold for %s." % (firm_name(e[1]), e[2], money(e[3]))
    if n == "bankruptcy":
        return "BANKRUPTCY: you cannot cover your debt."
    if n == "heatUpdated":
        return "Antitrust Risk after the quarter's update: %d." % e[1]
    if n == "officeLost":
        return "You LOST the %s office (loyalty fell too low)." % office_name(e[1])
    if n == "dojRoll":
        return "DOJ roll: chance %s, rolled %d of 10000 -> %s." % (
            pct(e[1]), e[2], "HIT, a divestiture follows" if e[3] else "miss")
    if n == "divestiture":
        return "DIVESTITURE: forced to give up seat %d of %s for %s." % (e[2], firm_name(e[1]), money(e[3]))
    if n == "runLost":
        return "RUN LOST: %s." % e[1]
    if n == "runOver":
        return "Run over. Final score %s." % money(e[1])
    if n == "rejected":
        return "Rejected: " + reason_text(e[1])
    return repr(e)


def say_all(evs):
    return [t for t in (say(e) for e in evs) if t]


def describe_action(a):
    n = a[0]
    if n == "chooseEvent":
        return "choose event option %s" % a[1]
    if n == "setStance":
        return "set %s stance to %s" % (firm_name(a[1]), STANCES[a[2]])
    if n == "setRetainer":
        return "retainer %s on %s" % ("ON" if a[2] else "off", office_name(a[1]))
    if n in ("borrow", "repay", "lobby"):
        return "%s %s" % (n, money(a[1]))
    if n == "endFinance":
        return "end finance phase"
    if n == "buySeat":
        return "buy a seat of %s" % firm_name(a[1])
    if n == "captureOffice":
        return "capture %s" % office_name(a[1])
    if n == "reinforce":
        return "reinforce %s" % office_name(a[1])
    if n == "usePower":
        tgt = " on %s" % firm_name(a[2]) if len(a) > 2 and a[2] is not None else ""
        return "use %s power (%s)%s" % (office_name(a[1]), OFFICE_POWER[a[1]], tgt)
    if n == "prSpin":
        return "PR spin"
    if n in ("advance", "endActions"):
        return "end the quarter (advance to settlement)"
    return repr(a)


def effect_lines(before, after):
    """Plain-words diff of an event option, from events.resolve on a copy."""
    out = []
    for label, a, b in (("cash", before.cash, after.cash), ("Influence", before.influence, after.influence),
                        ("Antitrust Risk", before.heat, after.heat)):
        if a != b:
            out.append("%s %s" % (label, signed(b - a)))
    la = sum(o.loyalty for o in before.offices)
    lb = sum(o.loyalty for o in after.offices)
    if la != lb:
        out.append("office loyalty %s in total" % signed(lb - la))
    if after.growth_bp != before.growth_bp:
        out.append("market growth this quarter %s" % pct(after.growth_bp))
    if after.ltv_bp != before.ltv_bp:
        out.append("borrowing limit LTV %s this quarter" % pct(after.ltv_bp))
    for i, (x, y) in enumerate(zip(before.firms, after.firms)):
        if (x.boost, x.boost_timer) != (y.boost, y.boost_timer) and y.boost_timer > 0:
            out.append("%s share weight %s for %dq" % (firm_name(i), pct(y.boost), y.boost_timer))
        if (x.event_mod, x.event_mod_timer) != (y.event_mod, y.event_mod_timer) and y.event_mod_timer > 0:
            out.append("%s margin %s for %dq" % (firm_name(i), pct(y.event_mod), y.event_mod_timer))
    return out


def event_entries(s):
    card = current_card(s)
    offered = list(events_mod.options(s, card))
    out = []
    for ch in ("A", "B"):
        if ch in offered:
            after, _ev = events_mod.resolve(s, card, ch)
            eff = effect_lines(s, after)
            out.append({"text": "Option %s: %s" % (ch, "; ".join(eff) if eff else "no direct effect"),
                        "act": ("chooseEvent", ch), "reason": None})
        else:
            why = "this card has no choice" if card == 12 else "you cannot afford its cost"
            out.append({"text": "Option %s" % ch, "act": ("chooseEvent", ch), "reason": "choiceNotOffered",
                        "why": why})
    return card, out


# ---------------------------------------------------------------- menus

def probe(s, act):
    _ns, evs = reduce(s, act)
    return reason_of(evs)


def _entry(s, text, act, ask=None, lo=None, hi=None, probe_act=None):
    return {"text": text, "act": act, "ask": ask, "lo": lo, "hi": hi,
            "reason": probe(s, probe_act if probe_act is not None else act)}


def finance_entries(s):
    cfg = s.cfg
    room = max(0, d_max(s) - s.debt)
    E = [_entry(s, "Borrow (credit room %s)" % money(room), ("borrow",), "amount", 1, room, ("borrow", 1)),
         _entry(s, "Repay debt (up to %s)" % money(min(s.cash, s.debt)), ("repay",), "amount", 1,
                min(s.cash, s.debt), ("repay", 1))]
    for i, f in enumerate(s.firms):
        if f.seats >= 2:
            for st in range(3):
                if st != f.stance:
                    E.append(_entry(s, "Set %s stance to %s" % (firm_name(i), STANCES[st]),
                                    ("setStance", i, st)))
        else:
            E.append(_entry(s, "Set %s stance" % firm_name(i), ("setStance", i, 1)))
    for o, off in enumerate(s.offices):
        on = 0 if off.retainer_on else 1
        E.append(_entry(s, "Retainer %s for %s (costs %s/q while held)" % ("ON" if on else "OFF", OFFICE_NAMES[o],
                                                                        money(cfg.retainer[o])),
                        ("setRetainer", o, on)))
    E.append(_entry(s, "End finance phase (go to actions)", ("endFinance",)))
    return E


def actions_entries(s):
    cfg = s.cfg
    E = [_entry(s, "Lobby for Influence (min %s; e.g. %s -> +%d, %s -> +%d)" % (
        money(cfg.lobby_min), money(2000), lobby_di(2000, s.heat, cfg), money(5000), lobby_di(5000, s.heat, cfg)),
        ("lobby",), "amount", cfg.lobby_min, s.cash, ("lobby", cfg.lobby_min))]
    for i, f in enumerate(s.firms):
        seat_no = min(f.seats + 1, 3)
        price = seat_price(max(f.v, f.fund), seat_no, s.heat, f.audit_timer > 0, cfg)
        extra = ""
        if seat_no == 3:
            extra = " + %d Influence" % cfg.seat3_influence
        if f.seats == 1:
            extra += ", gains control, Antitrust Risk +%d" % (cfg.seat2_heat_redivest if f.ever_divested
                                                    else cfg.seat2_heat)
        E.append(_entry(s, "Buy seat %d of %s for %s%s" % (seat_no, firm_name(i), money(price), extra),
                        ("buySeat", i)))
    for o in range(3):
        E.append(_entry(s, "Capture %s (%d Influence)" % (OFFICE_NAMES[o], cfg.capture_cost[o]),
                        ("captureOffice", o)))
    for o in range(3):
        E.append(_entry(s, "Reinforce %s (%s, +%d loyalty)" % (OFFICE_NAMES[o], money(cfg.reinforce_cost),
                                                               cfg.reinforce_gain), ("reinforce", o)))
    targets = [i for i, f in enumerate(s.firms) if f.seats < 2]
    E.append(_entry(s, "Regulator: audit a rival firm (Antitrust Risk +%d, its margin %s for %dq)" % (
        cfg.audit_heat, pct(cfg.audit_margin_bp), cfg.audit_timer), ("usePower", 0), "target",
        probe_act=("usePower", 0, targets[0] if targets else 0)))
    k = s.quash_uses + 1
    qa = quash_amount(k, cfg)
    E.append(_entry(s, "Attorney General: quash probe (%s, Antitrust Risk -%s)" % (
        money(cfg.quash_cost), qa if qa is not None else "none left"), ("usePower", 1, None)))
    E.append(_entry(s, "Senate Chair: emergency subsidy (+%s cash, Antitrust Risk +%d)" % (
        money(cfg.subsidy_cash), cfg.subsidy_heat), ("usePower", 2, None)))
    u = sum(1 for x in s.pr_log if s.q - 4 <= x < s.q)
    E.append(_entry(s, "PR spin (%s, Antitrust Risk -%d)" % (money(cfg.pr_cost), pr_amount(u, cfg)), ("prSpin",)))
    E.append(_entry(s, "END THE QUARTER: advance to settlement", ("advance",)))
    return E


def menu_lines(entries):
    out = []
    for n, e in enumerate(entries, 1):
        if e["reason"]:
            why = e.get("why")
            tail = reason_text(e["reason"]) if not why else "%s: %s" % (e["reason"], why)
            out.append("  [%2d] (unavailable) %s -- %s" % (n, e["text"], tail))
        else:
            out.append("  [%2d] %s" % (n, e["text"]))
    return out


# ---------------------------------------------------------------- quarter summary

def summarize_quarter(pre, post, evs):
    lines = ["", "-- Settlement, quarter %d --" % max(pre.q, 1)]
    for e in evs:
        if e[0] == "sharesUpdated":
            lines.append("Shares: " + ", ".join("%s %s -> %s" % (firm_name(i), pct(pre.firms[i].share), pct(v))
                                                  for i, v in enumerate(e[1])))
    lines.append("Firm profit this quarter (Pi): " + ", ".join(
        "%s %s" % (firm_name(i), money(f.pi)) for i, f in enumerate(post.firms)))
    paid = [OFFICE_NAMES[o] for o, off in enumerate(post.offices) if off.paid]
    if paid:
        lines.append("Retainers paid: " + ", ".join(paid))
    lines.append("Cash %s -> %s (%s), debt %s -> %s" % (money(pre.cash), money(post.cash),
                                                         signed(post.cash - pre.cash), money(pre.debt),
                                                         money(post.debt)))
    lines.append("Antitrust Risk %d -> %d" % (pre.heat, post.heat))
    for e in evs:
        if e[0] in ("sharesUpdated", "runOver", "heatUpdated"):
            continue
        t = say(e)
        if t and e[0] not in ("event", "eventDrawn"):
            lines.append(t)
    if post.indicted:
        lines.append("You were INDICTED (Antitrust Risk reached %d)." % post.cfg.indict_heat)
    lines.append("Net-worth score S now %s" % money(position_score(post)))
    return lines


# ---------------------------------------------------------------- session

class Session(object):
    """One game: state, accepted actions and per-quarter log."""

    def __init__(self, seed):
        self.seed = seed
        self.state = new_game(seed)
        self.actions = []
        self.per_quarter = []

    def apply(self, action):
        """Returns (events, reason). A rejected action changes nothing and is not logged."""
        ns, evs = reduce(self.state, action)
        why = reason_of(evs)
        if why is not None:
            return evs, why
        self.actions.append(list(action))
        pre = self.state
        self.state = ns
        if action[0] in ("advance", "endActions"):
            self.per_quarter.append(quarter_row(ns))
            self.last_pre = pre
            self.last_events = evs
        return evs, None


def quarter_row(s):
    return [s.cash, s.debt, s.heat, s.influence, position_score(s)]


def hint_for(s):
    """First candidate of the role bot that the engine accepts: the same choice bots.run_game would make."""
    bot = bots.BOTS[HINT_BOT]
    for a in bots.candidates(s, bot):
        _ns, evs = reduce(s, a)
        if reason_of(evs) is None:
            return a
    return None


# ---------------------------------------------------------------- command parsing

def parse_command(text, s):
    """Free-text shortcut -> action tuple. Firms and offices are 1-based (C1..C4, offices 1..3)."""
    w = text.lower().split()
    if not w:
        raise ValueError("empty")
    c = w[0]

    def num(k, lo, hi, what):
        if len(w) <= k or not w[k].lstrip("-").isdigit():
            raise ValueError("%s needs a number" % what)
        v = int(w[k])
        if v < lo or v > hi:
            raise ValueError("%s must be %d..%d" % (what, lo, hi))
        return v

    if c in ("e", "end"):
        return ("endFinance",) if s.phase == "finance" else ("advance",)
    if c in ("a", "b") and s.phase == "event":
        return ("chooseEvent", c.upper())
    if c in ("borrow", "repay", "lobby"):
        return (c, num(1, -10 ** 12, 10 ** 12, "amount"))
    if c == "buy":
        return ("buySeat", num(1, 1, 4, "firm") - 1)
    if c == "capture":
        return ("captureOffice", num(1, 1, 3, "office") - 1)
    if c == "reinforce":
        return ("reinforce", num(1, 1, 3, "office") - 1)
    if c == "power":
        o = num(1, 1, 3, "office") - 1
        return ("usePower", o, num(2, 1, 4, "firm") - 1 if len(w) > 2 else None)
    if c == "pr":
        return ("prSpin",)
    if c == "stance":
        st = w[2] if len(w) > 2 else ""
        names = [x.lower() for x in STANCES]
        if st in names:
            sv = names.index(st)
        elif st.isdigit() and int(st) < 3:
            sv = int(st)
        else:
            raise ValueError("stance needs standard/predatory/gouge")
        return ("setStance", num(1, 1, 4, "firm") - 1, sv)
    if c == "retainer":
        if len(w) < 3 or w[2] not in ("on", "off"):
            raise ValueError("retainer <office> on|off")
        return ("setRetainer", num(1, 1, 3, "office") - 1, 1 if w[2] == "on" else 0)
    raise ValueError("unknown command")


HELP = ("Type a menu number, or a shortcut: e (end phase), a/b (event), borrow N, repay N, lobby N, buy F, "
        "capture O, reinforce O, power O [F], pr, stance F name, retainer O on|off  (F = firm 1-4, O = office 1-3), "
        "? (redraw screen)")


# ---------------------------------------------------------------- human play loop

def read_choice(prompt):
    return input(prompt).strip()


def ask_amount(entry):
    while True:
        txt = input("  Amount (%s..%s, blank to cancel)> " % (money(entry["lo"]), money(entry["hi"]))).strip()
        if txt == "":
            return None
        if txt.lstrip("-").isdigit():
            return int(txt)
        print("  Please type a whole number.")


def ask_target(s):
    while True:
        txt = input("  Target firm 1-4 (blank to cancel)> ").strip()
        if txt == "":
            return None
        if txt in ("1", "2", "3", "4"):
            return int(txt) - 1
        print("  Please type 1, 2, 3 or 4.")


def decide(sess, hint):
    """Prompt until one ACCEPTED action has been applied (or the phase ended). Returns nothing."""
    s = sess.state
    if hint:
        h = hint_for(s)
        print("[hint] %s would: %s" % (HINT_BOT, describe_action(h) if h else "(nothing legal)"))
    if s.phase == "event":
        card, entries = event_entries(s)
        print("EVENT CARD: %s" % events_mod.CARDS[card])
        prompt = "Event choice (a/b)> "
    else:
        entries = finance_entries(s) if s.phase == "finance" else actions_entries(s)
        print("%s phase: choose an action." % ("Finance" if s.phase == "finance" else "Actions"))
        prompt = "%s> " % ("Finance" if s.phase == "finance" else "Actions")
    for ln in menu_lines(entries):
        print(ln)
    while True:
        txt = read_choice(prompt)
        if txt == "?":
            for ln in screen_lines(sess.state):
                print(ln)
            return
        if txt.lower() in ("help", "h"):
            print(HELP)
            continue
        act = None
        if txt.isdigit():
            n = int(txt)
            if n < 1 or n > len(entries):
                print("  No such item.")
                continue
            e = entries[n - 1]
            if e["reason"]:
                print("  Not available: %s. Nothing was spent." % reason_text(e["reason"]))
                continue
            if e.get("ask") == "amount":
                amt = ask_amount(e)
                if amt is None:
                    continue
                act = (e["act"][0], amt)
            elif e.get("ask") == "target":
                t = ask_target(s)
                if t is None:
                    continue
                act = (e["act"][0], e["act"][1], t)
            else:
                act = e["act"]
        else:
            try:
                act = parse_command(txt, s)
            except ValueError as err:
                print("  %s. %s" % (err, "Type help for shortcuts."))
                continue
        evs, why = sess.apply(act)
        if why is not None:
            print("  Rejected: %s. Nothing was spent." % reason_text(why))
            continue
        if act[0] not in ("advance", "endActions"):   # the settlement summary reports those events
            for t in say_all(evs):
                print("  " + t)
        return


def role_medians(path=REPORT_PATH):
    if not os.path.exists(path):
        return None
    try:
        with open(path) as f:
            stats = json.load(f)["stats"]
        return [(label, stats[bot]["median"]) for label, bot in ROLE_BOTS]
    except (ValueError, KeyError, TypeError):
        return None


def comparison_line(score, medians):
    parts = ", ".join("%s %s" % (lab, money(m)) for lab, m in medians)
    rel = ", ".join("%s %s" % ("above" if score > m else "equal to" if score == m else "below", lab)
                    for lab, m in medians)
    return ("Role-bot medians (1000 seeds, yardsticks not targets): %s. Your score %s is %s."
            % (parts, money(score), rel))


def ask_int(prompt, lo, hi):
    while True:
        txt = input(prompt).strip()
        if txt.isdigit() and lo <= int(txt) <= hi:
            return int(txt)
        print("  Please enter a whole number from %d to %d." % (lo, hi))


def ask_questionnaire():
    print("")
    print("Five quick questions:")
    fun = ask_int("1. How fun was it? (1-5)> ", 1, 5)
    clarity = ask_int("2. How clear were the rules and screens? (1-5)> ", 1, 5)
    again = ask_int("3. Would you play again? (1-5)> ", 1, 5)
    minutes = ask_int("4. About how many minutes did it feel like it took? (0-600)> ", 0, 600)
    confused = input("5. What confused you? (free text; please no personal details)> ").strip()
    return {"fun": fun, "clarity": clarity, "again": again, "minutes": minutes, "confused": confused[:500]}


def ask_nickname():
    while True:
        nick = input("Nickname for the results file (NOT your real name or email)> ").strip()
        nick = "".join(ch for ch in nick if ch.isprintable())[:24]
        if "@" in nick:
            print("  That looks like an email address. Please use a nickname.")
            continue
        return nick or "anon"


def append_log(path, record):
    d = os.path.dirname(path)
    if d:
        os.makedirs(d, exist_ok=True)
    with open(path, "a") as f:
        f.write(json.dumps(record, sort_keys=True, separators=(",", ":")) + "\n")


def final_lines(s):
    return ["", "=" * 66, "RUN OVER: %s" % status_of(s).upper(),
            "Final score: %s" % money(s.score),
            "Final position: cash %s, debt %s, Antitrust Risk %d, quarters played %d" % (
                money(s.cash), money(s.debt), s.heat, s.q)]


def play_human(seed, hint=False, log_path=DEFAULT_LOG, report_path=REPORT_PATH):
    print("PLUTOCRACY playtest. Seed %d (write this down; it replays this run)." % seed)
    nick = ask_nickname()
    print(HELP)
    t0 = now_seconds()
    sess = Session(seed)
    last = None
    while sess.state.phase != "runOver":
        s = sess.state
        key = (s.q, s.phase)
        if key != last:
            for ln in screen_lines(s):
                print(ln)
            last = key
        before = s
        decide(sess, hint)
        if sess.state is not before and sess.state.phase != before.phase and before.phase == "actions":
            for ln in summarize_quarter(sess.last_pre, sess.state, sess.last_events):
                print(ln)
    s = sess.state
    for ln in final_lines(s):
        print(ln)
    med = role_medians(report_path)
    if med:
        print(comparison_line(s.score, med))
    q = ask_questionnaire()
    record = {"nick": nick, "seed": seed, "actions": sess.actions, "per_quarter": sess.per_quarter,
              "score": s.score, "status": status_of(s), "state_hash": state_hash(s),
              "questionnaire": q, "seconds": now_seconds() - t0}
    append_log(log_path, record)
    print("Thanks! Your run was saved.")
    return sess


# ---------------------------------------------------------------- bot watch, replay, summary

def play_bot(seed, name):
    print("Watching bot %s on seed %d" % (name, seed))
    cur = {"s": new_game(seed)}

    def on_step(s, a, evs):
        pre = cur["s"]
        if pre.phase == "event" or (pre.q == 0):
            for ln in screen_lines(pre):
                print(ln)
        print("  bot: %s" % describe_action(a))
        if a[0] in ("advance", "endActions"):
            for ln in summarize_quarter(pre, s, evs):
                print(ln)
        else:
            for t in say_all(evs):
                print("    " + t)
        cur["s"] = s

    final, _log = bots.run_game(seed, name, on_step=on_step)
    for ln in final_lines(final):
        print(ln)
    return final


def load_runs(path):
    runs = []
    if not os.path.exists(path):
        return runs
    with open(path) as f:
        for n, ln in enumerate(f, 1):
            ln = ln.strip()
            if not ln:
                continue
            try:
                runs.append((n, json.loads(ln)))
            except ValueError:
                print("warning: line %d is not valid JSON, skipped" % n)
    return runs


def replay_run(path, line):
    runs = dict(load_runs(path))
    if line not in runs:
        print("No run at line %d in %s" % (line, path))
        return 2
    r = runs[line]
    print("Replay of %s: seed %d, %d actions" % (r.get("nick", "?"), r["seed"], len(r["actions"])))
    s = new_game(r["seed"])
    rows = []
    ok = True
    for a in r["actions"]:
        pre = s
        s, evs = reduce(s, a)
        if reason_of(evs) is not None:
            print("Action %r was rejected on replay: %s" % (a, reason_of(evs)))
            return 1
        if a[0] in ("advance", "endActions"):
            rows.append(quarter_row(s))
            for ln in summarize_quarter(pre, s, evs):
                print(ln)
        else:
            print("  %s" % describe_action(a))
    if "per_quarter" in r and r["per_quarter"] != rows:
        print("MISMATCH: per-quarter rows differ")
        ok = False
    if s.score != r.get("score"):
        print("MISMATCH: score %d vs logged %s" % (s.score, r.get("score")))
        ok = False
    h = state_hash(s)
    if h != r.get("state_hash"):
        print("MISMATCH: state_hash %s vs logged %s" % (h, r.get("state_hash")))
        ok = False
    for ln in final_lines(s):
        print(ln)
    print("REPLAY %s (state_hash %s)" % ("OK" if ok else "FAILED", h[:16]))
    return 0 if ok else 1


def median(xs):
    xs = sorted(xs)
    n = len(xs)
    if n == 0:
        return None
    if n % 2:
        return xs[divmod(n, 2)[0]]
    mid = divmod(n, 2)[0]
    return tdiv(xs[mid - 1] + xs[mid], 2)


def summary(path):
    runs = load_runs(path)
    if not runs:
        print("No runs in %s" % path)
        return 0
    print("%-4s %-14s %-12s %9s %-9s %4s %7s %5s %7s" % ("line", "nick", "seed", "score", "status", "fun",
                                                         "clarity", "again", "minutes"))
    cols = {"score": [], "fun": [], "clarity": [], "again": [], "minutes": []}
    for n, r in runs:
        qn = r.get("questionnaire", {})
        print("%-4d %-14s %-12d %9d %-9s %4s %7s %5s %7s" % (
            n, str(r.get("nick", "?"))[:14], r.get("seed", 0), r.get("score", 0), r.get("status", "?"),
            qn.get("fun", "-"), qn.get("clarity", "-"), qn.get("again", "-"), qn.get("minutes", "-")))
        cols["score"].append(r.get("score", 0))
        for k in ("fun", "clarity", "again", "minutes"):
            if isinstance(qn.get(k), int):
                cols[k].append(qn[k])
    print("%-4s %-14s %-12s %9s %-9s %4s %7s %5s %7s" % (
        "med", "(%d runs)" % len(runs), "", median(cols["score"]), "",
        median(cols["fun"]), median(cols["clarity"]), median(cols["again"]), median(cols["minutes"])))
    return 0


def new_seed():
    return int.from_bytes(os.urandom(4), "big")


def main(argv=None):
    ap = argparse.ArgumentParser(description="Plutocracy text playtest front end")
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--bot", default=None, choices=sorted(bots.BOTS))
    ap.add_argument("--hint", action="store_true", help="show what %s would do (off by default)" % HINT_BOT)
    ap.add_argument("--replay", metavar="FILE")
    ap.add_argument("--line", type=int, default=1)
    ap.add_argument("--summary", action="store_true")
    ap.add_argument("--log", default=DEFAULT_LOG, help="runs.jsonl path")
    args = ap.parse_args(argv)
    if args.summary:
        return summary(args.log)
    if args.replay:
        return replay_run(args.replay, args.line)
    seed = args.seed if args.seed is not None else new_seed()
    if args.bot:
        play_bot(seed, args.bot)
        return 0
    try:
        play_human(seed, args.hint, args.log)
    except (EOFError, KeyboardInterrupt):
        print("\nInput ended: this run was NOT saved.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
