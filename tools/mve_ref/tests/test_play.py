"""Playtest front end (play.py): scripted stdin, no real input. Integer-only, fast."""
import json
import os
import sys

import pytest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)

import bots  # noqa: E402
import events as events_mod  # noqa: E402
import play  # noqa: E402
from engine import reduce, replay  # noqa: E402
from state import new_game, state_hash  # noqa: E402

QUESTIONS = ("How fun", "How clear", "play again", "minutes", "confused")


def scripted(extra_actions=None, fun_answers=None, stop_after_event=False):
    """Fake input(): event 'b' then 'a' on re-prompt, 'e' to end phases, optional first-actions-phase
    commands, questionnaire answers."""
    state = {"ev_retry": False, "acts": list(extra_actions or []), "asked": []}
    qa = iter(fun_answers or ["4", "5", "3", "9", "the stances"])

    def fake(prompt=""):
        state["asked"].append(prompt)
        if "Nickname" in prompt:
            return "tester"
        if "Event choice" in prompt:
            if stop_after_event:
                raise EOFError
            ans = "a" if state["ev_retry"] else "b"
            state["ev_retry"] = not state["ev_retry"]
            return ans
        if any(q in prompt for q in QUESTIONS):
            return next(qa)
        if prompt.startswith("Actions") and state["acts"]:
            return state["acts"].pop(0)
        return "e"

    fake.state = state
    return fake


def run_play(monkeypatch, tmp_path, seed, fake, hint=False):
    monkeypatch.setattr("builtins.input", fake)
    log = str(tmp_path / "runs.jsonl")
    sess = play.play_human(seed, hint=hint, log_path=log)
    return sess, log


def test_scripted_game_reaches_run_over(monkeypatch, tmp_path, capsys):
    sess, log = run_play(monkeypatch, tmp_path, 11, scripted())
    assert sess.state.phase == "runOver"
    out = capsys.readouterr().out
    assert "Final score" in out and "Seed 11" in out
    assert len(open(log).read().splitlines()) == 1


def test_rejected_actions_do_not_change_state(monkeypatch, tmp_path):
    sess = play.Session(4)
    sess.apply(("chooseEvent", "B"))
    h = state_hash(sess.state)
    for bad in (("borrow", 10 ** 9), ("repay", 5), ("buySeat", 1), ("lobby", 5), ("advance",), ("bogus",)):
        evs, why = sess.apply(bad)
        assert why is not None and state_hash(sess.state) == h
    assert len(sess.actions) == 1


def test_rejected_input_in_loop_is_not_logged(monkeypatch, tmp_path, capsys):
    acts = ["borrow 99999999", "buy 4", "lobby 2000", "pr", "e"]
    fake = scripted(extra_actions=acts)
    sess, log = run_play(monkeypatch, tmp_path, 4, fake)
    out = capsys.readouterr().out
    assert "Rejected: borrowOutOfRange" in out or "Rejected: wrongPhase" in out
    assert ["borrow", 99999999] not in sess.actions
    assert ["lobby", 2000] in sess.actions


def test_log_line_replays_to_same_hash(monkeypatch, tmp_path, capsys):
    fake = scripted(extra_actions=["lobby 2000", "pr", "e", "buy 2", "e"])
    sess, log = run_play(monkeypatch, tmp_path, 21, fake)
    rec = json.loads(open(log).read().splitlines()[0])
    assert set(rec) >= {"nick", "seed", "actions", "per_quarter", "score", "status", "state_hash",
                        "questionnaire", "seconds"}
    assert rec["seed"] == 21 and rec["nick"] == "tester"
    final, _ = replay(rec["seed"], rec["actions"])
    assert state_hash(final) == rec["state_hash"] and final.score == rec["score"]
    assert all(len(r) == 5 for r in rec["per_quarter"]) and len(rec["per_quarter"]) == 12
    capsys.readouterr()
    assert play.main(["--replay", log, "--line", "1"]) == 0
    assert "REPLAY OK" in capsys.readouterr().out
    assert play.main(["--summary", "--log", log]) == 0
    assert "tester" in capsys.readouterr().out


def test_replay_detects_tampering(monkeypatch, tmp_path, capsys):
    sess, log = run_play(monkeypatch, tmp_path, 8, scripted())
    rec = json.loads(open(log).read())
    rec["state_hash"] = "0" * 64
    bad = tmp_path / "bad.jsonl"
    bad.write_text(json.dumps(rec) + "\n")
    capsys.readouterr()
    assert play.main(["--replay", str(bad), "--line", "1"]) == 1
    assert "MISMATCH" in capsys.readouterr().out


def test_seed_zero_allowed(monkeypatch, tmp_path):
    sess, _ = run_play(monkeypatch, tmp_path, 0, scripted())
    assert sess.seed == 0 and sess.state.phase == "runOver"


