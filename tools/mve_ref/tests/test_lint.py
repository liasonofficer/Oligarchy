"""Float lint for rules modules (stands in for U19). Tokenize-based."""
import io
import os
import tokenize

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NON_RULES = {"conftest.py", "cli.py", "montecarlo.py", "report.py", "golden.py"}
BANNED_NAMES = {"float", "round", "math", "Decimal"}
BANNED_OPS = {"/", "/="}


def rules_files():
    return sorted(f for f in os.listdir(ROOT) if f.endswith(".py") and f not in NON_RULES)


def bad_number(s):
    low = s.lower()
    if low.startswith(("0x", "0o", "0b")):
        return False
    return "." in low or "e" in low or "j" in low


def lint_source(src, allow_floordiv):
    problems = []
    for tok in tokenize.generate_tokens(io.StringIO(src).readline):
        if tok.type == tokenize.NAME and tok.string in BANNED_NAMES:
            problems.append((tok.start[0], tok.string))
        elif tok.type == tokenize.OP and tok.string in BANNED_OPS:
            problems.append((tok.start[0], tok.string))
        elif tok.type == tokenize.OP and tok.string in ("//", "//=") and not allow_floordiv:
            problems.append((tok.start[0], tok.string))
        elif tok.type == tokenize.NUMBER and bad_number(tok.string):
            problems.append((tok.start[0], tok.string))
    return problems


def test_lint_selftest_detects_injected_float(tmp_path):
    src = open(os.path.join(ROOT, "formulas.py")).read()
    copy = tmp_path / "formulas_copy.py"
    copy.write_text(src + "\nx = 1.5\n")
    found = lint_source(copy.read_text(), False)
    assert [p[1] for p in found] == ["1.5"]


def test_lint_selftest_other_violations():
    assert lint_source("y = 1e3\n", False)
    assert lint_source("y = a / b\n", False)
    assert lint_source("y = round(a)\n", False)
    assert lint_source("import math\n", False)
    assert lint_source("y = float(a)\n", False)
    assert lint_source("y = a // b\n", False)
    assert not lint_source("y = a // b\n", True)
    assert not lint_source("y = 0xE220A8397B1DCDAF  # 1.5 / float\n", False)
    assert not lint_source('s = "1.5 / float round"\n', False)


def test_lint_real_tree_is_clean():
    files = rules_files()
    for needed in ("arith.py", "rng.py", "config.py", "formulas.py"):
        assert needed in files
    for name in files:
        with open(os.path.join(ROOT, name)) as f:
            problems = lint_source(f.read(), name == "arith.py")
        assert problems == [], (name, problems)
