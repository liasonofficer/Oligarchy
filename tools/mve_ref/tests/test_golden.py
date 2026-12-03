"""Golden JSONL files: tuned defaults in golden/, the original spec v2 Config in golden_spec_v2/ (sample of seeds)."""
import os

import pytest

import golden
from bots import MAIN_BOTS
from config import SPEC_V2

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SAMPLE = (1, 2, 3, 17, 200)


@pytest.mark.parametrize("bot", MAIN_BOTS)
@pytest.mark.parametrize("seed", SAMPLE)
@pytest.mark.parametrize("folder,cfg", [("golden", None), ("golden_spec_v2", SPEC_V2)])
def test_golden_file_reproduced(folder, cfg, seed, bot):
    path = os.path.join(ROOT, folder, "seed%03d_%s.jsonl" % (seed, bot))
    with open(path, newline="\n") as f:
        assert golden.game_lines(seed, bot, cfg) == f.read()


def test_golden_sets_are_complete_and_differ():
    for folder in ("golden", "golden_spec_v2"):
        assert len(os.listdir(os.path.join(ROOT, folder))) == 600
    a = open(os.path.join(ROOT, "golden", "seed001_aggressive.jsonl")).read()
    b = open(os.path.join(ROOT, "golden_spec_v2", "seed001_aggressive.jsonl")).read()
    assert a != b
