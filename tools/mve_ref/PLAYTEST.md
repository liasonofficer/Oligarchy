# Plutocracy playtest: facilitator sheet

Text front end over the real reference engine (v2.2 default rules). About 10 minutes per run, 12 quarters.

## Start

```
cd "/Users/thaariq/Documents/gamefy app"
/usr/local/bin/python3 tools/mve_ref/play.py            # fresh random seed per tester (printed and logged)
/usr/local/bin/python3 tools/mve_ref/play.py --seed 7   # fixed seed, e.g. to compare two testers
/usr/local/bin/python3 tools/mve_ref/play.py --hint     # also shows what the political_v3 role bot would do (off by default; use for the second run only)
/usr/local/bin/python3 tools/mve_ref/play.py --bot aggressive_v5 --seed 7   # tester watches a bot play the same seed (not logged)
```

## What to tell testers (read aloud)

"You run a holding company that buys seats on the boards of four firms, borrows against them, and lobbies for
political offices. Each quarter you see an event card, then a finance phase, then you spend two action points.
Your score is your net worth at the end: cash plus your share of firm value minus debt, with a penalty for
Antitrust Risk. Too much Antitrust Risk brings DOJ probes that force you to sell seats, and 100 Antitrust Risk means indictment and a lost run.
Type a menu number, or `help` for shortcuts. Greyed items are not allowed right now and say why, and a refused
action costs you nothing. There is no right answer: say your thoughts aloud, and tell me when you are confused.
Use a nickname, not your real name, and never type personal details in the free-text answer."

## What to record (on paper, not in the file)

Where they hesitated or asked a question, any screen or term they misread, the quarter they first understood Antitrust Risk,
and whether they used the hint. The program already logs the rest.

## Where results go

One JSON line per finished run is appended to `tools/mve_ref/playtests/runs.jsonl` (the directory is created on
first run; `.gitignore` is not changed, so decide whether to ignore or commit it; it holds nicknames only). An
interrupted run (Ctrl-C or closed terminal) is not saved. Fields: `nick`, `seed`, `actions` (all accepted
actions, replayable), `per_quarter` ([cash, debt, heat, influence, S] after each quarter), `score`, `status`
(survived/indicted/bankrupt), `state_hash`, `questionnaire` (`fun`, `clarity`, `again` 1-5, `minutes`, `confused`
free text), `seconds` (wall clock).

## Reading the file

```
/usr/local/bin/python3 tools/mve_ref/play.py --summary                       # per-run table + medians
/usr/local/bin/python3 tools/mve_ref/play.py --summary --log OTHER.jsonl
/usr/local/bin/python3 tools/mve_ref/play.py --replay tools/mve_ref/playtests/runs.jsonl --line 3
```

`--summary` prints line, nick, seed, score, status, fun, clarity, again, minutes, then the medians. `--replay`
re-plays line N quarter by quarter through the engine and prints `REPLAY OK` only if the state hash, score and
per-quarter rows all match the log. The end-of-run screen compares the score with the role-bot medians in
`reports/r16-defaults/report.json` (Conservative, Political = political_v3, Aggressive = aggressive_v5). Those are
yardsticks from scripted bots, not targets for humans.

## Privacy

Nicknames only. The program asks for no real name or email and refuses a nickname containing "@". The only
free text is the "what confused you" answer: remind testers not to put personal details in it. The log holds no
other personal data. Delete the file (or a line) when the study ends.