def test_screen_hides_rng_and_future_cards(monkeypatch, tmp_path, capsys):
    seed = 13
    with pytest.raises(EOFError):
        run_play(monkeypatch, tmp_path, seed, scripted(stop_after_event=True))
    out = capsys.readouterr().out
    s0 = new_game(seed)
    assert events_mod.CARDS[s0.deck[0]] in out
    for c in s0.deck[1:]:
        assert events_mod.CARDS[c] not in out
    assert str(s0.rng_state) not in out and "rng" not in out.lower() and "deck" not in out.lower()
    # a whole game: no RNG state value of any state in the run appears in the output
    sess, _ = run_play(monkeypatch, tmp_path, seed, scripted())
    full = capsys.readouterr().out
    s = new_game(seed)
    seen = {s.rng_state}
    for a in sess.actions:
        s, _e = reduce(s, a)
        seen.add(s.rng_state)
    assert all(str(r) not in full for r in seen)


def test_questionnaire_exact(monkeypatch, capsys):
    answers = iter(["", "0", "x", "6", "4", "3", "1", "-1", "abc", "20", " hello "])

    monkeypatch.setattr("builtins.input", lambda prompt="": next(answers))
    # fun: "", 0, x, 6 bad -> 4 ; clarity 3 ; again 1 ; minutes: -1 bad, abc bad -> 20 ; text
    q = play.ask_questionnaire()
    assert q == {"fun": 4, "clarity": 3, "again": 1, "minutes": 20, "confused": "hello"}
    assert capsys.readouterr().out.count("Please enter a whole number") == 6


def test_nickname_rejects_email(monkeypatch, capsys):
    answers = iter(["me@example.com", "  "])
    monkeypatch.setattr("builtins.input", lambda prompt="": next(answers))
    assert play.ask_nickname() == "anon"
    assert "email" in capsys.readouterr().out


@pytest.mark.parametrize("name,seed", [("political_v3", 5), ("conservative", 0), ("aggressive_v5", 17)])
def test_bot_mode_matches_run_game(capsys, name, seed):
    final, _ = bots.run_game(seed, name)
    assert play.main(["--bot", name, "--seed", str(seed)]) == 0
    out = capsys.readouterr().out
    assert "Final score: %s" % play.money(final.score) in out
    assert "bot:" in out


def test_hint_matches_bot_choice_and_is_off_by_default(monkeypatch, tmp_path, capsys):
    run_play(monkeypatch, tmp_path, 6, scripted())
    assert "[hint]" not in capsys.readouterr().out
    run_play(monkeypatch, tmp_path, 6, scripted(), hint=True)
    out = capsys.readouterr().out
    assert "[hint] political_v3 would:" in out
    s = new_game(6)
    a = play.hint_for(s)
    assert a[0] == "chooseEvent"


def test_screen_content_and_greyed_reasons():
    s = new_game(2)
    s, evs = reduce(s, ("chooseEvent", "B"))
    if s.phase == "event":
        s, evs = reduce(s, ("chooseEvent", "A"))
    assert s.phase == "finance"
    text = "\n".join(play.screen_lines(s))
    for needle in ("QUARTER 1 of 12", "Cash", "D_max", "Influence", "Antitrust Risk", "DOJ probe chance", "C1", "Regulator",
                   "score so far"):
        assert needle in text
    ents = play.finance_entries(s)
    menu = "\n".join(play.menu_lines(ents))
    assert "(unavailable)" in menu and "firmNotControlled" in menu
    assert any(e["act"] == ("endFinance",) and e["reason"] is None for e in ents)
    s, _ = reduce(s, ("endFinance",))
    aents = play.actions_entries(s)
    assert any(e["act"] == ("advance",) and e["reason"] is None for e in aents)
    assert any(e["act"] == ("buySeat", 1) for e in aents)


def test_role_medians_line(tmp_path):
    med = play.role_medians()
    if med is not None:
        assert [m[0] for m in med] == ["Conservative", "Political", "Aggressive"]
        line = play.comparison_line(100000, med)
        assert "Conservative" in line and "above" in line
    assert play.role_medians(str(tmp_path / "missing.json")) is None


def test_median_and_money_are_integer():
    assert play.median([1, 2, 3]) == 2 and play.median([1, 2, 3, 4]) == 2 and play.median([]) is None
    assert play.money(-1234567) == "-1,234,567" and play.pct(2393) == "23.93%" and play.pct(-5) == "-0.05%"


def test_play_py_is_float_lint_clean():
    from test_lint import lint_source
    with open(os.path.join(ROOT, "play.py")) as f:
        assert lint_source(f.read(), False) == []
