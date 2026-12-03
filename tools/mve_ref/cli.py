"""Command line runner: play one scripted-bot game and print a 12-quarter log and a score line.

  /usr/local/bin/python3 tools/mve_ref/cli.py --seed 7 --bot political
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from bots import BOTS, run_game  # noqa: E402
from events import CARDS  # noqa: E402

KEY_EVENTS = {
    "seatBought": lambda e: "buySeat C%d (seat %d, %d)" % (e[1] + 1, e[2], e[3]),
    "officeCaptured": lambda e: "capture office %d" % e[1],
    "lobby": lambda e: "lobby %d (+%d Inf)" % (e[1], e[2]),
    "prSpin": lambda e: "PR spin (-%d Heat)" % e[1],
    "targetedAudit": lambda e: "audit C%d" % (e[1] + 1),
    "quashProbe": lambda e: "quash (-%d Heat)" % e[1],
    "emergencySubsidy": lambda e: "subsidy (+%d cash)" % e[1],
    "reinforced": lambda e: "reinforce office %d" % e[1],
    "borrowed": lambda e: "borrow %d" % e[1],
    "repaid": lambda e: "repay %d" % e[1],
    "stanceSet": lambda e: "stance C%d=%d" % (e[1] + 1, e[2]),
    "divestiture": lambda e: "DIVESTED C%d seat %d (+%d)" % (e[1] + 1, e[2], e[3]),
    "marginCallSold": lambda e: "MARGIN SALE C%d seat %d (+%d)" % (e[1] + 1, e[2], e[3]),
    "officeLost": lambda e: "LOST office %d" % e[1],
    "runLost": lambda e: "RUN LOST: %s" % e[1],
}


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--bot", default="political", choices=sorted(BOTS))
    args = ap.parse_args(argv)

    lines = []
    cur = {"card": None, "acts": []}

    def on_step(s, a, evs):
        if a[0] == "chooseEvent":
            cur["card"] = "%s -> %s" % (CARDS[s.deck[s.q - 1]], a[1])
            cur["acts"] = []
            return
        for e in evs:
            f = KEY_EVENTS.get(e[0])
            if f is not None:
                cur["acts"].append(f(e))
        if a[0] in ("advance", "endActions"):
            q = s.q - 1 if s.phase != "runOver" else s.q
            shares = ",".join(str(f.share) for f in s.firms)
            vs = ",".join(str(f.v) for f in s.firms)
            lines.append("Q%-2d card: %s" % (q, cur["card"]))
            lines.append("     actions: %s" % ("; ".join(cur["acts"]) or "(none)"))
            lines.append("     shares=[%s] cash=%d debt=%d Inf=%d Heat=%d V=[%s]"
                         % (shares, s.cash, s.debt, s.influence, s.heat, vs))

    seed, bot = args.seed, args.bot
    final, log = run_game(seed, bot, on_step=on_step)
    print("Plutocracy MVE reference engine: seed=%d bot=%s" % (seed, bot))
    for ln in lines:
        print(ln)
    status = "INDICTED" if final.indicted else "BANKRUPT" if final.bankrupt else "survived"
    print("FINAL seed=%d bot=%s score=%d status=%s quarters=%d cash=%d debt=%d Heat=%d actions=%d"
          % (seed, bot, final.score, status, final.q, final.cash, final.debt, final.heat, len(log)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
